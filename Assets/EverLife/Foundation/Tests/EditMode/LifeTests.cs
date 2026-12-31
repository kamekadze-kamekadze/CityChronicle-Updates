using System;
using System.IO;
using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class LifeTests
    {
        [Test]
        public void SpeedPauseAndDayBoundary()
        {
            var s=new LifeSession();
            s.SetSpeed(0);
            s.Advance(100);
            Assert.AreEqual(480,s.Minutes);
            Assert.AreEqual(56,s.Need(0));
            foreach(int speed in new[]{1,2,3,5})
            {
                double before=s.Minutes;
                s.SetSpeed(speed); s.Advance(1);
                Assert.AreEqual(before+speed,s.Minutes);
            }
            s.SetSpeed(1); s.Advance(1440-s.Minutes);
            Assert.AreEqual(1440,s.Minutes);
            s.Advance(double.NaN); s.Advance(-3);
            Assert.AreEqual(1440,s.Minutes);
            for (int i=0;i<6;i++) Assert.That(s.Need(i),Is.InRange(0d,100d));
        }

        [Test]
        public void EveryActionRequiresArrivalAndRestoresItsOwnNeed()
        {
            for(int i=0;i<6;i++)
            {
                var s=new LifeSession();
                s.Add((HomeAction)i);
                double before=s.Need(i);
                Assert.IsFalse(s.Advance(10));
                Assert.Less(s.Need(i),before);
                s.Arrive();
                Assert.IsTrue(s.Advance((double)LifeSession.Durations[i]/s.EffectiveSpeed));
                Assert.Greater(s.Need(i),before);
                Assert.LessOrEqual(s.Need(i),100d);
                Assert.IsFalse(s.Using);
                Assert.AreEqual(0,s.Count);
            }
        }

        [Test]
        public void SleepRespectsPauseAndRestoresChosenRateOnCancel()
        {
            var s=new LifeSession();
            s.SetSpeed(2); s.Add(HomeAction.Sleep); s.Arrive();
            Assert.AreEqual(5,s.EffectiveSpeed);
            s.Advance(2); s.SetSpeed(0); s.Advance(100);
            Assert.AreEqual(10,s.Elapsed);
            s.SetSpeed(2); s.Cancel(0);
            Assert.AreEqual(2,s.EffectiveSpeed);
            Assert.AreEqual(0,s.Elapsed);
            double energy=s.Need(1); s.Advance(2);
            Assert.Less(s.Need(1),energy);
        }

        [Test]
        public void CancelPendingDoesNotRestartActiveJob()
        {
            var s=new LifeSession();
            for(int i=0;i<6;i++) Assert.IsTrue(s.Add((HomeAction)i));
            Assert.IsFalse(s.Add(HomeAction.Call));
            s.Arrive(); s.Advance(3); s.Cancel(1);
            Assert.AreEqual(3,s.Elapsed);
            Assert.IsTrue(s.Advance(12));
            Assert.AreEqual(HomeAction.Shower,s.Job(0));
            Assert.IsFalse(s.Using);
            Assert.AreEqual(4,s.Count);
        }

        [Test]
        public void RestoreIsIndependentAndRejectsBadFields()
        {
            var s=new LifeSession();
            s.Add(HomeAction.Call); s.Advance(9);
            var data=s.Snapshot(new Vector2(1f,2f));
            var copy=LifeSession.Restore(data);
            Assert.AreEqual(489,copy.Minutes);
            Assert.AreEqual(0,copy.Count);
            Assert.AreEqual(1,copy.Speed);
            data.needs[2]=double.NaN;
            Assert.Throws<ArgumentException>(()=>LifeSession.Restore(data));
            Assert.AreEqual(s.Need(2),copy.Need(2));
            data=s.Snapshot(Vector2.zero); data.schema=99;
            Assert.IsFalse(data.Valid());
        }

        [Test]
        public void CorruptMainDoesNotReplaceGoodBackup()
        {
            string root=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
            try
            {
                var store=new LifeStore(root);
                var s=new LifeSession();
                var point=new Vector2(1,-5.5f);
                Assert.IsTrue(store.Save(s.Snapshot(point),out string error),error);
                s.Advance(3);
                Assert.IsTrue(store.Save(s.Snapshot(point),out error),error);
                Assert.IsTrue(store.Load(out var current,out bool recovered));
                Assert.IsFalse(recovered); Assert.AreEqual(483,current.minutes);
                string file=Path.Combine(root,"life-v1.json");
                File.WriteAllText(file,"{}");
                Assert.IsTrue(store.Load(out var previous,out recovered));
                Assert.IsTrue(recovered); Assert.AreEqual(480,previous.minutes);
                Assert.AreEqual(point,previous.Position);
                Assert.IsTrue(store.Save(s.Snapshot(point),out error),error);
                File.WriteAllText(file,"{}");
                Assert.IsTrue(store.Load(out previous,out recovered));
                Assert.IsTrue(recovered); Assert.AreEqual(480,previous.minutes);
                File.WriteAllText(file+".bak","{}");
                Assert.IsFalse(store.Load(out _,out _));
            }
            finally { if(Directory.Exists(root)) Directory.Delete(root,true); }
        }
    }
}
