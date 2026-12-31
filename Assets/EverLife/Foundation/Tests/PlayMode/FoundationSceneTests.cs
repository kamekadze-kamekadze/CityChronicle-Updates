using System.Collections;
using NUnit.Framework;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.TestTools;

namespace EverLife.Foundation.Tests
{
    public sealed class FoundationSceneTests
    {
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
            Assert.That(GameObject.Find("Поворот"), Is.Not.Null);
            Assert.That(Application.targetFrameRate, Is.EqualTo(60));
            var outside = lot.transform.Find("Exterior Shell").gameObject;
            var interior = lot.transform.Find("Furnished Cutaway").gameObject;
            Assert.That(outside.activeSelf, Is.True);
            Assert.That(interior.activeSelf, Is.False);
            var lab = GameObject.Find("EverLife Technical Lab");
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
            foreach (var filter in lot.GetComponentsInChildren<MeshFilter>(true))
                Assert.That(filter.sharedMesh.vertexCount, Is.GreaterThan(0));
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
