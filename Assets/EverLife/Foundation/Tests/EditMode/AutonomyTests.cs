using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class AutonomyTests
    {
        private static LifeSession Resident(AutonomyLevel level, double hunger)
        {
            var state = new LifeSession().Snapshot(Vector2.zero);
            state.autonomy = (int)level;
            for (int i=0; i<6; i++) state.needs[i]=90;
            state.needs[0]=hunger;
            return LifeSession.Restore(state);
        }

        [TestCase(AutonomyLevel.Off, 0d, false)]
        [TestCase(AutonomyLevel.Minimal, 15d, true)]
        [TestCase(AutonomyLevel.Minimal, 15.1, false)]
        [TestCase(AutonomyLevel.Medium, 35d, true)]
        [TestCase(AutonomyLevel.Medium, 35.1, false)]
        [TestCase(AutonomyLevel.Full, 55d, true)]
        [TestCase(AutonomyLevel.Full, 55.1, false)]
        public void Thresholds(AutonomyLevel level, double hunger, bool expected)
        {
            var s=Resident(level,hunger);
            Assert.AreEqual(expected,s.TryPlan());
            Assert.AreEqual(expected,s.IsAutomatic);
            if (expected) Assert.AreEqual(HomeAction.Eat,s.Job(0));
            Assert.IsFalse(s.TryPlan());
        }

        [Test]
        public void PausedOrManualResidentDoesNotPlan()
        {
            var s=Resident(AutonomyLevel.Full,1);
            s.SetSpeed(0);
            Assert.IsFalse(s.TryPlan());
            s.Add(HomeAction.Shower); s.Add(HomeAction.Call); s.SetSpeed(1);
            Assert.IsFalse(s.TryPlan());
            s.SetAutonomy(AutonomyLevel.Off);
            Assert.AreEqual(2,s.Count);
            Assert.AreEqual(HomeAction.Shower,s.Job(0));
        }

        [Test]
        public void LowestNeedWinsAndSofaFailureBlocksBothSofaJobs()
        {
            var data=Resident(AutonomyLevel.Medium,22).Snapshot(Vector2.zero);
            data.needs[4]=7; data.needs[5]=2;
            var s=LifeSession.Restore(data);
            Assert.IsTrue(s.TryPlan());
            Assert.AreEqual(HomeAction.Call,s.Job(0));
            s.RouteFailed(); s.Advance(1);
            Assert.IsTrue(s.TryPlan());
            Assert.AreEqual(HomeAction.Eat,s.Job(0));
            s.RouteFailed(); s.Advance(1);
            Assert.IsFalse(s.TryPlan());
            s.Advance(30);
            Assert.IsTrue(s.TryPlan());
            Assert.AreEqual(HomeAction.Call,s.Job(0));
        }

        [Test]
        public void ManualActionReplacesAutoAndKeepsOnlyEarnedProgress()
        {
            var s=Resident(AutonomyLevel.Medium,10);
            Assert.IsTrue(s.TryPlan()); s.Arrive(); s.Advance(3);
            double earned=s.Need(0);
            Assert.Greater(earned,10d);
            Assert.IsTrue(s.Add(HomeAction.Call));
            Assert.AreEqual(1,s.Count);
            Assert.AreEqual(HomeAction.Call,s.Job(0));
            Assert.IsFalse(s.Using); Assert.IsFalse(s.IsAutomatic);
            Assert.AreEqual(0,s.Elapsed);
            Assert.AreEqual(earned,s.Need(0));
            s.Advance(1);
            Assert.Less(s.Need(0),earned);
        }

        [Test]
        public void CancellationSurvivesLoadingAndPause()
        {
            var s=Resident(AutonomyLevel.Minimal,5);
            Assert.IsTrue(s.TryPlan()); s.Cancel(0);
            s=LifeSession.Restore(s.Snapshot(Vector2.zero));
            Assert.AreEqual(AutonomyLevel.Minimal,s.Autonomy);
            s.SetSpeed(0); s.Advance(60); s.SetSpeed(1);
            s.Advance(29); Assert.AreEqual(1,s.MinutesOnHold); Assert.IsFalse(s.TryPlan());
            s.Advance(1); Assert.IsTrue(s.TryPlan());
            s.ManualWalk(); Assert.AreEqual(0,s.Count);
            Assert.IsFalse(s.TryPlan());
        }

        [Test]
        public void SwitchingOffInterruptsAutonomousSleep()
        {
            var state=Resident(AutonomyLevel.Full,90).Snapshot(Vector2.zero);
            state.needs[1]=0;
            var s=LifeSession.Restore(state);
            Assert.IsTrue(s.TryPlan()); s.Arrive();
            Assert.AreEqual(5,s.EffectiveSpeed);
            s.SetAutonomy(AutonomyLevel.Off);
            Assert.AreEqual(1,s.EffectiveSpeed);
            Assert.AreEqual(0,s.Count);
            Assert.IsFalse(s.TryPlan());
        }

        [Test]
        public void OldSavesUseMediumAndNewSavesPreserveOff()
        {
            var data=JsonUtility.FromJson<LifeSnapshot>(
                "{\"schema\":1,\"minutes\":777,\"needs\":[12,30,40,50,60,70],\"x\":1,\"z\":-5.5}");
            var s=LifeSession.Restore(data);
            Assert.AreEqual(AutonomyLevel.Medium,s.Autonomy);
            Assert.AreEqual(12,s.Need(0)); Assert.AreEqual(777,s.Minutes);
            s.SetAutonomy(AutonomyLevel.Off);
            var saved=s.Snapshot(data.Position);
            Assert.AreEqual(AutonomyLevel.Off,LifeSession.Restore(saved).Autonomy);
            Assert.AreEqual(new Vector2(1,-5.5f),saved.Position);
            saved.autonomy=4; Assert.IsFalse(saved.Valid());
            saved.autonomy=1; saved.manualUntil=double.NaN; Assert.IsFalse(saved.Valid());
        }
    }
}
