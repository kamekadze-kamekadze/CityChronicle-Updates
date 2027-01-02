using System;
using System.IO;
using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class RelationshipTests
    {
        static void Meet(Household h,SocialAction action)
        {
            Assert.IsTrue(h.BeginMeeting(action));
            Assert.IsTrue(h.AdvanceTalk(Household.TalkDuration,true));
            Assert.IsFalse(h.AdvanceTalk(12,true));
        }

        [Test]
        public void CancelAndSwitchKeepTheOriginalSpeakerAndApplyEffectsOnlyOnce()
        {
            var h=new Household();
            Assert.IsFalse(h.BeginMeeting((SocialAction)99));
            Assert.IsTrue(h.BeginMeeting(SocialAction.Argue));
            Assert.IsFalse(h.AdvanceTalk(20,false));
            Assert.IsFalse(h.AdvanceTalk(11,true));
            h.CancelTalk();
            Assert.IsFalse(h.Bond.Conflict);
            Assert.AreEqual(0,h.Bond.Friendship(0));
            Assert.AreEqual(Emotion.Calm,h[1].Mood);
            Assert.IsTrue(h.BeginMeeting(SocialAction.Chat));
            h.Select(1);
            Assert.IsTrue(h.AdvanceTalk(12,true));
            Assert.AreEqual(6,h.Bond.Friendship(0));
            Assert.AreEqual(8,h.Bond.Friendship(1));
            Assert.AreEqual(1,h.Conversations);
        }

        [Test]
        public void RomanceNeedsAReceptiveListenerAndMutualInterestForCouple()
        {
            var h=new Household();
            Meet(h,SocialAction.Flirt);
            Assert.IsTrue(h.Bond.LastRefused);
            Assert.AreEqual(Emotion.Sad,h[0].Mood);
            Assert.AreEqual(Emotion.Calm,h[1].Mood);
            Assert.AreEqual(0,h.Bond.Romance(1));
            Meet(h,SocialAction.Chat);
            Meet(h,SocialAction.Joke);
            Meet(h,SocialAction.Flirt);
            Assert.IsFalse(h.Bond.LastRefused);
            Assert.AreEqual(12,h.Bond.Romance(0));
            Assert.AreEqual(10,h.Bond.Romance(1));
            Meet(h,SocialAction.Couple);
            Assert.IsTrue(h.Bond.LastRefused);
            Assert.IsFalse(h.Bond.Couple);
            Meet(h,SocialAction.Flirt);
            Meet(h,SocialAction.Couple);
            Assert.IsTrue(h.Bond.Couple);
            Assert.IsFalse(h.BeginMeeting(SocialAction.Couple));
            var copy=Household.Restore(h.Snapshot(Vector2.zero,Vector2.one));
            Assert.IsTrue(copy.Bond.Couple);
            Assert.AreEqual(Emotion.InLove,copy[1].Mood);
            Meet(copy,SocialAction.BreakUp);
            Assert.IsFalse(copy.Bond.Couple);
            Assert.IsFalse(copy.BeginMeeting(SocialAction.BreakUp));
            Assert.IsTrue(h.Bond.Couple);
        }

        [Test]
        public void ConflictAndReconciliationMatchTheDeviceTrial()
        {
            var h=new Household();
            h.Select(1);
            Assert.IsTrue(h.BeginMeeting(SocialAction.Cheer));
            h.Select(0);
            Assert.IsTrue(h.AdvanceTalk(12,true));
            Meet(h,SocialAction.Flirt);
            Meet(h,SocialAction.Argue);
            Assert.IsTrue(h.Bond.Conflict);
            Assert.AreEqual(Emotion.Angry,h[0].Mood);
            Assert.AreEqual(Emotion.Sad,h[1].Mood);
            Assert.IsFalse(h.BeginMeeting(SocialAction.Flirt));
            Meet(h,SocialAction.MakeUp);
            Assert.IsFalse(h.Bond.Conflict);
            Assert.IsFalse(h.BeginMeeting(SocialAction.MakeUp));
            Assert.AreEqual(58,h.Bond.CompletedMask);
            Assert.AreEqual(1,h.Bond.Refusals);
            Assert.AreEqual(6,h.Bond.Friendship(0));
            Assert.AreEqual(-3,h.Bond.Friendship(1));
            Assert.AreEqual(-2,h.Bond.Romance(0));
            Assert.AreEqual(-5,h.Bond.Romance(1));
            Assert.AreEqual(Emotion.Happy,h[0].Mood);
            Assert.AreEqual(Emotion.Happy,h[1].Mood);
        }

        [Test]
        public void ScoresAreBoundedAndMalformedPairsCannotReplaceLiveState()
        {
            var h=new Household();
            for(int i=0;i<30;i++) Meet(h,SocialAction.Chat);
            Assert.AreEqual(100,h.Bond.Friendship(1));
            for(int i=0;i<60;i++) { Meet(h,SocialAction.Argue); Meet(h,SocialAction.MakeUp); }
            Assert.That(h.Bond.Friendship(0),Is.InRange(-100,-1));
            Assert.That(h.Bond.Romance(1),Is.InRange(-100,-1));
            var saved=h.Snapshot(Vector2.zero,Vector2.one);
            saved.relationship.friendship[0]=101;
            Assert.IsFalse(saved.Valid());
            Assert.Less(h.Bond.Friendship(0),0);
            saved.relationship.friendship[0]=1;
            saved.relationship.romance=new int[1];
            Assert.IsFalse(saved.Valid());
            saved.relationship=null;
            Assert.IsFalse(saved.Valid());
        }

        [Test]
        public void OldPairUpgradesWithoutLosingStateAndNewMoodExpiresAfterReload()
        {
            string root=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
            try
            {
                var store=new LifeStore(root);
                var h=new Household();
                h.Select(1);
                h[0].SetAutonomy(AutonomyLevel.Off);
                var old=h.Snapshot(Vector2.zero,Vector2.one);
                old.schema=4; old.relationship=null;
                Assert.IsTrue(store.SaveFamily(old,out string error),error);
                string original=File.ReadAllText(Path.Combine(root,"life-v1.json"));
                Assert.IsTrue(store.LoadFamily(out var pair,out _));
                var game=Household.Restore(pair);
                Assert.AreEqual(1,game.Selected);
                Assert.AreEqual(0,game.Bond.Friendship(1));
                Assert.AreEqual(AutonomyLevel.Off,game[0].Autonomy);
                Meet(game,SocialAction.Argue);
                Assert.IsTrue(store.SaveFamily(game.Snapshot(Vector2.zero,Vector2.one),out error),error);
                Assert.AreEqual(original,File.ReadAllText(Path.Combine(root,"life-v1.json.pre-relationships")));
                Assert.IsTrue(store.LoadFamily(out var current,out bool recovered));
                Assert.IsFalse(recovered);
                Assert.AreEqual(8,current.schema);
                var copy=Household.Restore(current);
                Assert.IsTrue(copy.Bond.Conflict);
                Assert.AreEqual(-18,copy.Bond.Friendship(0));
                Assert.AreEqual(-5,copy.Bond.Romance(1));
                Assert.AreEqual(Emotion.Angry,copy[1].Mood);
                copy[1].Advance(60);
                Assert.AreEqual(Emotion.Calm,copy[1].Mood);
                Assert.IsTrue(copy.Bond.Conflict);
                current.members[0].socialUntil=double.NaN;
                Assert.IsFalse(current.Valid());
            }
            finally { if (Directory.Exists(root)) Directory.Delete(root,true); }
        }
    }
}
