using System;
using System.IO;
using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class FamilyTreeTests
    {
        static void Meet(Household h,SocialAction action)
        {
            Assert.IsTrue(h.BeginMeeting(action),action.ToString());
            Assert.IsTrue(h.AdvanceTalk(Household.TalkDuration,true));
        }

        [Test]
        public void NewHouseholdStartsWithAliceAndSasha()
        {
            var h=new Household();
            Assert.AreEqual("Алиса",h.Tree[0].name);
            Assert.IsTrue(h.Tree[0].female);
            Assert.AreEqual("Саша",h.Tree[1].name);
            Assert.IsFalse(h.Tree[1].female);
            Assert.IsFalse(h.Tree.Related(0,1));
            Assert.AreEqual(2,h.AddRelative(0,RelativeKind.Mother));
            Assert.AreNotEqual(h.Tree[0].name,h.Tree[2].name);
            var snap=h.Snapshot(Vector2.zero,Vector2.one);
            Assert.IsTrue(snap.Valid());
            snap.family[0].female=false;
            Assert.IsFalse(snap.Valid());
            snap.family[0].name="Алекс";
            Assert.IsFalse(snap.Valid());
            snap.schema=6;
            // "Анна" was not the generated name at index 2 before this update.
            Assert.IsFalse(snap.Valid());
            snap.family[2].name="Алиса";
            Assert.IsTrue(snap.Valid());
            snap.family[1].female=true;
            Assert.IsFalse(snap.Valid());
        }

        [Test]
        public void MigrateAlexOnceAndKeepTheOtherAliceAndBothParents()
        {
            string root=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
            try
            {
                var store=new LifeStore(root);
                var h=new Household();
                h.Select(1);
                h[0].SetAutonomy(AutonomyLevel.Off);
                h.AddRelative(0,RelativeKind.Mother);
                h.AddRelative(1,RelativeKind.Son);
                var old=h.Snapshot(new Vector2(1,-5.5f),Household.SecondSpawn);
                old.schema=6;
                old.family[0].female=false;
                old.family[0].name="Алекс";
                old.family[2].name="Алиса";
                old.family[3].second=1;
                old.relationship.couple=old.relationship.married=old.relationship.hadPartner=true;
                old.relationship.weddings=1;
                old.relationship.friendship=new[]{31,42};
                old.relationship.romance=new[]{48,60};
                Assert.IsTrue(store.SaveFamily(old,out string error),error);
                string file=Path.Combine(root,"life-v1.json");
                string original=File.ReadAllText(file);
                Assert.IsTrue(store.LoadFamily(out var loaded,out _));
                var game=Household.Restore(loaded);
                Assert.AreEqual("Алекс",loaded.family[0].name);
                Assert.AreEqual("Алиса",game.Tree[0].name);
                Assert.IsTrue(game.Tree[0].female);
                Assert.AreEqual("Саша",game.Tree[1].name);
                Assert.AreEqual("Алиса",game.Tree[2].name);
                Assert.IsTrue(game.Tree[0].HasParent(2));
                Assert.IsTrue(game.Tree[3].HasParent(0) && game.Tree[3].HasParent(1));
                Assert.IsTrue(game.Bond.Married);
                Assert.AreEqual(1,game.Selected);
                Assert.AreEqual(AutonomyLevel.Off,game[0].Autonomy);
                var current=game.Snapshot(loaded.members[0].Position,loaded.members[1].Position);
                Assert.AreEqual(7,current.schema);
                Assert.AreEqual(loaded.relationship.romance,current.relationship.romance);
                Assert.AreEqual(loaded.relationship.friendship,current.relationship.friendship);
                Assert.AreEqual(loaded.members[0].needs,current.members[0].needs);
                Assert.IsTrue(store.SaveFamily(current,out error),error);
                Assert.IsTrue(store.SaveFamily(current,out error),error);
                Assert.AreEqual(original,File.ReadAllText(file+".pre-alice"));
                Assert.IsTrue(store.LoadFamily(out var saved,out bool recovered));
                Assert.IsFalse(recovered);
                Assert.AreEqual("Алиса",Household.Restore(saved).Tree[0].name);
                File.WriteAllText(file,"{}");
                Assert.IsTrue(store.LoadFamily(out saved,out recovered));
                Assert.IsTrue(recovered);
                Assert.IsTrue(Household.Restore(saved).Tree[3].HasParent(0));
            }
            finally { if (Directory.Exists(root)) Directory.Delete(root,true); }
        }

        [Test]
        public void CombinedProfileReachesTheExpectedFamilyStateBeforeBuild()
        {
            var data=new Household().Snapshot(Vector2.zero,Vector2.one);
            data.relationship.couple=true;
            data.relationship.friendship=new[]{42,42};
            data.relationship.romance=new[]{40,40};
            data.members[0].needs[2]=9;
            var h=Household.Restore(data);
            h.Select(1);
            Assert.IsTrue(h.BeginMeeting(SocialAction.Cheer));
            h.Select(0);
            Assert.IsTrue(h.AdvanceTalk(12,true));
            Meet(h,SocialAction.Flirt);
            Assert.IsTrue(h.Bond.LastRefused);
            Meet(h,SocialAction.Argue);
            Meet(h,SocialAction.MakeUp);
            Meet(h,SocialAction.Propose);
            Assert.IsTrue(h.Bond.Engaged);
            Meet(h,SocialAction.Wedding);
            Assert.IsTrue(h.Bond.Married);
            Assert.AreEqual(2,h.AddRelative(0,RelativeKind.Mother));
            Assert.AreEqual(3,h.AddRelative(0,RelativeKind.Son));
            Assert.AreEqual(4,h.AddRelative(1,RelativeKind.Daughter));
            Meet(h,SocialAction.Divorce);
            Assert.AreEqual(7,h.Conversations);
            Assert.AreEqual(3386,h.Bond.CompletedMask);
            Assert.AreEqual(1,h.Bond.Refusals);
            Assert.AreEqual(45,h.Bond.Friendship(0));
            Assert.AreEqual(31,h.Bond.Friendship(1));
            Assert.AreEqual(0,h.Bond.Romance(0));
            Assert.AreEqual(0,h.Bond.Romance(1));
            var json=JsonUtility.ToJson(h.Snapshot(Vector2.zero,Vector2.one));
            var copy=Household.Restore(JsonUtility.FromJson<HouseholdSnapshot>(json));
            Assert.AreEqual(5,copy.Tree.Count);
            Assert.IsTrue(copy.Tree.Siblings(3,4));
            Assert.IsTrue(copy.Tree.Related(2,4));
            Assert.AreEqual(1,copy.Bond.Divorces);
        }

        [Test]
        public void SiblingsCanTalkButCannotRomanceEvenAfterReload()
        {
            var h=new Household();
            Assert.IsTrue(h.BeginMeeting(SocialAction.Chat));
            Assert.AreEqual(-1,h.AddRelative(0,RelativeKind.SharedParent));
            h.CancelTalk();
            Assert.AreEqual(2,h.AddRelative(0,RelativeKind.SharedParent));
            Assert.IsTrue(h.Tree.Siblings(0,1));
            Meet(h,SocialAction.Argue);
            Meet(h,SocialAction.MakeUp);
            h=Household.Restore(h.Snapshot(Vector2.zero,Vector2.one));
            Assert.IsTrue(h.Bond.Relatives);
            foreach (var action in new[]{SocialAction.Flirt,SocialAction.Couple,SocialAction.Propose,SocialAction.Wedding})
                Assert.IsFalse(h.BeginMeeting(action));
            Assert.AreEqual(0,h.Bond.Romance(0));
            Assert.AreEqual(0,h.Bond.Romance(1));
            Meet(h,SocialAction.Chat);
            var data=h.Snapshot(Vector2.zero,Vector2.one);
            data.relationship.couple=true;
            Assert.IsFalse(data.Valid());
        }

        [Test]
        public void CommonAncestorsPersistAndAChildDoesNotMakeParentsSiblings()
        {
            var h=new Household();
            int mother=h.AddRelative(0,RelativeKind.Mother);
            int father=h.AddRelative(0,RelativeKind.Father);
            Assert.AreEqual(-1,h.AddRelative(0,RelativeKind.Mother));
            int sister=h.AddRelative(0,RelativeKind.Sister);
            int son=h.AddRelative(0,RelativeKind.Son);
            int cousin=h.AddRelative(sister,RelativeKind.Daughter);
            Assert.IsTrue(h.Tree[sister].HasParent(mother));
            Assert.IsTrue(h.Tree[sister].HasParent(father));
            Assert.IsTrue(h.Tree.Siblings(0,sister));
            Assert.IsTrue(h.Tree.Related(son,cousin));
            Assert.IsTrue(h.Tree.Related(son,mother));
            Assert.IsFalse(h.Tree.Related(mother,father));
            Assert.IsFalse(h.Tree.Related(0,1));
            var data=h.Snapshot(Vector2.zero,Vector2.one);
            Assert.IsTrue(data.Valid());
            data.family[mother].first=1;
            Assert.IsFalse(data.Valid());
            Assert.IsFalse(h.Tree[mother].HasParent(0));
            data=h.Snapshot(Vector2.zero,Vector2.one);
            data.family[son].first=99;
            Assert.IsFalse(data.Valid());
        }

        [Test]
        public void AutoParentAndSiblingNeedTwoFreeSlots()
        {
            var h=new Household();
            for(int i=2;i<FamilyTree.Limit-1;i++)
                Assert.AreEqual(i,h.AddRelative(0,RelativeKind.Daughter));
            Assert.AreEqual(-1,h.AddRelative(1,RelativeKind.Brother));
            Assert.AreEqual(0,h.Tree[1].first);
            Assert.AreEqual(FamilyTree.Limit-1,h.AddRelative(0,RelativeKind.Father));
            Assert.AreEqual(-1,h.AddRelative(0,RelativeKind.Son));
            Assert.AreEqual(FamilyTree.Limit,h.Tree.Count);
            Assert.IsTrue(h.Snapshot(Vector2.zero,Vector2.one).Valid());
        }

        [Test]
        public void MigrateVersionTenAndKeepBothParentsAfterDivorce()
        {
            string root=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
            try
            {
                var store=new LifeStore(root);
                var old=new Household().Snapshot(Vector2.zero,Vector2.one);
                old.schema=5; old.family=null; old.selected=1;
                old.relationship.couple=true;
                old.relationship.friendship=new[]{42,42};
                old.relationship.romance=new[]{40,40};
                Assert.IsTrue(store.SaveFamily(old,out string error),error);
                string original=File.ReadAllText(Path.Combine(root,"life-v1.json"));
                Assert.IsTrue(store.LoadFamily(out var pair,out _));
                var h=Household.Restore(pair);
                Assert.AreEqual(1,h.Selected);
                Assert.IsTrue(h.Bond.Couple);
                Assert.AreEqual(40,h.Bond.Romance(0));
                Assert.AreEqual(-1,h.AddRelative(0,RelativeKind.SharedParent));
                Meet(h,SocialAction.Propose); Meet(h,SocialAction.Wedding);
                int son=h.AddRelative(0,RelativeKind.Son);
                int daughter=h.AddRelative(1,RelativeKind.Daughter);
                Meet(h,SocialAction.Divorce);
                Assert.IsTrue(store.SaveFamily(h.Snapshot(Vector2.zero,Vector2.one),out error),error);
                Assert.AreEqual(original,File.ReadAllText(Path.Combine(root,"life-v1.json.pre-family")));
                Assert.IsTrue(store.LoadFamily(out var data,out bool recovered));
                Assert.IsFalse(recovered);
                var copy=Household.Restore(data);
                Assert.AreEqual(1,copy.Bond.Divorces);
                Assert.IsFalse(copy.Bond.Married);
                Assert.IsTrue(copy.Tree.Siblings(son,daughter));
                Assert.IsTrue(copy.Tree[daughter].HasParent(0));
                Assert.IsTrue(copy.Tree[son].HasParent(1));
                Assert.IsFalse(copy.Tree.Related(0,1));
                Assert.IsFalse(copy.CanAddRelative(0,RelativeKind.SharedParent));
                Assert.IsTrue(copy.BeginMeeting(SocialAction.Flirt));
                File.WriteAllText(Path.Combine(root,"life-v1.json"),"{}");
                Assert.IsTrue(store.LoadFamily(out var backup,out recovered));
                Assert.IsTrue(recovered);
                Assert.AreEqual(5,backup.schema);
            }
            finally { if (Directory.Exists(root)) Directory.Delete(root,true); }
        }
    }
}
