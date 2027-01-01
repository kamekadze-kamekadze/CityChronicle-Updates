using System;
using System.IO;
using System.Security.Cryptography;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace EverLife.EditorTools
{
    public static class BuildFoundation
    {
        private const string ScenePath = "Assets/EverLife/Scenes/TechnicalLab.unity";
        private const string Output = "Builds/EverLife-0.0.1-Technical.apk";
        private const string Generated = "Assets/EverLife/GeneratedBuildInfo";
        private const string Stamp = Generated + "/Resources/EverLifeBuildId.txt";

        [MenuItem("EverLife/Technical Foundation/Build Test APK")]
        public static void Build()
        {
            AndroidFoundationSetup.Apply();
            bool automation = Environment.GetEnvironmentVariable("EVERLIFE_AUTOMATION_BUILD") == "1";
            bool residential = Environment.GetEnvironmentVariable("EVERLIFE_RESIDENTIAL_BUILD") == "1";
            const string residentialScene = "Assets/EverLife/Scenes/ResidentialLot.unity";
            string output = residential ? "Builds/EverLife-0.0.10-Relationships.apk" :
                automation ? "Builds/EverLife-0.0.2-Automation.apk" : Output;
            if (residential)
            {
                PlayerSettings.bundleVersion = "0.0.10";
                PlayerSettings.Android.bundleVersionCode = 10;
            }
            else if (automation)
            {
                PlayerSettings.bundleVersion = "0.0.2";
                PlayerSettings.Android.bundleVersionCode = 2;
            }
            if (PlayerSettings.Android.useCustomKeystore)
                throw new InvalidOperationException("Technical build must use the local debug key, not a custom key.");
            if (AssetDatabase.LoadAssetAtPath<SceneAsset>(ScenePath) == null)
                throw new InvalidOperationException("TechnicalLab scene not found.");
            if (residential && AssetDatabase.LoadAssetAtPath<SceneAsset>(residentialScene) == null)
                throw new InvalidOperationException("Residential scene not found.");
            if (Directory.Exists(Generated))
                throw new InvalidOperationException("Unexpected build-info directory; inspect it before retrying.");

            string revision = Environment.GetEnvironmentVariable("EVERLIFE_BUILD_REVISION");
            if (string.IsNullOrWhiteSpace(revision)) revision = "unverified-local";
            if (revision.Length > 128) throw new ArgumentException("Invalid build revision.");
            Directory.CreateDirectory(Path.GetDirectoryName(output));
            // Remove only our generated stamp, not user assets.
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(Stamp));
                File.WriteAllText(Stamp, revision);
                AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
                var options = new BuildPlayerOptions
                {
                    scenes = residential ? new[] { residentialScene, ScenePath } : new[] { ScenePath },
                    locationPathName = output,
                    target = BuildTarget.Android,
                    options = BuildOptions.None,
                    extraScriptingDefines = automation ? new[] { "EVERLIFE_INTERNAL_AUTOMATION" } : Array.Empty<string>()
                };
                BuildReport result = BuildPipeline.BuildPlayer(options);
                if (result.summary.result != BuildResult.Succeeded || !File.Exists(output))
                    throw new InvalidOperationException("Android build result: " + result.summary.result);
                string hash;
                using (var sha = SHA256.Create())
                using (var stream = File.OpenRead(output))
                    hash = BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
                Debug.Log($"EVERLIFE_BUILD_OK path={output} sha256={hash} bytes={result.summary.totalSize}");
            }
            finally
            {
                AssetDatabase.DeleteAsset(Generated);
                AssetDatabase.Refresh();
            }
        }
    }
}
