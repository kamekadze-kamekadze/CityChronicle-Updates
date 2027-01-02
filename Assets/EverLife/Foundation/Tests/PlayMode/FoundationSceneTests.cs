using System.Collections;
using NUnit.Framework;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.TestTools;

namespace EverLife.Foundation.Tests
{
    public sealed class FoundationSceneTests
    {
        // A literal 0 can select SendMessage(string, SendMessageOptions) and
        // discard the value. Always use the explicit payload overload for ints.
        private static void SendInt(GameObject target, string method, int value)
        {
            target.SendMessage(method, (object)value, SendMessageOptions.RequireReceiver);
        }

        [UnityTest]
        public IEnumerator ResidentialSceneBootsWithBatchedGeometryAndCamera()
        {
            yield return SceneManager.LoadSceneAsync("ResidentialLot", LoadSceneMode.Single);
            yield return null;
            var lot = GameObject.Find("Residential Lot");
            Assert.That(lot, Is.Not.Null);
            Assert.That(GameObject.Find("Foundation Geometry"), Is.Null);
            Assert.That(lot.GetComponentsInChildren<MeshRenderer>().Length, Is.InRange(12, 64));
            Assert.That(Camera.main, Is.Not.Null);
            Assert.That(Camera.main.orthographic, Is.True);
            Assert.That(GameObject.Find("Вид дома"), Is.Not.Null);
            Assert.That(GameObject.Find("Сытость"), Is.Not.Null);
            Assert.That(GameObject.Find("Настроение"), Is.Not.Null);
            Assert.That(Application.targetFrameRate, Is.EqualTo(60));
            var outside = lot.transform.Find("Exterior Shell").gameObject;
            var interior = lot.transform.Find("Furnished Cutaway").gameObject;
            Assert.That(outside.activeSelf, Is.True);
            Assert.That(interior.activeSelf, Is.False);
            var lab = GameObject.Find("EverLife Technical Lab");
            lab.SendMessage("ExplainMood");
            SendInt(lab, "OpenWheel", 5);
            Assert.That(GameObject.Find("Флирт по телефону · 15 мин"), Is.Not.Null);
            lab.SendMessage("CloseWheel");
            Assert.That(GameObject.Find("Флирт по телефону · 15 мин"), Is.Null);
            lab.SendMessage("ShowTools", true);
            Assert.That(GameObject.Find("Поворот"), Is.Not.Null);
            lab.SendMessage("ShowTools", false);
            lab.SendMessage("ToggleInterior");
            yield return null;
            Assert.That(outside.activeSelf, Is.False);
            Assert.That(interior.activeSelf, Is.True);
            Assert.That(Camera.main.orthographicSize, Is.EqualTo(5.2f).Within(.001f));
            lab.SendMessage("ToggleInterior");
            Assert.That(outside.activeSelf, Is.True);
            Assert.That(interior.activeSelf, Is.False);
            var actor = lot.transform.Find("Resident");
            Assert.That(actor, Is.Not.Null);
            Assert.IsNotNull(actor.Find("Body/Chestnut bun"));
            Assert.IsNotNull(lot.transform.Find("Resident 2/Body/Hair"));
            Assert.IsNotNull(GameObject.Find("Алиса"));
            Assert.IsNotNull(GameObject.Find("Саша"));
            Assert.IsNull(GameObject.Find("Алекс"));
            Assert.That(actor.Find("Active resident marker").gameObject.activeSelf,Is.True);
            lab.SendMessage("SetResidentSelected", false);
            Assert.That(actor.Find("Active resident marker").gameObject.activeSelf,Is.False);
            lab.SendMessage("SetResidentSelected", true);
            Assert.That(actor.Find("Active resident marker").gameObject.activeSelf,Is.True);
            var before = actor.position;
            var goal = new Vector2(1f, -6.5f);
            lab.SendMessage("MoveResidentTo", goal);
            // An invalid command preserves any pending route. Wait for the valid one to finish.
            const float arrivalTolerance = .0001f;
            float deadline = Time.realtimeSinceStartup + 6f;
            while (Vector2.Distance(new Vector2(actor.position.x, actor.position.z), goal) > arrivalTolerance
                   && Time.realtimeSinceStartup < deadline)
                yield return null;
            Assert.That(Vector2.Distance(new Vector2(actor.position.x, actor.position.z), goal),
                Is.LessThanOrEqualTo(arrivalTolerance), "Resident did not reach the requested cell within 6 s.");
            Assert.That(Vector3.Distance(before, actor.position), Is.GreaterThan(.5f));
            var reached = actor.position;
            lab.SendMessage("MoveResidentTo", new Vector2(99f,99f));
            float observeUntil = Time.realtimeSinceStartup + .2f;
            do
            {
                yield return null;
                Assert.That(Vector3.Distance(reached, actor.position), Is.LessThan(.05f),
                    "Resident moved after an out-of-bounds command issued at rest.");
            } while (Time.realtimeSinceStartup < observeUntil);
            // The default medium mode is idle. Full mode should pick a job unaided.
            Assert.That(GameObject.Find("Автономия"), Is.Not.Null);
            lab.SendMessage("CycleAutonomy");
            deadline=Time.realtimeSinceStartup+3f;
            while(GameObject.Find("Очередь 1")==null && Time.realtimeSinceStartup<deadline)
                yield return null;
            Assert.That(GameObject.Find("Очередь 1"), Is.Not.Null);
            SendInt(lab, "SetLifeSpeed", 0);
            reached=actor.position;
            SendInt(lab, "OpenWheel", 0);
            Assert.That(GameObject.Find("Действия"), Is.Not.Null);
            SendInt(lab, "QueueFixture", 0);
            Assert.That(GameObject.Find("Действия"), Is.Null);
            Assert.That(GameObject.Find("Очередь 1"), Is.Not.Null);
            Assert.That(GameObject.Find("Очередь 2"), Is.Null,
                "Manual order must replace the autonomous job immediately.");
            lab.SendMessage("CycleAutonomy"); // Full to Off must preserve manual commands.
            Assert.That(GameObject.Find("Очередь 1"), Is.Not.Null);
            float pauseUntil=Time.realtimeSinceStartup+.25f;
            do
            {
                yield return null;
                Assert.That(Vector3.Distance(reached,actor.position),Is.LessThan(.05f),
                    "A queued action moved the resident while paused.");
            } while(Time.realtimeSinceStartup<pauseUntil);
            SendInt(lab, "QueueFixture", 1);
            Assert.That(GameObject.Find("Очередь 2"), Is.Not.Null);
            SendInt(lab, "CancelOrder", 1);
            Assert.That(GameObject.Find("Очередь 2"), Is.Null);
            SendInt(lab, "SetLifeSpeed", 5);
            deadline=Time.realtimeSinceStartup+15f;
            while(GameObject.Find("Очередь 1")!=null && Time.realtimeSinceStartup<deadline)
                yield return null;
            Assert.That(GameObject.Find("Очередь 1"), Is.Null);
            Assert.That(Vector2.Distance(new Vector2(actor.position.x,actor.position.z),
                new Vector2(-.75f,.5f)), Is.LessThan(.001f));
            foreach (var filter in lot.GetComponentsInChildren<MeshFilter>(true))
                Assert.That(filter.sharedMesh.vertexCount, Is.GreaterThan(0));
        }

        [UnityTest]
        public IEnumerator SwitchCancelAndPassFridgeToOtherResident()
        {
            yield return SceneManager.LoadSceneAsync("ResidentialLot", LoadSceneMode.Single);
            yield return null;
            var lab=GameObject.Find("EverLife Technical Lab");
            var first=GameObject.Find("Resident").transform;
            var second=GameObject.Find("Resident 2").transform;
            SendInt(lab,"SetLifeSpeed",0);
            SendInt(lab,"SwitchResident",1);
            Assert.IsTrue(second.Find("Active resident marker").gameObject.activeSelf);
            Assert.IsFalse(first.Find("Active resident marker").gameObject.activeSelf);
            lab.SendMessage("Invite",true);
            Assert.IsNotNull(GameObject.Find("Очередь 1"));
            SendInt(lab,"SwitchResident",0);
            SendInt(lab,"CancelOrder",0);
            Assert.IsNull(GameObject.Find("Очередь 1"));
            SendInt(lab,"QueueFixture",0);
            SendInt(lab,"SwitchResident",1);
            Assert.IsNull(GameObject.Find("Очередь 1"));
            SendInt(lab,"QueueFixture",0);
            var position=second.position;
            SendInt(lab,"SetLifeSpeed",1);
            float until=Time.realtimeSinceStartup+.3f;
            do { yield return null; } while(Time.realtimeSinceStartup<until);
            Assert.Less(Vector3.Distance(position,second.position),.001f);
            SendInt(lab,"SwitchResident",0);
            SendInt(lab,"CancelOrder",0);
            SendInt(lab,"SwitchResident",1);
            Assert.IsNotNull(GameObject.Find("Очередь 1"));
            SendInt(lab,"SetLifeSpeed",5);
            until=Time.realtimeSinceStartup+15f;
            while(GameObject.Find("Очередь 1")!=null && Time.realtimeSinceStartup<until)
                yield return null;
            Assert.IsNull(GameObject.Find("Очередь 1"));
            Assert.Less(Vector2.Distance(new Vector2(second.position.x,second.position.z),
                new Vector2(-.75f,.5f)),.001f);
        }

        [UnityTest]
        public IEnumerator SocialPanelOpensAndCancelsFromTheOtherResident()
        {
            yield return SceneManager.LoadSceneAsync("ResidentialLot",LoadSceneMode.Single);
            yield return null;
            var lab=GameObject.Find("EverLife Technical Lab");
            Assert.IsNotNull(GameObject.Find("Отношения"));
            SendInt(lab,"SetLifeSpeed",0);
            lab.SendMessage("OpenSocial");
            Assert.IsNotNull(GameObject.Find("Общение дома"));
            Assert.IsNotNull(GameObject.Find("Флиртовать"));
            Assert.IsNotNull(GameObject.Find("Помириться"));
            SendInt(lab,"ChooseMeeting",5); // No argument yet.
            Assert.IsNotNull(GameObject.Find("Общение дома"));
            SendInt(lab,"ChooseMeeting",4);
            Assert.IsNull(GameObject.Find("Общение дома"));
            Assert.IsNotNull(GameObject.Find("Очередь 1"));
            SendInt(lab,"SwitchResident",1);
            SendInt(lab,"CancelOrder",0);
            Assert.IsNull(GameObject.Find("Очередь 1"));
            lab.SendMessage("OpenSocial");
            SendInt(lab,"ChooseMeeting",0);
            Assert.IsNull(GameObject.Find("Общение дома"));
            Assert.IsNotNull(GameObject.Find("Очередь 1"));
            SendInt(lab,"SetLifeSpeed",5);
            float deadline=Time.realtimeSinceStartup+15f;
            while(GameObject.Find("Очередь 1")!=null && Time.realtimeSinceStartup<deadline)
                yield return null;
            Assert.IsNull(GameObject.Find("Очередь 1"));
        }

        [UnityTest]
        public IEnumerator NurseryRequiresAPairAndReturnsToGame()
        {
            yield return SceneManager.LoadSceneAsync("ResidentialLot",LoadSceneMode.Single);
            yield return null;
            var lab=GameObject.Find("EverLife Technical Lab");
            SendInt(lab,"SetLifeSpeed",0);
            Assert.IsNotNull(GameObject.Find("Детская"));
            lab.SendMessage("OpenNursery");
            Assert.IsNotNull(GameObject.Find("Общение дома"));
            Assert.IsNull(GameObject.Find("Запланировать ребёнка"));
            lab.SendMessage("CloseSocial");
            Assert.IsNull(GameObject.Find("Общение дома"));
            lab.SendMessage("ToggleInterior");
            var room=GameObject.Find("Furnished Cutaway");
            Assert.IsNotNull(room);
            var basket=room.transform.Find("Sleeping basket");
            Assert.IsNotNull(basket);
            Assert.IsFalse(basket.gameObject.activeSelf);
            var toddler=room.transform.Find("Toddler");
            Assert.IsNotNull(toddler);
            Assert.IsFalse(toddler.gameObject.activeSelf);
            var skin=toddler.GetComponent<SkinnedMeshRenderer>();
            Assert.IsNotNull(skin);
            Assert.AreEqual(5,skin.bones.Length);
            Assert.AreEqual(5,skin.sharedMesh.bindposes.Length);
            Assert.IsNotNull(room.transform.Find("Coral block"));
            lab.SendMessage("OpenSocial");
            Assert.IsNotNull(GameObject.Find("Стать парой"));
            lab.SendMessage("CloseSocial");
        }

        [UnityTest]
        public IEnumerator FamilyPanelRequiresConfirmationAndBlocksRomanceWithSiblings()
        {
            yield return SceneManager.LoadSceneAsync("ResidentialLot",LoadSceneMode.Single);
            yield return null;
            var lab=GameObject.Find("EverLife Technical Lab");
            SendInt(lab,"SetLifeSpeed",0);
            lab.SendMessage("OpenSocial");
            Assert.IsNotNull(GameObject.Find("Предложение"));
            Assert.IsNotNull(GameObject.Find("Свадьба"));
            Assert.IsNotNull(GameObject.Find("Развод"));
            lab.SendMessage("OpenTree");
            Assert.IsNotNull(GameObject.Find("+ Общая мать"));
            SendInt(lab,"PickRelative",6);
            Assert.IsNotNull(GameObject.Find("Подтвердить"));
            Assert.IsNull(GameObject.Find("Родственник 2"));
            lab.SendMessage("ConfirmRelative");
            Assert.IsNotNull(GameObject.Find("Родственник 2"));
            Assert.IsNotNull(GameObject.Find("Родственник 1"));
            SendInt(lab,"FocusRelative",2);
            Assert.IsNotNull(GameObject.Find("Родственник 0"));
            Assert.IsNotNull(GameObject.Find("Родственник 1"));
            lab.SendMessage("OpenSocial");
            SendInt(lab,"ChooseMeeting",3);
            Assert.IsNotNull(GameObject.Find("Общение дома"));
            Assert.IsNull(GameObject.Find("Очередь 1"));
            SendInt(lab,"ChooseMeeting",0);
            Assert.IsNotNull(GameObject.Find("Очередь 1"));
        }

        [UnityTest]
        public IEnumerator TechnicalLabBootsWithCameraAndControls()
        {
            // Read-only scene smoke test; do not exercise save writes here.
            yield return SceneManager.LoadSceneAsync("TechnicalLab", LoadSceneMode.Single);
            yield return null;
            Assert.That(Camera.main, Is.Not.Null);
            Assert.That(GameObject.Find("Foundation Geometry"), Is.Not.Null);
            Assert.That(GameObject.Find("Technical Lab UI"), Is.Not.Null);
            Assert.That(Application.targetFrameRate, Is.EqualTo(60));
            var input = GameObject.Find("Technical Lab Input");
            Assert.That(input, Is.Not.Null);
        }
    }
}
