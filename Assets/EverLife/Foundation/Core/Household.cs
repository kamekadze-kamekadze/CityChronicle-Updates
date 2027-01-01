using System;
using UnityEngine;

namespace EverLife.Foundation
{
    [Serializable]
    public sealed class HouseholdSnapshot
    {
        public int schema, selected;
        public LifeSnapshot[] members;
        public bool Valid() => schema==4 && (uint)selected<2u && members!=null && members.Length==2 &&
            members[0]!=null && members[0].Valid() && members[1]!=null && members[1].Valid() &&
            members[0].minutes==members[1].minutes;

        public static HouseholdSnapshot FromLegacy(LifeSnapshot first)
        {
            if (first==null || !first.Valid()) return null;
            var second=new LifeSession().Snapshot(Household.SecondSpawn);
            second.minutes=first.minutes;
            return new HouseholdSnapshot { schema=4, members=new[] {first,second} };
        }
    }

    // Stable household slots own simulation state. Selection only changes the input target.
    public sealed class Household
    {
        public static readonly Vector2 SecondSpawn=new Vector2(2f,-5.5f);
        readonly LifeSession[] people;
        readonly int[] owner={-1,-1,-1,-1,-1};
        readonly int[] waiting={-1,-1};
        public int Selected { get; private set; }
        public LifeSession this[int index] => people[index];
        public LifeSession Current => people[Selected];
        public bool Talking { get; private set; }
        public bool Encouraging { get; private set; }
        public int Speaker { get; private set; }
        public double TalkMinutes { get; private set; }
        public const int TalkDuration=12;
        public int Waits { get; private set; }
        public int Handoffs { get; private set; }
        public int Conversations { get; private set; }

        public Household() : this(new LifeSession(),new LifeSession()) {}
        Household(LifeSession first,LifeSession second) { people=new[]{first,second}; }
        public HouseholdSnapshot Snapshot(Vector2 first,Vector2 second) =>
            new HouseholdSnapshot { schema=4, selected=Selected,
                members=new[]{people[0].Snapshot(first),people[1].Snapshot(second)} };
        public static Household Restore(HouseholdSnapshot data)
        {
            if (data==null || !data.Valid()) throw new ArgumentException("Invalid household");
            return new Household(LifeSession.Restore(data.members[0]),LifeSession.Restore(data.members[1]))
                { Selected=data.selected };
        }

        public bool Select(int index)
        {
            if ((uint)index>=2u || index==Selected) return false;
            Selected=index;
            return true;
        }
        public void SetSpeed(int speed) { foreach (var person in people) person.SetSpeed(speed); }
        static bool Sleeping(LifeSession p) => p.Napping || (p.Using && p.Job(0)==HomeAction.Sleep);
        public int Rate => people[0].Speed==0 ? 0 :
            Sleeping(people[0]) && Sleeping(people[1]) ? 5 : people[0].Speed;

        public bool Waiting(int index) => waiting[index]>=0;
        public bool Reserve(int index)
        {
            var p=people[index];
            if (Talking || p.Count==0) return false;
            int item=Math.Min(4,LifeSession.NeedFor(p.Job(0)));
            if (owner[item]==index) return true;
            if (owner[item]!=-1 || (waiting[index]!=item && waiting[1-index]==item))
            {
                if (waiting[index]!=item) Waits++;
                waiting[index]=item;
                return false;
            }
            if (waiting[index]==item) Handoffs++;
            waiting[index]=-1;
            owner[item]=index;
            return true;
        }
        public void Release(int index)
        {
            for (int i=0;i<owner.Length;i++) if (owner[i]==index) owner[i]=-1;
            waiting[index]=-1;
        }
        public bool BeginTalk(bool cheer)
        {
            if (Talking) return false;
            foreach (var p in people) if (p.Count!=0 && !p.IsAutomatic) return false;
            for (int i=0;i<people.Length;i++)
            {
                Release(i);
                people[i].PrepareConversation();
            }
            Speaker=Selected;
            Encouraging=cheer;
            TalkMinutes=0;
            Talking=true;
            return true;
        }
        public void CancelTalk() { Talking=false; TalkMinutes=0; }
        public bool AdvanceTalk(double minutes,bool together)
        {
            if (!Talking || !together || !(minutes>0) || double.IsInfinity(minutes)) return false;
            TalkMinutes+=minutes;
            if (TalkMinutes<TalkDuration) return false;
            for (int i=0;i<people.Length;i++) people[i].ReceiveConversation(Encouraging && i!=Speaker);
            Conversations++;
            CancelTalk();
            return true;
        }
    }
}
