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
            Assert.That(lot.GetComponentsInChildren<MeshRenderer>().Length, Is.InRange(12, 48));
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
