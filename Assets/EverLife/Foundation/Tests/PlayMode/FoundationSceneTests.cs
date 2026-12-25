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
