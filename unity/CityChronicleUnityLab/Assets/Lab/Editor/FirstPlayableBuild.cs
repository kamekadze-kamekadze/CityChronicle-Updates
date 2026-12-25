using System;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.SceneManagement;
namespace City050.Lab.Editor {
public static class FirstPlayableBuild {
 const string Input="Assets/LabImportProbe/FirstPlayableInputs";
 const string Import="Assets/LabImportProbe";
 public const string ScenePath="Assets/LabImportProbe/Playable/FirstDistrict.unity";
 const string Generated="Assets/LabImportProbe/Playable";
 static T Read<T>(string p) where T:UnityEngine.Object {var x=AssetDatabase.LoadAssetAtPath<T>(p);if(!x)throw new InvalidDataException("Missing imported "+p);return x;}
 static string SHA(string p){using(var f=File.OpenRead(p))using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(f)).Replace("-","").ToLowerInvariant();}
 [Serializable] sealed class Origin {public long sourceTriangleInstances;public string rootId,control;}
 static void Require(bool ok,string msg){if(!ok)throw new InvalidDataException(msg);}
 public static void Settings(){
  LabBuild.SelfTest(); PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Android,Contract.Package);
  PlayerSettings.productName="CityChronicle Unity · Первый район";PlayerSettings.companyName="CityChronicleLab";PlayerSettings.bundleVersion="0.5.0.2";
  PlayerSettings.Android.bundleVersionCode=3;PlayerSettings.Android.targetArchitectures=AndroidArchitecture.ARM64;PlayerSettings.Android.useCustomKeystore=false;
  PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android,ScriptingImplementation.IL2CPP);
  PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android,false);PlayerSettings.SetGraphicsAPIs(BuildTarget.Android,new[]{GraphicsDeviceType.Vulkan});
  PlayerSettings.colorSpace=ColorSpace.Linear;PlayerSettings.enableFrameTimingStats=true;PlayerSettings.defaultInterfaceOrientation=UIOrientation.LandscapeLeft;PlayerSettings.Android.renderOutsideSafeArea=true;
  EditorUserBuildSettings.buildAppBundle=false;EditorUserBuildSettings.exportAsGoogleAndroidProject=false;EditorUserBuildSettings.development=false;
  var gm=AssetDatabase.LoadAllAssetsAtPath("ProjectSettings/GraphicsSettings.asset");if(gm.Length>0){var so=new SerializedObject(gm[0]);var strip=so.FindProperty("m_InstancingStripping");if(strip!=null){strip.intValue=2;so.ApplyModifiedPropertiesWithoutUndo();}} // Always retain runtime-instanced variants.
  AssetDatabase.SaveAssets();
 }
 public static void Prepare(){
  Settings(); if(File.Exists(ScenePath)){Validate();return;}
  var capture=Path.GetFullPath("../../../capture/District050-RenderReplay");var labels=Path.GetFullPath("../../../capture/exact-labels-472/labels.json");
  var binding=Read<TextAsset>(Input+"/bindings.json");var b=JsonUtility.FromJson<Bindings>(binding.text);
  Require(b.sourceCommit==Contract.Control&&b.handedness=="mirrorX"&&b.objects.Length==158,"Unrecognized source fixture");
  Require(SHA(Input+"/bindings.json")==SHA(Path.Combine(capture,"bindings.candidate.json"))&&SHA(Input+"/header.json")==b.headerSha256&&SHA(Input+"/rigs.json")==b.rigsSha256,"Mismatched source inputs");
  if(!AssetDatabase.IsValidFolder(Generated))AssetDatabase.CreateFolder(Import,"Playable");
  var pipe=LabBuild.Pipeline(Generated,false);
  var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
  var host=new GameObject("CityChronicle / District 050");var w=host.AddComponent<ReplayWorld>();
  w.labRevision="c231ca710ce7192a007e0763520ad4916683e1b6 + first-playable";w.bindingsJson=binding;w.bindingsSha=SHA(Input+"/bindings.json");w.compressedFrames=Read<TextAsset>(Input+"/frames.bytes");w.rigJson=Read<TextAsset>(Input+"/rigs.json");w.headerJson=Read<TextAsset>(Input+"/header.json");
  w.eye=new GameObject("Player camera").AddComponent<Camera>();w.eye.tag="MainCamera";w.eye.allowDynamicResolution=false;w.eye.allowMSAA=true;w.eye.allowHDR=true;w.eye.aspect=2712f/1220f;w.eye.GetUniversalAdditionalCameraData().renderPostProcessing=true;w.eye.clearFlags=CameraClearFlags.Skybox;
  w.sun=new GameObject("District sun").AddComponent<Light>();w.sun.type=LightType.Directional;w.sun.shadows=LightShadows.Soft;
  w.sky=new Material(Read<Shader>("Assets/Lab/Shaders/ReplaySky.shader"));AssetDatabase.CreateAsset(w.sky,Generated+"/DistrictSky.mat");
  var wm=new Material(Read<Shader>("Assets/Lab/Shaders/ReplayWater.shader"));AssetDatabase.CreateAsset(wm,Generated+"/River.mat");
  var vp=ScriptableObject.CreateInstance<VolumeProfile>();AssetDatabase.CreateAsset(vp,Generated+"/DistrictLook.asset");var tm=vp.Add<Tonemapping>(true);tm.mode.Override(TonemappingMode.ACES);AssetDatabase.AddObjectToAsset(tm,vp);EditorUtility.SetDirty(vp);
  var volume=new GameObject("District native URP ACES").AddComponent<Volume>();volume.isGlobal=true;volume.sharedProfile=vp;
  var lb=new PlayerLabelBake(Generated,labels);w.instances=new GameObject[b.objects.Length];int rigs=0,renderers=0;
  for(int i=0;i<b.objects.Length;i++){var spec=b.objects[i];var file=Import+"/"+Path.GetFileName(spec.path);Require(SHA(file)==spec.sha256,"Source model identity changed: "+file);
   var side=Path.Combine(capture,spec.sidecar);Require(SHA(side)==spec.sidecarSha256,"Source sidecar changed: "+spec.id);
   var obj=(GameObject)PrefabUtility.InstantiatePrefab(Read<GameObject>(file));Require(obj,"Failed instance "+spec.id);obj.name=spec.id;w.instances[i]=obj;
   foreach(var a in obj.GetComponentsInChildren<Animator>(true))a.enabled=false;
   var rs=obj.GetComponentsInChildren<Renderer>(true);var receipt=JsonUtility.FromJson<Origin>(File.ReadAllText(side));long importedTris=0;foreach(var rr in rs){var mesh=rr is SkinnedMeshRenderer sk?sk.sharedMesh:rr.GetComponent<MeshFilter>()?.sharedMesh;if(mesh!=null)for(int k=0;k<mesh.subMeshCount;k++)if(mesh.GetTopology(k)==MeshTopology.Triangles)importedTris+=mesh.GetIndexCount(k)/3;}Require(receipt.rootId==spec.id&&receipt.control=="stream"&&importedTris>=receipt.sourceTriangleInstances,"Original triangles missing: "+spec.id);Require(rs.All(r=>r.sharedMaterials.All(m=>m&&m.shader&&m.shader.name!="Hidden/InternalErrorShader")),"Missing material or geometry: "+spec.id);renderers+=rs.Length;
   if(spec.role=="actor"){Require(obj.GetComponentsInChildren<SkinnedMeshRenderer>(true).Length>0,"Missing resident skin: "+spec.id);rigs++;}
   if(spec.id=="horizon")obj.GetComponentsInChildren<Transform>(true).Single(x=>x.name=="CCN00009").GetComponent<Renderer>().sharedMaterial=wm;
   lb.Attach(obj,spec.id,side);
  }
  var rt=typeof(ReplayWorld).Assembly;var player=rt.GetType("City050.Lab.InteractiveDistrict",true);var monitor=rt.GetType("City050.Lab.PlayableDiagnostics",true);
  host.AddComponent(monitor);host.AddComponent(player);
  lb.RequireTotals(17,33);Require(rigs==111,"source rig count mismatch");EditorSceneManager.MarkSceneDirty(scene);Require(EditorSceneManager.SaveScene(scene,ScenePath),"Cannot save playable scene");AssetDatabase.SaveAssets();
  var reopened=EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);lb.VerifyReopened(reopened);Debug.Log("FIRST_PLAYABLE_IMPORT_OK prefabs=158 actorRigVariants="+rigs+" renderers="+renderers+" sourceLabels=17 sourceLayers=33");
  Validate();
 }
 static void Validate(){var scene=EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);var w=scene.GetRootGameObjects().SelectMany(g=>g.GetComponentsInChildren<ReplayWorld>(true)).Single();
  Require(w&&w.eye&&w.sun&&w.sky&&w.rigJson&&w.compressedFrames&&w.instances.Length==158&&w.instances.All(o=>o),"serialized instance coverage failed");
  Require(w.GetComponent("InteractiveDistrict")&&w.GetComponent("PlayableDiagnostics")&&!w.GetComponent<LabRunner>(),"prototype controls/diagnostics missing or competing replay active");
  foreach(string id in new[]{"bus","cafe","horizon"})Require(w.instances.Any(o=>o.name==id),"missing "+id);
 }
 public static void Build(){Prepare();Pack();}
 // For memory-constrained build workstations: package a scene whose serialized object/rig
 // verification completed in an earlier graphical Editor invocation. Do not load it twice.
 public static void BuildPrepared(){Settings();string verified=Environment.GetEnvironmentVariable("CITY050_VERIFIED_SCENE_SHA");Require(verified!=null&&verified.Length==64&&SHA(ScenePath)==verified,"Serialized verified scene changed");
   EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);EditorUtility.UnloadUnusedAssetsImmediate();Pack();}
 static void Pack(){Require(EditorUserBuildSettings.activeBuildTarget==BuildTarget.Android,"Not Android");
  EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene(ScenePath,true)};Directory.CreateDirectory("Builds");
  var result=BuildPipeline.BuildPlayer(new BuildPlayerOptions{scenes=new[]{ScenePath},locationPathName="Builds/CityChronicle-Unity-FirstDistrict.apk",target=BuildTarget.Android,options=BuildOptions.StrictMode});
  Debug.Log("FIRST_PLAYABLE_BUILD "+result.summary.result+" errors="+result.summary.totalErrors+" bytes="+result.summary.totalSize);Require(result.summary.result==BuildResult.Succeeded,"Android build failed: "+result.summary.result);
 }
}}

