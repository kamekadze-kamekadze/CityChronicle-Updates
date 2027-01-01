using System;

namespace EverLife.Foundation
{
    // One fixed pair of adults in the prototype household.
    // Index i describes what resident i feels towards the other person.
    public enum SocialAction { Chat, Cheer, Joke, Flirt, Argue, MakeUp, Couple, BreakUp, Propose, CancelEngagement, Wedding, Divorce }

    [Serializable]
    public sealed class RelationshipSnapshot
    {
        public int[] friendship, romance;
        public bool conflict, couple, engaged, married;
        public int weddings, divorces;
        public bool hadPartner;
        static bool Scores(int[] values) => values!=null && values.Length==2 &&
            values[0]>=-100 && values[0]<=100 && values[1]>=-100 && values[1]<=100;
        public bool Valid() => Scores(friendship) && Scores(romance) &&
            (!engaged || (couple && !married)) && (!married || couple) &&
            weddings>=0 && divorces>=0 && weddings-divorces==(married ? 1 : 0);
    }

    public sealed class Relationships
    {
        readonly int[] friendship=new int[2], romance=new int[2];
        public int Friendship(int from) => friendship[from];
        public int Romance(int from) => romance[from];
        public bool Conflict { get; private set; }
        public bool Couple { get; private set; }
        public bool Relatives { get; internal set; }
        public bool Engaged { get; private set; }
        public bool Married { get; private set; }
        public bool HadPartner { get; private set; }
        public int Weddings { get; private set; }
        public int Divorces { get; private set; }
        public bool ReadyForEngagement => Math.Min(friendship[0],friendship[1])>=20 &&
            Math.Min(romance[0],romance[1])>=30;
        public bool LastRefused { get; private set; }
        public int CompletedMask { get; private set; }
        public int Refusals { get; private set; }
        public const int FlirtThreshold=15, CoupleThreshold=20;

        public RelationshipSnapshot Snapshot() => new RelationshipSnapshot {
            friendship=(int[])friendship.Clone(), romance=(int[])romance.Clone(),
            conflict=Conflict, couple=Couple, engaged=Engaged, married=Married,
            weddings=Weddings, divorces=Divorces, hadPartner=HadPartner };

        internal void Restore(RelationshipSnapshot data)
        {
            Array.Copy(data.friendship,friendship,2);
            Array.Copy(data.romance,romance,2);
            Conflict=data.conflict;
            Couple=data.couple;
            Engaged=data.engaged;
            Married=data.married;
            Weddings=data.weddings; Divorces=data.divorces;
            HadPartner=data.hadPartner || Couple || Weddings>0;
        }

        public bool Available(SocialAction action)
        {
            if (Relatives && (action==SocialAction.Flirt || action==SocialAction.Couple ||
                action==SocialAction.Propose || action==SocialAction.Wedding)) return false;
            switch(action)
            {
                case SocialAction.Chat:
                case SocialAction.Cheer: return true;
                case SocialAction.Joke:
                case SocialAction.Flirt:
                case SocialAction.Argue: return !Conflict;
                case SocialAction.MakeUp: return Conflict;
                case SocialAction.Couple: return !Conflict && !Couple;
                case SocialAction.BreakUp: return Couple && !Married && !Engaged;
                case SocialAction.Propose: return Couple && !Engaged && !Married && !Conflict;
                case SocialAction.CancelEngagement: return Engaged;
                case SocialAction.Wedding: return Engaged && !Conflict;
                case SocialAction.Divorce: return Married;
                default: return false;
            }
        }

        static int Clamp(int value) => Math.Max(-100,Math.Min(100,value));
        void Change(int from,int friends,int attraction)
        {
            friendship[from]=Clamp(friendship[from]+friends);
            if (!Relatives) romance[from]=Clamp(romance[from]+attraction);
        }

        // Resolve once, at the end of the meeting. Switching the selected resident
        // during a conversation never exchanges the speaker and listener.
        internal void Complete(SocialAction action,int speaker,LifeSession[] people)
        {
            int other=1-speaker;
            LifeSession a=people[speaker], b=people[other];
            bool receptive=friendship[other]>=FlirtThreshold && b.Mood!=Emotion.Angry &&
                b.Mood!=Emotion.Tired && b.Mood!=Emotion.Tense && !a.Odor;
            LastRefused=(action==SocialAction.Propose && !ReadyForEngagement) ||
                (action==SocialAction.Flirt && !receptive) ||
                (action==SocialAction.Couple && (!receptive ||
                    Math.Min(romance[0],romance[1])<CoupleThreshold));
            CompletedMask|=1<<(int)action;
            if (LastRefused)
            {
                Refusals++;
                a.Feel(Emotion.Sad,30);
                return;
            }
            switch(action)
            {
                case SocialAction.Chat:
                    Change(speaker,6,0); Change(other,8,0);
                    a.Feel(Emotion.Happy,20); b.Feel(Emotion.Happy,20);
                    break;
                case SocialAction.Cheer:
                    Change(speaker,5,0); Change(other,10,0);
                    a.Feel(Emotion.Happy,20); b.Feel(Emotion.Happy,45);
                    break;
                case SocialAction.Joke:
                    Change(speaker,7,0); Change(other,9,0);
                    a.Feel(Emotion.Happy,30); b.Feel(Emotion.Happy,30);
                    break;
                case SocialAction.Flirt:
                    Change(speaker,2,12); Change(other,3,10);
                    a.Feel(Emotion.InLove,60); b.Feel(Emotion.InLove,60);
                    break;
                case SocialAction.Argue:
                    Conflict=true;
                    Change(speaker,-12,-5); Change(other,-18,-8);
                    a.Feel(Emotion.Angry,60); b.Feel(Emotion.Sad,60);
                    return;
                case SocialAction.MakeUp:
                    Conflict=false;
                    Change(speaker,8,3); Change(other,10,3);
                    a.Feel(Emotion.Happy,30); b.Feel(Emotion.Happy,30);
                    break;
                case SocialAction.Couple:
                    HadPartner=Couple=true;
                    Change(speaker,5,10); Change(other,6,12);
                    a.Feel(Emotion.InLove,120); b.Feel(Emotion.InLove,120);
                    break;
                case SocialAction.Propose:
                    Engaged=true;
                    Change(speaker,3,5); Change(other,4,5);
                    a.Feel(Emotion.InLove,90); b.Feel(Emotion.InLove,90);
                    break;
                case SocialAction.CancelEngagement:
                    Engaged=false;
                    Change(speaker,-3,-5); Change(other,-6,-10);
                    a.Feel(Emotion.Sad,30); b.Feel(Emotion.Sad,60);
                    return;
                case SocialAction.Wedding:
                    Engaged=false; Married=true; Weddings++;
                    Change(speaker,6,8); Change(other,6,8);
                    a.Feel(Emotion.InLove,120); b.Feel(Emotion.InLove,120);
                    break;
                case SocialAction.Divorce:
                    Married=Couple=Conflict=false; Divorces++;
                    Change(speaker,-12,0); Change(other,-18,0);
                    romance[0]=romance[1]=0;
                    a.Feel(Emotion.Sad,90); b.Feel(Emotion.Sad,120);
                    return;
                case SocialAction.BreakUp:
                    Couple=false; Conflict=false;
                    Change(speaker,-8,0); Change(other,-15,0);
                    romance[speaker]=Math.Min(0,romance[speaker]-30);
                    romance[other]=Math.Min(0,romance[other]-25);
                    a.Feel(Emotion.Sad,60); b.Feel(Emotion.Sad,90);
                    return;
            }
            a.ReceiveConversation(false);
            b.ReceiveConversation(action==SocialAction.Cheer);
        }
    }
}
