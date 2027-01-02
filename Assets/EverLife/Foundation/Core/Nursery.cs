using System;

namespace EverLife.Foundation
{
    public enum BabyCare { Feed, Bathe, Change, Play, Sleep }

    [Serializable]
    public sealed class NurserySnapshot
    {
        public double remaining, sleep;
        public int child; // Zero before birth. Child indices start at two.
        public bool daughter;
        public double[] needs;

        public bool Valid(FamilyPerson[] family,RelationshipSnapshot bond)
        {
            if (!(remaining>=0 && remaining<=Nursery.Term && sleep>=0 && sleep<=Nursery.Nap) ||
                needs==null || needs.Length!=5) return false;
            foreach (double value in needs) if (!(value>=0 && value<=100)) return false;
            if (child==0 && remaining==0) return sleep==0 && !daughter;
            if (!bond.hadPartner && !bond.couple && bond.weddings==0) return false;
            var tree=new FamilyTree();
            tree.Restore(family);
            if (tree.Related(0,1)) return false;
            if (child==0) return sleep==0 && family.Length<FamilyTree.Limit;
            if (remaining!=0 || child<2 || child>=family.Length) return false;
            foreach (var p in family) if (p.HasParent(child)) return false;
            return family[child].female==daughter && family[child].HasParent(0) && family[child].HasParent(1);
        }
    }

    // Only the two adult slots can give care. Active orders, like adult jobs, are transient.
    public sealed class Nursery
    {
        public const int Term=3*1440, Nap=90;
        static readonly int[] Duration={12,15,6,10,8};
        static readonly double[] Loss={16,9,13,11,14};
        readonly double[] needs={65,80,85,65,58};
        bool daughter;
        public double Remaining { get; private set; }
        public bool Expecting => Remaining>0;
        public int Trimester => Expecting ? 4-(int)Math.Ceiling(Remaining/1440d) : 0;
        public int Child { get; private set; }
        public bool Born => Child>=2;
        public double SleepLeft { get; private set; }
        public int Parent { get; private set; }=-1;
        public BabyCare Task { get; private set; }
        public double Worked { get; private set; }
        public int TaskMinutes => Duration[(int)Task];
        public int ImprovedMask { get; private set; }
        public int Completed { get; private set; }
        public double Need(int i) => needs[i];
        public int Priority
        {
            get
            {
                int k=0;
                for (int i=1;i<5;i++) if (needs[i]<needs[k]) k=i;
                return k;
            }
        }

        internal NurserySnapshot Snapshot() => new NurserySnapshot {
            remaining=Remaining, sleep=SleepLeft, child=Child, daughter=daughter, needs=(double[])needs.Clone() };
        internal void Restore(NurserySnapshot state)
        {
            Remaining=state.remaining; SleepLeft=state.sleep; Child=state.child; daughter=state.daughter;
            Array.Copy(state.needs,needs,5);
        }
        internal void Start(bool girl) { Remaining=Term; daughter=girl; }

        internal bool Advance(double minutes,FamilyTree tree)
        {
            if (!(minutes>0) || double.IsInfinity(minutes)) return false;
            bool birth=false;
            if (Expecting)
            {
                if (minutes<Remaining) { Remaining-=minutes; return false; }
                minutes-=Remaining;
                Child=tree.AddNewborn(daughter);
                Remaining=0;
                birth=true;
            }
            if (!Born) return false;
            double asleep=Math.Min(minutes,SleepLeft);
            SleepLeft-=asleep;
            for (int i=0;i<4;i++) needs[i]=Math.Max(0,needs[i]-Loss[i]*minutes/60);
            needs[4]=Math.Max(0,Math.Min(100,needs[4]+asleep*.8)-Loss[4]*(minutes-asleep)/60);
            return birth;
        }

        public bool Available(BabyCare task) => Born && Parent<0 && (uint)task<5u &&
            (SleepLeft==0 || task==BabyCare.Feed || task==BabyCare.Change);
        internal void Begin(int parent,BabyCare task)
        {
            Parent=parent; Task=task; Worked=0;
        }
        public void Cancel() { Parent=-1; Worked=0; }

        // Walking never grants benefits. Feeding and changing can wake a sleeping baby.
        public bool Work(double minutes,bool atCrib)
        {
            if (Parent<0 || !atCrib || !(minutes>0) || double.IsInfinity(minutes)) return false;
            Worked+=minutes;
            if (Worked<TaskMinutes) return false;
            int k=(int)Task;
            double before=needs[k];
            SleepLeft=Task==BabyCare.Sleep ? Nap : 0;
            needs[k]=Math.Min(100,before+(Task==BabyCare.Sleep ? 8 : 65));
            if (needs[k]>before) ImprovedMask|=1<<k;
            Completed++;
            Cancel();
            return true;
        }
    }

    public sealed partial class Household
    {
        public Nursery Baby { get; }=new Nursery();
        public bool CanExpect => !Talking && !Baby.Expecting && !Baby.Born && Bond.Couple &&
            !Bond.Conflict && !Bond.Relatives && Tree.Count<FamilyTree.Limit;
        public bool PlanBaby(bool daughter)
        {
            if (!CanExpect) return false;
            Baby.Start(daughter);
            people[0].Feel(Emotion.Happy,90);
            people[1].Feel(Emotion.Happy,90);
            return true;
        }
        public bool AdvanceNursery(double minutes)
        {
            if (Rate==0 || !Baby.Advance(minutes,Tree)) return false;
            foreach (var person in people) person.Feel(Emotion.Happy,120);
            return true;
        }
        public bool CanCare(int index,BabyCare task) => (uint)index<2 && !Talking &&
            Baby.Available(task) && (people[index].Count==0 || people[index].IsAutomatic);
        public bool BeginCare(int index,BabyCare task)
        {
            if (!CanCare(index,task)) return false;
            Release(index);
            people[index].PrepareConversation();
            Baby.Begin(index,task);
            return true;
        }
    }
}
