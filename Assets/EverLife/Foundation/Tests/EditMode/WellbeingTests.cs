using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class WellbeingTests
    {
        private static LifeSession NewResident(int low=-1,double amount=8)
        {
            var data=new LifeSession().Snapshot(Vector2.zero);
            for (int i=0;i<6;i++) data.needs[i]=i==low ? amount : 55;
            return LifeSession.Restore(data);
        }

        [TestCase(0,Emotion.Tense)]
        [TestCase(1,Emotion.Tired)]
        [TestCase(2,Emotion.Embarrassed)]
        [TestCase(3,Emotion.Tense)]
        [TestCase(4,Emotion.Angry)]
        [TestCase(5,Emotion.Sad)]
        public void DeficitsHaveSpecificCauses(int index,Emotion expected)
        {
            var s=NewResident(index);
            Assert.AreEqual(index,s.FocusNeed);
            Assert.AreEqual(expected,s.Mood);
        }

        [Test]
        public void MoodBiasOnlyBreaksCloseCallsWithinTheAllowedThreshold()
        {
            var data=NewResident(5,15).Snapshot(Vector2.zero);
            data.needs[0]=14;
            var s=LifeSession.Restore(data);
            Assert.AreEqual(Emotion.Sad,s.Mood);
            Assert.IsTrue(s.TryPlan());
            Assert.AreEqual(HomeAction.Call,s.Job(0));
            data.autonomy=(int)AutonomyLevel.Minimal; data.needs[5]=15.5;
            s=LifeSession.Restore(data);
            Assert.IsTrue(s.TryPlan());
            Assert.AreEqual(HomeAction.Eat,s.Job(0));
        }

        [Test]
        public void HungerRestAndPausedTime()
        {
            var s=NewResident(0,2);
            s.Advance(10);
            Assert.AreEqual(99d,s.Health,.0001);
            s.SetSpeed(0); s.Advance(120);
            Assert.AreEqual(99d,s.Health,.0001);
            s.SetSpeed(1); s.Add(HomeAction.Eat); s.Arrive(); s.Advance(15);
            s.Add(HomeAction.Relax); s.Arrive(); s.Advance(25);
            Assert.AreEqual(100d,s.Health);
            Assert.AreEqual(Emotion.Happy,s.Mood);
            s.Advance(46);
            Assert.AreEqual(Emotion.Calm,s.Mood);
        }

        [Test]
        public void OdorClearsInShowerAndCannotReappearOnLoad()
        {
            var s=NewResident(2,5);
            Assert.IsTrue(s.Odor); Assert.Less(s.SocialFactor,1d);
            s.Add(HomeAction.Shower); s.Arrive(); s.Advance(2);
            Assert.IsTrue(s.Odor);
            s.Advance(10);
            Assert.IsFalse(s.Odor);
            Assert.IsFalse(LifeSession.Restore(s.Snapshot(Vector2.zero)).Odor);
        }

        [Test]
        public void ExhaustionRespectsMovementPauseAndManualOrders()
        {
            var s=NewResident(1,0);
            s.Advance(1,true); Assert.IsFalse(s.Napping);
            s.Advance(1); Assert.IsTrue(s.Napping);
            Assert.IsFalse(s.TryPlan());
            s.SetSpeed(0); s.Advance(90);
            Assert.IsTrue(s.Napping);
            s.SetSpeed(1); s.Advance(4);
            Assert.Greater(s.Need(1),0d);
            s.Add(HomeAction.Eat); Assert.IsFalse(s.Napping);
            Assert.AreEqual(HomeAction.Eat,s.Job(0));
        }

        [Test]
        public void AccidentFiresOnceAndExpiresAcrossSave()
        {
            var s=NewResident(3,0);
            s.Advance(1);
            Assert.IsTrue(s.Embarrassed); Assert.AreEqual(60d,s.Need(3));
            Assert.Less(s.Need(2),31d);
            var saved=JsonUtility.ToJson(s.Snapshot(Vector2.zero));
            s=LifeSession.Restore(JsonUtility.FromJson<LifeSnapshot>(saved));
            s.Advance(59); Assert.IsTrue(s.Embarrassed);
            s.Advance(1); Assert.IsFalse(s.Embarrassed);
            Assert.Greater(s.Need(2),24d);
        }

        [Test]
        public void FlirtOnlyRewardsCompletionAndNeverReplacesRegularCall()
        {
            var s=NewResident(5,10);
            Assert.IsTrue(s.TryPlan()); Assert.AreEqual(HomeAction.Call,s.Job(0));
            s.Add(HomeAction.Flirt); s.Arrive(); s.Advance(10); s.Cancel(0);
            Assert.AreNotEqual(Emotion.InLove,s.Mood);
            s.Add(HomeAction.Flirt); s.Arrive(); s.Advance(15);
            Assert.AreEqual(Emotion.InLove,s.Mood);
            s=LifeSession.Restore(s.Snapshot(Vector2.zero));
            s.Advance(119); Assert.AreEqual(Emotion.InLove,s.Mood);
            s.Advance(1); Assert.AreEqual(Emotion.Calm,s.Mood);
        }

        [Test]
        public void OlderSnapshotsUpgradeAndInvalidTimersAreRejected()
        {
            var data=NewResident().Snapshot(Vector2.zero);
            data.schema=2; data.health=0; data.autonomy=1;
            var s=LifeSession.Restore(data);
            Assert.AreEqual(100d,s.Health);
            Assert.AreEqual(AutonomyLevel.Minimal,s.Autonomy);
            data=s.Snapshot(Vector2.zero); Assert.AreEqual(3,data.schema);
            data.napUntil=double.NaN; Assert.IsFalse(data.Valid());
            data.napUntil=0; data.health=101; Assert.IsFalse(data.Valid());
            data.health=100; data.focusNeed=6; Assert.IsFalse(data.Valid());
        }
    }
}
