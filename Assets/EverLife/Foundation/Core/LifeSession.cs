using System;
using System.Collections.Generic;
using UnityEngine;

namespace EverLife.Foundation
{
    // The first six action indices are also the save indices for the needs.
    public enum HomeAction { Eat, Sleep, Shower, Toilet, Relax, Call, Flirt }

    public enum AutonomyLevel { Off, Minimal, Medium, Full }

    public sealed partial class LifeSession
    {
        public const int Limit = 6;
        public static readonly int[] Durations = { 15, 180, 12, 5, 25, 15, 15 };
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
            if (Count != 0 || Napping || Speed == 0 || Autonomy == AutonomyLevel.Off ||
                Minutes < manualUntil || Minutes < nextDecision) return false;
            nextDecision = Minutes + 1;
            double threshold = Autonomy == AutonomyLevel.Minimal ? 15 :
                Autonomy == AutonomyLevel.Medium ? 35 : 55;
            int best = -1;
            double bestScore = double.MaxValue;
            for (int i = 0; i < values.Length; i++)
            {
                if (values[i] > threshold || Minutes < blockedUntil[i]) continue;
                // Only break close calls. A mood cannot bypass the autonomy threshold.
                double score = values[i] - (i == FocusNeed ? 2d : 0d);
                if (best < 0 || score < bestScore ||
                    (score == bestScore && LossPerHour[i] > LossPerHour[best]))
                {
                    best=i;
                    bestScore=score;
                }
            }
            if (best < 0) return false;
            jobs.Add((HomeAction)best);
            IsAutomatic = true;
            return true;
        }

        public void ManualWalk()
        {
            napUntil=0;
            if (IsAutomatic) DropHead();
            manualUntil = Minutes + 30;
        }

        public void RouteFailed()
        {
            if (Count == 0) return;
            int index = NeedFor(jobs[0]);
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
            if ((uint)action >= (uint)Durations.Length || jobs.Count == Limit) return false;
            napUntil=0;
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

        internal void PrepareConversation()
        {
            if (IsAutomatic) DropHead();
            napUntil=0;
        }
        internal void ReceiveConversation(bool encouraged)
        {
            values[5]=Math.Min(100,values[5]+12*SocialFactor);
            if (encouraged)
            {
                values[4]=Math.Min(100,values[4]+10);
                joyUntil=Minutes+45;
            }
            UpdateMood();
        }

        // Clock runs during travel. Only time spent at a fixture restores its need.
        public bool Advance(double realSeconds, bool walking=false,int? sharedRate=null,bool expecting=false)
        {
            if (realSeconds <= 0 || double.IsNaN(realSeconds) || double.IsInfinity(realSeconds) || Speed == 0) return false;
            double delta = realSeconds * (sharedRate ?? EffectiveSpeed);
            Minutes += delta;
            for (int i=0; i<6; i++)
                values[i] = Math.Max(0, values[i] - delta * LossPerHour[i] / 60d);
            if (expecting)
            {
                values[0]=Math.Max(0,values[0]-delta*1.5/60);
                values[1]=Math.Max(0,values[1]-delta/60);
            }
            if (!Using)
            {
                UpdateWellbeing(delta,-1,0,walking);
                return false;
            }
            HomeAction action=jobs[0];
            int k=NeedFor(action);
            int duration=Durations[(int)action];
            double worked=Math.Min(delta,duration-Elapsed);
            Elapsed+=worked;
            double gain=Gain[k]*(k==5 ? SocialFactor : 1d);
            values[k]=Math.Min(100,values[k]+gain*worked/duration);
            if(k==4) values[1]=Math.Min(100,values[1]+worked*.4);
            bool finished=Elapsed>=duration;
            if(finished && action==HomeAction.Flirt) crushUntil=Minutes+120;
            if(finished && (k==4 || action==HomeAction.Call)) joyUntil=Minutes+45;
            UpdateWellbeing(delta,k,worked,walking);
            if(!finished) return false;
            DropHead();
            return true;
        }

        public LifeSnapshot Snapshot(Vector2 position)
        {
            return new LifeSnapshot { schema=3, health=Health, focusNeed=FocusNeed, odor=Odor,
                socialMood=(int)this.socialMood, socialUntil=this.socialUntil,
                napUntil=this.napUntil, accidentUntil=this.accidentUntil, crushUntil=this.crushUntil,
                joyUntil=this.joyUntil, autonomy=(int)Autonomy, manualUntil=this.manualUntil, minutes=Minutes, needs=(double[])values.Clone(),
                x=position.x, z=position.y };
        }
        public static LifeSession Restore(LifeSnapshot data)
        {
            if (data == null || !data.Valid()) throw new ArgumentException("Invalid life snapshot");
            var result = new LifeSession { Minutes=data.minutes };
            if (data.schema >= 2)
            {
                result.Autonomy = (AutonomyLevel)data.autonomy;
                result.manualUntil = data.manualUntil;
            }
            Array.Copy(data.needs, result.values, 6);
            result.RestoreWellbeing(data);
            return result;
        }
    }

    [Serializable]
    public sealed class LifeSnapshot
    {
        public int schema, autonomy, focusNeed, socialMood;
        public double socialUntil;
        public double health, napUntil, accidentUntil, crushUntil, joyUntil;
        public bool odor;
        public double manualUntil;
        public double minutes;
        public double[] needs;
        public float x, z;
        public Vector2 Position => new Vector2(x,z);
        public bool Valid()
        {
            if (schema<1 || schema>3) return false;
            if (schema==3 && (!(socialUntil>=0 && socialUntil<=minutes+120.001) ||
                (socialUntil>0 && socialMood!=1 && socialMood!=2 && socialMood!=3 && socialMood!=6))) return false;
            if (schema==3 && (!(health>=1 && health<=100) || focusNeed < -1 || focusNeed>5 ||
                !(napUntil>=0 && napUntil<=minutes+20.001 && accidentUntil>=0 && accidentUntil<=minutes+60.001 &&
                crushUntil>=0 && crushUntil<=minutes+120.001 && joyUntil>=0 && joyUntil<=minutes+45.001))) return false;
            if (schema >= 2 && ((uint)autonomy > 3u || !(manualUntil >= 0 && manualUntil <= minutes + 30.001))) return false;
            if (!(minutes >= 0 && minutes < 1e9) || needs == null || needs.Length != 6 ||
                !(x >= -12f && x <= 12f && z >= -10f && z <= 10f)) return false;
            foreach (double n in needs) if (!(n >= 0 && n <= 100)) return false;
            return true;
        }
    }
}
