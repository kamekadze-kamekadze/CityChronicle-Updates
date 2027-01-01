using System;

namespace EverLife.Foundation
{
    // Stable bit positions in device reports.
    public enum Emotion { Calm, Happy, Sad, Angry, Tense, Embarrassed, InLove, Tired }

    public sealed partial class LifeSession
    {
        public double Health { get; private set; } = 100;
        public bool Odor { get; private set; }
        public bool Napping => napUntil > Minutes;
        public bool Embarrassed => accidentUntil > Minutes;
        public int FocusNeed { get; private set; } = -1;
        public Emotion Mood { get; private set; } = Emotion.Calm;
        public float WalkFactor => Mood == Emotion.Tired ? .80f : Mood == Emotion.Sad ? .92f :
            Mood == Emotion.Happy || Mood == Emotion.InLove ? 1.05f : 1f;
        public double SocialFactor => Odor ? .75 : Mood==Emotion.Angry || Mood==Emotion.Embarrassed ? .9 :
            Mood==Emotion.InLove || Mood==Emotion.Happy ? 1.1 : 1;
        private Emotion socialMood;
        private double socialUntil;
        public bool SocialMoodActive => socialUntil>Minutes && !Napping && !Embarrassed && FocusNeed<0;
        internal void Feel(Emotion mood,double duration)
        {
            socialMood=mood; socialUntil=Minutes+duration;
            UpdateMood();
        }
        private double napUntil, accidentUntil, crushUntil, joyUntil;
        private static readonly Emotion[] NeedMoods =
            { Emotion.Tense, Emotion.Tired, Emotion.Embarrassed, Emotion.Tense, Emotion.Angry, Emotion.Sad };

        public static int NeedFor(HomeAction action) => action == HomeAction.Flirt ? (int)HomeAction.Call : (int)action;

        private void UpdateMood()
        {
            // Keep the current cause until it has recovered, unless another need is clearly worse.
            Odor = values[2]<=10 || (Odor && values[2]<25);
            if (FocusNeed>=0 && values[FocusNeed]>=28) FocusNeed=-1;
            double min=100;
            for(int i=0;i<6;i++)
            {
                min=Math.Min(min,values[i]);
                if(values[i]<=20 && (FocusNeed<0 || values[i]+3<values[FocusNeed])) FocusNeed=i;
            }
            if(Napping) Mood=Emotion.Tired;
            else if(Embarrassed) Mood=Emotion.Embarrassed;
            else if(FocusNeed>=0) Mood=NeedMoods[FocusNeed];
            else if(socialUntil>Minutes) Mood=socialMood;
            else if(crushUntil>Minutes) Mood=Emotion.InLove;
            else if(joyUntil>Minutes || min>=65) Mood=Emotion.Happy;
            else Mood=Emotion.Calm;
        }

        private void UpdateWellbeing(double delta, int activeNeed, double work, bool walking)
        {
            if (values[0]<10) Health=Math.Max(1,Health-delta*.1);
            else if (values[0]>=20 && (activeNeed==1 || activeNeed==4))
                Health=Math.Min(100,Health+work*.15);

            if(values[3]<=0 && activeNeed!=3)
            {
                values[3]=60;
                values[2]=Math.Max(0,values[2]-25);
                accidentUntil=Minutes+60;
            }
            if (napUntil>Minutes-delta)
            {
                double asleep=Math.Min(delta,napUntil-(Minutes-delta));
                values[1]=Math.Min(100,values[1]+asleep*.8);
            }
            if (values[1]<=0 && !walking && Count==0 && !Napping) napUntil=Minutes+20;
            UpdateMood();
        }

        private void RestoreWellbeing(LifeSnapshot data)
        {
            if(data.schema==3)
            {
                socialMood=(Emotion)data.socialMood; socialUntil=data.socialUntil;
                Health=data.health; FocusNeed=data.focusNeed; Odor=data.odor;
                napUntil=data.napUntil; accidentUntil=data.accidentUntil;
                crushUntil=data.crushUntil; joyUntil=data.joyUntil;
            }
            UpdateMood();
        }
    }
}
