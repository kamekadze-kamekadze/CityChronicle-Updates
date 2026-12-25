using System;

namespace EverLife.Foundation
{
    [Serializable]
    public sealed class FrameSummary
    {
        public int frames;
        public int invalidFrames;
        public double seconds;
        public double averageFps;
        public double p50Ms;
        public double p95Ms;
        public double p99Ms;
        public double maxMs;
        public double onePercentLowFps;
        public int slowestOnePercentCount;
        public int framesOver50Ms;
        public int framesOver100Ms;
    }

    /// <summary>Identical lightweight observer in A/B. No sorting, formatting or allocations per sample.</summary>
    public sealed class FrameCapture
    {
        private readonly float[] milliseconds;
        private int count;
        private int invalid;
        private double sumMs;
        private double targetSeconds;
        private bool skipFirst;

        public FrameCapture(int capacity = 262144)
        {
            if (capacity <= 0) throw new ArgumentOutOfRangeException(nameof(capacity));
            milliseconds = new float[capacity];
        }

        public bool Running { get; private set; }
        public int Count => count;
        public double Seconds => sumMs / 1000d;
        public string Result { get; private set; } = "not_started";

        public void Start(double durationSeconds)
        {
            if (Running) throw new InvalidOperationException("Capture is already running.");
            if (double.IsNaN(durationSeconds) || double.IsInfinity(durationSeconds) || durationSeconds <= 0)
                throw new ArgumentOutOfRangeException(nameof(durationSeconds));
            count = invalid = 0;
            sumMs = 0;
            targetSeconds = durationSeconds;
            skipFirst = true; // Button activation may split a frame.
            Running = true;
            Result = "running";
        }

        public void Sample(float deltaSeconds)
        {
            if (!Running) return;
            if (skipFirst) { skipFirst = false; return; }
            float ms = deltaSeconds * 1000f;
            if (float.IsNaN(ms) || float.IsInfinity(ms) || ms <= 0)
            {
                invalid++;
                return;
            }
            if (count == milliseconds.Length)
            {
                Stop("capacity_exceeded");
                return;
            }
            milliseconds[count++] = ms;
            sumMs += ms;
            if (Seconds >= targetSeconds) Stop(invalid == 0 ? "completed" : "invalid_samples");
        }

        public void Stop(string reason)
        {
            if (!Running) return;
            Running = false;
            Result = reason;
        }

        public float GetMilliseconds(int index)
        {
            if (index < 0 || index >= count) throw new ArgumentOutOfRangeException(nameof(index));
            return milliseconds[index];
        }

        public FrameSummary Summarize()
        {
            if (Running) throw new InvalidOperationException("Stop before summarizing.");
            var result = new FrameSummary { frames = count, invalidFrames = invalid, seconds = Seconds };
            if (count == 0) return result;
            var sorted = new float[count];
            Array.Copy(milliseconds, sorted, count);
            Array.Sort(sorted);
            result.averageFps = count * 1000d / sumMs;
            result.p50Ms = Percentile(sorted, 0.50);
            result.p95Ms = Percentile(sorted, 0.95);
            result.p99Ms = Percentile(sorted, 0.99);
            result.maxMs = sorted[count - 1];
            result.slowestOnePercentCount = Math.Max(1, (int)Math.Ceiling(count * 0.01));
            double slowSum = 0;
            for (int i = count - result.slowestOnePercentCount; i < count; i++) slowSum += sorted[i];
            result.onePercentLowFps = result.slowestOnePercentCount * 1000d / slowSum;
            foreach (float ms in sorted)
            {
                if (ms > 50f) result.framesOver50Ms++;
                if (ms > 100f) result.framesOver100Ms++;
            }
            return result;
        }

        private static float Percentile(float[] sorted, double p) =>
            sorted[Math.Max(0, (int)Math.Ceiling(sorted.Length * p) - 1)];
    }
}
