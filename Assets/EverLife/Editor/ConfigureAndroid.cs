// EverLife 0.0.1: apply the initial Android Player Settings.
// Intended for the clean Universal 3D project, Unity 6000.3.31f1.
// No build, signing, scene changes, or legacy CityChronicle code.
using System;
using UnityEditor;
using UnityEditor.Build;
using UnityEngine;
using UnityEngine.Rendering;

namespace EverLife.EditorTools
{
    public static class AndroidFoundationSetup
    {
        private const string EditorVersion = "6000.3.31f1";
        private const string TestPackageId = "org.everlife.game";

        [MenuItem("EverLife/Technical Foundation/Configure Android")]
        public static void Apply()
        {
            if (Application.unityVersion != EditorVersion)
                throw new InvalidOperationException("Expected Unity " + EditorVersion);
            if (EditorUserBuildSettings.activeBuildTarget != BuildTarget.Android)
                throw new InvalidOperationException("Select Android as the active build target first.");
            if (!BuildPipeline.IsBuildTargetSupported(BuildTargetGroup.Android, BuildTarget.Android))
                throw new InvalidOperationException("Android Build Support is not available.");

            var target = NamedBuildTarget.Android;

            PlayerSettings.productName = "EverLife";
            PlayerSettings.bundleVersion = "0.0.1";
            PlayerSettings.Android.bundleVersionCode = 1;
            PlayerSettings.SetApplicationIdentifier(target, TestPackageId);
            PlayerSettings.SetScriptingBackend(target, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android, false);
            PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new[] { GraphicsDeviceType.Vulkan });
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
            PlayerSettings.colorSpace = ColorSpace.Linear;
            EditorUserBuildSettings.buildAppBundle = false;

            AssetDatabase.SaveAssets();

            var apis = PlayerSettings.GetGraphicsAPIs(BuildTarget.Android);
            if (PlayerSettings.productName != "EverLife" ||
                PlayerSettings.bundleVersion != "0.0.1" ||
                PlayerSettings.Android.bundleVersionCode != 1 ||
                PlayerSettings.GetApplicationIdentifier(target) != TestPackageId ||
                PlayerSettings.GetScriptingBackend(target) != ScriptingImplementation.IL2CPP ||
                PlayerSettings.Android.targetArchitectures != AndroidArchitecture.ARM64 ||
                PlayerSettings.GetUseDefaultGraphicsAPIs(BuildTarget.Android) ||
                apis.Length != 1 || apis[0] != GraphicsDeviceType.Vulkan ||
                PlayerSettings.defaultInterfaceOrientation != UIOrientation.LandscapeLeft ||
                PlayerSettings.colorSpace != ColorSpace.Linear ||
                EditorUserBuildSettings.buildAppBundle)
            {
                throw new InvalidOperationException("Android settings verification failed.");
            }

            Debug.Log("EVERLIFE_ANDROID_CONFIG_OK");
        }
    }
}
