using System;
using System.Collections.Generic;
using UnityEngine;

namespace EverLife.Foundation
{
    // Stable ordering for the six needs in save schema 1. One action per need.
    public enum HomeAction { Eat, Sleep, Shower, Toilet, Relax, Call }

    public sealed class LifeSession
    {
        public const int Limit = 6;
        public static readonly int[] Durations = { 15, 180, 12, 5, 25, 15 };
        static readonly float[] LossPerHour = { 7, 4.5f, 4, 9, 4, 3 };
        static readonly float[] Gain = { 60, 65, 75, 100, 45, 50 };
        readonly double[] values = { 56, 64, 72, 81, 52, 48 };
        readonly List<HomeAction> jobs = new List<HomeAction>(Limit);
        public double Minutes { get; private set; } = 8 * 60;
        public int Speed { get; private set; } = 1;
        public int Count => jobs.Count;
        public HomeAction Job(int i) => jobs[i];
        public double Need(int i) => values[i];
        public bool Using { get; private set; }
        public double Elapsed { get; private set; }
        public int EffectiveSpeed => Speed == 0 ? 0 :
            (Using && jobs[0] == HomeAction.Sleep ? 5 : Speed);
        public void SetSpeed(int speed)
        {
            if (speed == 0 || speed == 1 || speed == 2 || speed == 3 || speed == 5) Speed = speed;
        }
        public bool Add(HomeAction action)
        {
            if ((uint)action >= 6u || jobs.Count == Limit) return false;
            jobs.Add(action);
            return true;
        }
        public void Cancel(int index)
        {
            if (index < 0 || index >= Count) return;
            jobs.RemoveAt(index);
            if (index == 0) { Elapsed = 0; Using = false; }
        }
        public void Clear() { jobs.Clear(); Elapsed = 0; Using = false; }
        public void Arrive() { if (Count > 0) Using = true; }

        // Clock runs during travel. Only time spent at a fixture restores its need.
        public bool Advance(double realSeconds)
        {
            if (realSeconds <= 0 || double.IsNaN(realSeconds) || double.IsInfinity(realSeconds) || Speed == 0) return false;
            double delta = realSeconds * EffectiveSpeed;
            Minutes += delta;
            for (int i=0; i<6; i++)
                values[i] = Math.Max(0, values[i] - delta * LossPerHour[i] / 60d);
            if (!Using) return false;
            int k = (int)jobs[0];
            double worked = Math.Min(delta, Durations[k] - Elapsed);
            Elapsed += worked;
            values[k] = Math.Min(100, values[k] + Gain[k] * worked / Durations[k]);
            if (Elapsed < Durations[k]) return false;
            Cancel(0);
            return true;
        }

        public LifeSnapshot Snapshot(Vector2 position)
        {
            return new LifeSnapshot { schema=1, minutes=Minutes, needs=(double[])values.Clone(),
                x=position.x, z=position.y };
        }
        public static LifeSession Restore(LifeSnapshot data)
        {
            if (data == null || !data.Valid()) throw new ArgumentException("Invalid life snapshot");
            var result = new LifeSession { Minutes=data.minutes };
            Array.Copy(data.needs, result.values, 6);
            return result;
        }
    }

    [Serializable]
    public sealed class LifeSnapshot
    {
        public int schema;
        public double minutes;
        public double[] needs;
        public float x, z;
        public Vector2 Position => new Vector2(x,z);
        public bool Valid()
        {
            if (schema != 1 || !(minutes >= 0 && minutes < 1e9) || needs == null || needs.Length != 6 ||
                !(x >= -12f && x <= 12f && z >= -10f && z <= 10f)) return false;
            foreach (double n in needs) if (!(n >= 0 && n <= 100)) return false;
            return true;
        }
    }
}
