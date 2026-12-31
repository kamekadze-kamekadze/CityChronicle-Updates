#if EVERLIFE_INTERNAL_AUTOMATION && UNITY_ANDROID && !UNITY_EDITOR
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using UnityEngine;
using UnityEngine.UI;

namespace EverLife.Foundation
{
    // Compiled exclusively into the internal automation APK.
    public sealed partial class TechnicalLab
    {
        [Serializable]
        private sealed class SuiteReport
        {
            public string sessionId, sourceRevision, buildGuid, result;
            public List<string> runIds = new List<string>();
        }

        private static readonly string[] FullSuiteModes = { "A", "B", "B", "A", "A", "B", "A" };
        private static readonly string[] SmokeModes = { "A" };
        private string[] SuiteModes => residentialBenchmark ? SmokeModes : FullSuiteModes;
        private SuiteReport suite;
        private string suiteDirectory;
        private int suiteIndex;
        private float suiteNextStart;

        private void TryBeginAutomation()
        {
            try
            {
                string id;
                using (var player = new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
                using (var activity = player.GetStatic<AndroidJavaObject>("currentActivity"))
                using (var intent = activity.Call<AndroidJavaObject>("getIntent"))
                    id = intent.Call<string>("getStringExtra", "everlife_qualification");
                if (!Guid.TryParseExact(id, "N", out Guid parsed)) return;
                id = parsed.ToString("N");
                suiteDirectory = Path.Combine(Application.persistentDataPath, "foundation", "suites", id);
                if (Directory.Exists(suiteDirectory))
                    throw new IOException("Session directory already exists.");
                Directory.CreateDirectory(suiteDirectory);
                suite = new SuiteReport { sessionId = id, sourceRevision = revision,
                    buildGuid = Application.buildGUID, result = "running" };
                suiteIndex = 0;
                if (residentialBenchmark) ShowTools(true);
                ScheduleAutomation(25f);
                Debug.Log("EVERLIFE_SUITE_START " + id);
            }
            catch (Exception ex)
            {
                Debug.LogError("EVERLIFE_SUITE_ERROR " + ex);
                if (suite != null) EndAutomation("setup_error");
            }
        }

        private void ScheduleAutomation(float wait)
        {
            suiteNextStart = Time.realtimeSinceStartup + wait;
            foreach (Button b in lockedDuringRun) b.interactable = false;
            exportButton.interactable = false;
            SetStatus($"Автотест {suiteIndex + 1}/{SuiteModes.Length}: ожидание {wait:F0} с");
        }

        private void TickAutomation()
        {
            if (suite == null || capture.Running || Time.realtimeSinceStartup < suiteNextStart) return;
            extended = SuiteModes[suiteIndex] == "B";
            duration = !residentialBenchmark && suiteIndex == SuiteModes.Length - 1 ? 1800 : 90;
            modeLabel.text = extended ? "Диагностика: B" : "Диагностика: A";
            durationLabel.text = duration == 90 ? "90 секунд" : "30 минут";
            StartCapture();
        }

        private void FinishAutomationRun()
        {
            if (suite == null) return;
            // Export even interrupted captures; never drop failed evidence.
            if (!ExportReport()) { EndAutomation("export_failed"); return; }
            suite.runIds.Add(report.runId);
            Debug.Log($"EVERLIFE_SUITE_RUN {suite.sessionId} {suiteIndex + 1} {report.runId} {report.result}");
            if (report.result != "completed") { EndAutomation(report.result); return; }
            suiteIndex++;
            if (suiteIndex == SuiteModes.Length) EndAutomation("completed");
            else ScheduleAutomation(20f);
        }

        private void EndAutomation(string reason)
        {
            var finished = suite;
            suite = null;
            if (finished == null) return;
            finished.result = reason;
            foreach (Button b in lockedDuringRun) b.interactable = true;
            exportButton.interactable = report != null && report.summary != null && capture.Count > 0;
            try
            {
                string path = Path.Combine(suiteDirectory, "result.json");
                File.WriteAllText(path + ".tmp", JsonUtility.ToJson(finished, true), new UTF8Encoding(false));
                File.Move(path + ".tmp", path);
                Debug.Log($"EVERLIFE_SUITE_END {finished.sessionId} {reason}");
                if (residentialBenchmark) ShowTools(false);
                SetStatus("Автосерия: " + reason);
            }
            catch (Exception ex) { Debug.LogError("EVERLIFE_SUITE_ERROR " + ex); }
        }
    }
}
#endif
