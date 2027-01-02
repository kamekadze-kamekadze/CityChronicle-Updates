using System;
using System.IO;
using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class NurseryTests
    {
        static Household Couple()
        {
            var s=new Household().Snapshot(Vector2.zero,Vector2.one);
            s.relationship.couple=true;
            return Household.Restore(s);
        }

        static Household Reload(Household h)
        {
            var data=h.Snapshot(Vector2.zero,Vector2.one);
            Assert.IsTrue(data.Valid());
            return Household.Restore(JsonUtility.FromJson<HouseholdSnapshot>(JsonUtility.ToJson(data)));
        }

        [Test]
        public void PlanRequiresPartnersAndProtectsTheLastSlot()
        {
            var h=new Household();
            Assert.IsFalse(h.PlanBaby(true));
            Assert.AreEqual(2,h.AddRelative(0,RelativeKind.SharedParent));
            Assert.IsFalse(h.PlanBaby(false));
            h=Couple();
            Assert.IsTrue(h.BeginMeeting(SocialAction.Argue));
            Assert.IsFalse(h.PlanBaby(true));
            h.AdvanceTalk(12,true);
            Assert.IsFalse(h.PlanBaby(true));
            h.BeginMeeting(SocialAction.MakeUp);
            h.AdvanceTalk(12,true);
            for (int i=2;i<FamilyTree.Limit-2;i++) Assert.AreEqual(i,h.AddRelative(1,RelativeKind.Son));
            Assert.IsTrue(h.PlanBaby(false));
            Assert.IsFalse(h.PlanBaby(true));
            Assert.AreEqual(-1,h.AddRelative(0,RelativeKind.Sister));
            Assert.AreEqual(22,h.AddRelative(0,RelativeKind.Mother));
            Assert.AreEqual(-1,h.AddRelative(0,RelativeKind.Father));
            Assert.IsTrue(h.AdvanceNursery(Nursery.Term));
            Assert.AreEqual(24,Reload(h).Tree.Count);
        }

        [Test]
        public void PregnancyFollowsPauseAndSurvivesSeparationAndReload()
        {
            var h=Couple();
            Assert.IsTrue(h.PlanBaby(true));
            Assert.AreEqual(1,h.Baby.Trimester);
            h.SetSpeed(0);
            Assert.IsFalse(h.AdvanceNursery(Nursery.Term));
            Assert.AreEqual(Nursery.Term,h.Baby.Remaining);
            h.SetSpeed(5);
            h.AdvanceNursery(1440);
            Assert.AreEqual(2,h.Baby.Trimester);
            h=Reload(h);
            Assert.IsTrue(h.BeginMeeting(SocialAction.BreakUp));
            Assert.IsTrue(h.AdvanceTalk(12,true));
            Assert.IsFalse(h.Bond.Couple);
            h.AdvanceNursery(1440);
            Assert.AreEqual(3,h.Baby.Trimester);
            h=Reload(h);
            Assert.IsTrue(h.AdvanceNursery(1440+60));
            Assert.AreEqual(49,h.Baby.Need(0),.001);
            Assert.AreEqual(2,h.Baby.Child);
            Assert.IsTrue(h.Tree[2].female && h.Tree[2].HasParent(0) && h.Tree[2].HasParent(1));
            Assert.IsFalse(h.CanAddRelative(2,RelativeKind.Son));
            Assert.IsFalse(h.PlanBaby(false));
            h=Reload(h);
            Assert.IsFalse(h.AdvanceNursery(Nursery.Term));
            Assert.AreEqual(3,h.Tree.Count);
            Assert.AreEqual(0,h.Baby.Need(0));
        }

        [Test]
        public void CareWaitsForArrivalAndOneParentOwnsTheCrib()
        {
            var h=Couple();
            h.PlanBaby(false); h.AdvanceNursery(Nursery.Term);
            var b=h.Baby;
            Assert.IsTrue(h.BeginCare(1,BabyCare.Feed));
            Assert.IsFalse(h.BeginCare(0,BabyCare.Play));
            Assert.IsFalse(h.BeginMeeting(SocialAction.Chat));
            Assert.IsFalse(b.Work(60,false));
            Assert.IsFalse(b.Work(1,true));
            b.Cancel();
            Assert.AreEqual(65,b.Need(0));
            Assert.AreEqual(0,b.Completed);
            for (int k=0;k<5;k++)
            {
                Assert.IsTrue(h.BeginCare(k%2,(BabyCare)k));
                Assert.IsTrue(b.Work(b.TaskMinutes,true));
                Assert.IsFalse(b.Work(100,true));
            }
            Assert.AreEqual(31,b.ImprovedMask);
            Assert.AreEqual(5,b.Completed);
            Assert.IsFalse(h.BeginCare(1,BabyCare.Play));
            h.AdvanceNursery(30);
            h=Reload(h);
            Assert.AreEqual(60,h.Baby.SleepLeft,.001);
            Assert.AreEqual(90,h.Baby.Need(4),.001);
            Assert.IsTrue(h.BeginCare(1,BabyCare.Change));
            Assert.IsTrue(h.Baby.Work(6,true));
            Assert.AreEqual(0,h.Baby.SleepLeft);
        }

        [Test]
        public void RejectImpossibleOrCorruptNurseryData()
        {
            var h=Couple();
            h.PlanBaby(true); h.AdvanceNursery(Nursery.Term);
            HouseholdSnapshot Data() => h.Snapshot(Vector2.zero,Vector2.one);
            var s=Data(); s.nursery.child=1; Assert.IsFalse(s.Valid());
            s=Data(); s.nursery.remaining=3; Assert.IsFalse(s.Valid());
            s=Data(); s.nursery.sleep=double.NaN; Assert.IsFalse(s.Valid());
            s=Data(); s.nursery.needs[2]=101; Assert.IsFalse(s.Valid());
            s=Data(); s.nursery.needs=null; Assert.IsFalse(s.Valid());
            s=Data(); s.family[2].second=0; Assert.IsFalse(s.Valid());
            s=Data(); s.nursery=null; Assert.IsFalse(s.Valid());
            Assert.IsTrue(Data().Valid());
        }

        [Test]
        public void UpgradeAliceOnDiskAndRecoverPregnancyFromBackup()
        {
            string root=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
            try
            {
                var store=new LifeStore(root);
                var old=Couple().Snapshot(Vector2.zero,Vector2.one);
                old.schema=7; old.nursery=null; old.selected=1;
                Assert.IsTrue(store.SaveFamily(old,out string error),error);
                string file=Path.Combine(root,"life-v1.json");
                string original=File.ReadAllText(file);
                Assert.IsTrue(store.LoadFamily(out var data,out _));
                var h=Household.Restore(data);
                Assert.AreEqual(1,h.Selected);
                Assert.IsFalse(h.Baby.Born || h.Baby.Expecting);
                Assert.IsTrue(h.PlanBaby(true));
                h.AdvanceNursery(2600);
                Assert.IsTrue(store.SaveFamily(h.Snapshot(Vector2.zero,Vector2.one),out error),error);
                h.AdvanceNursery(1720);
                Assert.IsTrue(store.SaveFamily(h.Snapshot(Vector2.zero,Vector2.one),out error),error);
                Assert.AreEqual(original,File.ReadAllText(file+".pre-nursery"));
                File.WriteAllText(file,"{}");
                Assert.IsTrue(store.LoadFamily(out data,out bool recovered));
                Assert.IsTrue(recovered);
                h=Household.Restore(data);
                Assert.AreEqual(1720,h.Baby.Remaining);
                Assert.IsTrue(h.AdvanceNursery(1720));
                Assert.AreEqual(3,h.Tree.Count);
            }
            finally { if (Directory.Exists(root)) Directory.Delete(root,true); }
        }
    }
}
