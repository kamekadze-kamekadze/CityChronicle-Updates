using System;
using System.IO;
using NUnit.Framework;

namespace EverLife.Foundation.Tests
{
    public sealed class FoundationTests
    {
        private string directory;

        [SetUp]
        public void SetUp()
        {
            directory = Path.Combine(Path.GetTempPath(), "EverLifeTest-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(directory);
        }

        [TearDown]
        public void TearDown() => Directory.Delete(directory, true);

        [Test]
        public void RoundTripAndPreviousCopyRecovery()
        {
            var store = new TestStateStore(directory);
            Assert.That(store.Save(7, out string error), Is.True, error);
            Assert.That(store.Save(11, out error), Is.True, error);
            Assert.That(new TestStateStore(directory).Load(out int value, out bool recovered, out error),
                Is.True, error);
            Assert.That(value, Is.EqualTo(11));
            Assert.That(recovered, Is.False);
            File.WriteAllText(Path.Combine(directory, "foundation-state.json"), "{broken");
            Assert.That(store.Load(out value, out recovered, out error), Is.True, error);
            Assert.That(recovered, Is.True);
            Assert.That(value, Is.EqualTo(7));
            Assert.That(store.Save(13, out error), Is.True, error);
            File.WriteAllText(Path.Combine(directory, "foundation-state.json"), "{broken again");
            Assert.That(store.Load(out value, out recovered, out error), Is.True, error);
            Assert.That(value, Is.EqualTo(7));
        }

        [Test]
        public void MissingOrCorruptSlotFailsExplicitly()
        {
            var store = new TestStateStore(directory);
            Assert.That(store.Load(out _, out _, out string error), Is.False);
            Assert.That(error, Is.Not.Empty);
            Assert.That(store.Save(5, out error), Is.True, error);
            string path = Path.Combine(directory, "foundation-state.json");
            string original = File.ReadAllText(path);
            string tampered = original.Replace("\"value\": 5", "\"value\": 6");
            Assert.That(tampered, Is.Not.EqualTo(original));
            File.WriteAllText(path, tampered);
            Assert.That(store.Load(out _, out _, out error), Is.False);
            Assert.That(error, Is.Not.Empty);
        }

        [Test]
        public void FrameStatisticsKeepSlowFramesAndUseNearestRank()
        {
            var frames = new FrameCapture(8);
            frames.Start(10);
            frames.Sample(0.5f); // deliberately omitted partial first sample
            frames.Sample(0.01f);
            frames.Sample(0.02f);
            frames.Sample(0.06f);
            frames.Sample(0.12f);
            frames.Stop("manual_stop");
            FrameSummary result = frames.Summarize();
            Assert.That(result.frames, Is.EqualTo(4));
            Assert.That(result.averageFps, Is.EqualTo(4000d / 210).Within(0.01));
            Assert.That(result.p50Ms, Is.EqualTo(20).Within(0.01));
            Assert.That(result.p95Ms, Is.EqualTo(120).Within(0.01));
            Assert.That(result.p99Ms, Is.EqualTo(120).Within(0.01));
            Assert.That(result.onePercentLowFps, Is.EqualTo(1000d / 120).Within(0.01));
            Assert.That(result.framesOver50Ms, Is.EqualTo(2));
            Assert.That(result.framesOver100Ms, Is.EqualTo(1));
        }

        [Test]
        public void CaptureReportsInvalidSamplesAndOverflow()
        {
            var frames = new FrameCapture(1);
            frames.Start(30);
            frames.Sample(0.1f);
            frames.Sample(float.NaN);
            frames.Sample(0.01f);
            frames.Sample(0.01f);
            Assert.That(frames.Running, Is.False);
            Assert.That(frames.Result, Is.EqualTo("capacity_exceeded"));
            Assert.That(frames.Summarize().invalidFrames, Is.EqualTo(1));
        }

        [Test]
        public void CaptureAutomaticallyStopsAtRequestedDurationAndCanRestart()
        {
            var frames = new FrameCapture(16);
            frames.Start(0.1);
            frames.Sample(0.1f);
            frames.Sample(0.05f);
            frames.Sample(0.05f);
            Assert.That(frames.Running, Is.False);
            Assert.That(frames.Result, Is.EqualTo("completed"));
            Assert.That(frames.Count, Is.EqualTo(2));
            frames.Start(0.2);
            Assert.That(frames.Count, Is.Zero);
            frames.Stop("interrupted_background");
            Assert.That(frames.Result, Is.EqualTo("interrupted_background"));
        }
    }
}
