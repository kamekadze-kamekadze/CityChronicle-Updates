using System;
using System.IO;
using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class HouseholdTests
    {
        [Test]
        public void SelectionKeepsQueuesAndSleepingDoesNotAccelerateTheOtherResident()
        {
            var h=new Household();
            h.Current.SetAutonomy(AutonomyLevel.Off);
            h.Current.Add(HomeAction.Sleep); h.Current.Arrive();
            Assert.IsTrue(h.Select(1));
            Assert.AreEqual(0,h.Current.Count);
            Assert.AreEqual(AutonomyLevel.Medium,h.Current.Autonomy);
            Assert.AreEqual(1,h.Rate);
            h.SetSpeed(2);
            int rate=h.Rate;
            for (int i=0;i<2;i++) h[i].Advance(4,false,rate);
            Assert.AreEqual(488,h[0].Minutes);
            Assert.AreEqual(h[0].Minutes,h[1].Minutes);
            Assert.AreEqual(8,h[0].Elapsed);
            h.SetSpeed(0);
            Assert.AreEqual(0,h.Rate);
            Assert.IsFalse(h.Select(2));
            Assert.IsTrue(h.Select(0));
            Assert.AreEqual(HomeAction.Sleep,h.Current.Job(0));
            Assert.AreEqual(AutonomyLevel.Off,h.Current.Autonomy);
        }

        [Test]
        public void SharedSofaGivesTheWaiterPriorityAfterCancel()
        {
            var h=new Household();
            h[0].Add(HomeAction.Call); h[0].Add(HomeAction.Flirt);
            h[1].Add(HomeAction.Relax);
            Assert.IsTrue(h.Reserve(0));
            Assert.IsFalse(h.Reserve(1));
            Assert.IsFalse(h.Reserve(1));
            Assert.AreEqual(1,h.Waits);
            h.Release(0); h[0].Cancel(0);
            Assert.IsFalse(h.Reserve(0));
            Assert.IsTrue(h.Reserve(1));
            Assert.AreEqual(1,h.Handoffs);
            h.Release(1); h[1].RouteFailed();
            Assert.IsTrue(h.Reserve(0));
            Assert.AreEqual(2,h.Handoffs);
        }

        [Test]
        public void InvitationPreservesManualActionsAndRewardsOnlyCompletedMeetings()
        {
            var h=new Household();
            h[1].Add(HomeAction.Eat);
            Assert.IsFalse(h.BeginTalk(true));
            Assert.AreEqual(1,h[1].Count);
            h[1].Cancel(0);
            double social=h[0].Need(5), fun=h[1].Need(4);
            Assert.IsTrue(h.BeginTalk(true));
            Assert.IsFalse(h.AdvanceTalk(20,false));
            Assert.IsFalse(h.AdvanceTalk(10,true));
            h.CancelTalk();
            Assert.AreEqual(social,h[0].Need(5));
            Assert.AreEqual(fun,h[1].Need(4));
            Assert.IsTrue(h.BeginTalk(true));
            h.Select(1);
            Assert.IsTrue(h.AdvanceTalk(12,true));
            Assert.IsFalse(h.AdvanceTalk(12,true));
            Assert.AreEqual(1,h.Conversations);
            Assert.Greater(h[0].Need(5),social);
            Assert.Greater(h[1].Need(5),social);
            Assert.AreEqual(fun,h[0].Need(4));
            Assert.Greater(h[1].Need(4),fun);
            Assert.AreEqual(Emotion.Happy,h[1].Mood);
        }

        [Test]
        public void ReadOldSlotWriteBothAndRecoverOriginalBackup()
        {
            string root=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
            try
            {
                var store=new LifeStore(root);
                var old=new LifeSession();
                old.Advance(100); old.SetAutonomy(AutonomyLevel.Minimal);
                var point=new Vector2(1,-5.5f);
                Assert.IsTrue(store.Save(old.Snapshot(point),out string error),error);
                Assert.IsTrue(store.LoadFamily(out var pair,out bool recovered));
                Assert.IsFalse(recovered);
                var h=Household.Restore(pair);
                Assert.AreEqual(580,h[1].Minutes);
                Assert.AreEqual(old.Need(0),h[0].Need(0),.0001);
                h.Select(1); h.Current.SetAutonomy(AutonomyLevel.Full);
                h.Current.Add(HomeAction.Eat);
                var data=h.Snapshot(point,Household.SecondSpawn);
                string original=File.ReadAllText(Path.Combine(root,"life-v1.json"));
                Assert.IsTrue(store.SaveFamily(data,out error),error);
                Assert.AreEqual(original,File.ReadAllText(Path.Combine(root,"life-v1.json.pre-household")));
                Assert.IsTrue(store.LoadFamily(out var both,out recovered));
                Assert.IsFalse(recovered);
                var back=Household.Restore(both);
                Assert.AreEqual(1,back.Selected);
                Assert.AreEqual(0,back.Current.Count);
                Assert.AreEqual(AutonomyLevel.Minimal,back[0].Autonomy);
                Assert.AreEqual(AutonomyLevel.Full,back[1].Autonomy);
                Assert.AreEqual(Household.SecondSpawn,both.members[1].Position);
                data.members[1].minutes++;
                Assert.IsFalse(store.SaveFamily(data,out _));
                File.WriteAllText(Path.Combine(root,"life-v1.json"),"{}");
                Assert.IsTrue(store.LoadFamily(out var fallback,out recovered));
                Assert.IsTrue(recovered);
                Assert.AreEqual(0,fallback.selected);
                Assert.AreEqual(point,fallback.members[0].Position);
            }
            finally { if(Directory.Exists(root)) Directory.Delete(root,true); }
        }
    }
}
