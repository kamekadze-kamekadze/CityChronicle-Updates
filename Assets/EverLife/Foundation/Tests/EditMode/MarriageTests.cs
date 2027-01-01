using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class MarriageTests
    {
        static Household Pair(int score=40)
        {
            var data=new Household().Snapshot(Vector2.zero,Vector2.one);
            data.relationship.couple=true;
            data.relationship.friendship=new[]{score,score};
            data.relationship.romance=new[]{score,score};
            return Household.Restore(data);
        }

        static void Complete(Household h,SocialAction action)
        {
            Assert.IsTrue(h.BeginMeeting(action));
            Assert.IsTrue(h.AdvanceTalk(12,true));
            Assert.IsFalse(h.AdvanceTalk(12,true));
        }

        [Test]
        public void RefusalAndCancellationDoNotMarryOrEndThePair()
        {
            Assert.IsFalse(new Household().BeginMeeting(SocialAction.Propose));
            var h=Pair(29);
            Complete(h,SocialAction.Propose);
            Assert.IsTrue(h.Bond.LastRefused);
            Assert.IsTrue(h.Bond.Couple);
            Assert.IsFalse(h.Bond.Engaged);
            h=Pair(30);
            Complete(h,SocialAction.Propose);
            Assert.IsTrue(h.Bond.Engaged);
            Assert.IsFalse(h.BeginMeeting(SocialAction.BreakUp));
            Assert.IsTrue(h.BeginMeeting(SocialAction.Wedding));
            h.AdvanceTalk(11,true); h.Select(1); h.CancelTalk();
            Assert.AreEqual(0,h.Bond.Weddings);
            Complete(h,SocialAction.CancelEngagement);
            Assert.IsTrue(h.Bond.Couple);
            Assert.IsFalse(h.BeginMeeting(SocialAction.Wedding));
        }

        [Test]
        public void ConflictBlocksWeddingUntilReconciliationAndDivorceKeepsHistory()
        {
            var h=Pair();
            Complete(h,SocialAction.Propose);
            Complete(h,SocialAction.Argue);
            Assert.IsFalse(h.BeginMeeting(SocialAction.Wedding));
            Complete(h,SocialAction.MakeUp);
            Complete(h,SocialAction.Wedding);
            h=Household.Restore(h.Snapshot(Vector2.zero,Vector2.one));
            Assert.IsTrue(h.Bond.Married);
            Assert.IsFalse(h.Bond.Engaged);
            Assert.IsFalse(h.BeginMeeting(SocialAction.BreakUp));
            Assert.IsFalse(h.BeginMeeting(SocialAction.Wedding));
            Complete(h,SocialAction.Divorce);
            Assert.IsFalse(h.Bond.Couple);
            Assert.AreEqual(1,h.Bond.Weddings);
            Assert.AreEqual(1,h.Bond.Divorces);
            Assert.IsFalse(h.BeginMeeting(SocialAction.Divorce));
            Complete(h,SocialAction.Chat);
            Complete(h,SocialAction.Chat);
            for (int i=0;i<3;i++) Complete(h,SocialAction.Flirt);
            Complete(h,SocialAction.Couple);
            Complete(h,SocialAction.Propose);
            Complete(h,SocialAction.Wedding);
            Assert.AreEqual(2,h.Bond.Weddings);
            Assert.AreEqual(1,h.Bond.Divorces);
        }

        [Test]
        public void RejectImpossibleMarriageStates()
        {
            var s=Pair().Bond.Snapshot();
            s.engaged=s.married=true; s.weddings=1;
            Assert.IsFalse(s.Valid());
            s.engaged=false; s.couple=false;
            Assert.IsFalse(s.Valid());
            s.couple=true; s.divorces=2;
            Assert.IsFalse(s.Valid());
        }
    }
}
