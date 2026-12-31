using System;
using System.Collections.Generic;
using UnityEngine;

namespace EverLife.Foundation
{
    // Stable ordering for the six needs across both save schemas. One action per need.
    public enum HomeAction { Eat, Sleep, Shower, Toilet, Relax, Call }

    public enum AutonomyLevel { Off, Minimal, Medium, Full }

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
        public AutonomyLevel Autonomy { get; private set; } = AutonomyLevel.Medium;
        public bool IsAutomatic { get; private set; }
        private double nextDecision, manualUntil;
        public int MinutesOnHold => Autonomy==AutonomyLevel.Off ? 0 :
            (int)Math.Ceiling(Math.Max(0,manualUntil-Minutes));
        private readonly double[] blockedUntil = new double[6];

        public void SetAutonomy(AutonomyLevel level)
        {
            if ((uint)level > 3u || Autonomy == level) return;
            if (IsAutomatic) DropHead();
            Autonomy = level;
            manualUntil = nextDecision = Minutes;
        }

        // At most one autonomous job. A manual queue always owns the resident.
        public bool TryPlan()
        {
            if (Count != 0 || Speed == 0 || Autonomy == AutonomyLevel.Off ||
                Minutes < manualUntil || Minutes < nextDecision) return false;
            nextDecision = Minutes + 1;
            double threshold = Autonomy == AutonomyLevel.Minimal ? 15 :
                Autonomy == AutonomyLevel.Medium ? 35 : 55;
            int best = -1;
            for (int i = 0; i < values.Length; i++)
            {
                if (values[i] > threshold || Minutes < blockedUntil[i]) continue;
                if (best < 0 || values[i] < values[best] ||
                    (values[i] == values[best] && LossPerHour[i] > LossPerHour[best])) best = i;
            }
            if (best < 0) return false;
            jobs.Add((HomeAction)best);
            IsAutomatic = true;
            return true;
        }

        public void ManualWalk()
        {
            if (IsAutomatic) DropHead();
            manualUntil = Minutes + 30;
        }

        public void RouteFailed()
        {
            if (Count == 0) return;
            int index = (int)jobs[0];
            blockedUntil[index] = Minutes + 30;
            // Both sofa activities share a single approach.
            if (index >= 4) blockedUntil[4] = blockedUntil[5] = Minutes + 30;
            DropHead();
        }

        private void DropHead()
        {
            jobs.RemoveAt(0);
            IsAutomatic = Using = false;
            Elapsed = 0;
        }

        public bool Add(HomeAction action)
        {
            if ((uint)action >= 6u || jobs.Count == Limit) return false;
            if (IsAutomatic) DropHead();
            jobs.Add(action);
            return true;
        }
        public void Cancel(int index)
        {
            if (index < 0 || index >= Count) return;
            if (index != 0) { jobs.RemoveAt(index); return; }
            DropHead();
            manualUntil = Minutes + 30;
        }
        public void Clear() { jobs.Clear(); Elapsed = 0; IsAutomatic = Using = false; }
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
            DropHead();
            return true;
        }

        public LifeSnapshot Snapshot(Vector2 position)
        {
            return new LifeSnapshot { schema=2, autonomy=(int)Autonomy, manualUntil=this.manualUntil, minutes=Minutes, needs=(double[])values.Clone(),
                x=position.x, z=position.y };
        }
        public static LifeSession Restore(LifeSnapshot data)
        {
            if (data == null || !data.Valid()) throw new ArgumentException("Invalid life snapshot");
            var result = new LifeSession { Minutes=data.minutes };
            if (data.schema == 2)
            {
                result.Autonomy = (AutonomyLevel)data.autonomy;
                result.manualUntil = data.manualUntil;
            }
            Array.Copy(data.needs, result.values, 6);
            return result;
        }
    }

    [Serializable]
    public sealed class LifeSnapshot
    {
        public int schema, autonomy;
        public double manualUntil;
        public double minutes;
        public double[] needs;
        public float x, z;
        public Vector2 Position => new Vector2(x,z);
        public bool Valid()
        {
            if (schema != 1 && schema != 2) return false;
            if (schema == 2 && ((uint)autonomy > 3u || !(manualUntil >= 0 && manualUntil <= minutes + 30.001))) return false;
            if (!(minutes >= 0 && minutes < 1e9) || needs == null || needs.Length != 6 ||
                !(x >= -12f && x <= 12f && z >= -10f && z <= 10f)) return false;
            foreach (double n in needs) if (!(n >= 0 && n <= 100)) return false;
            return true;
        }
    }
}
