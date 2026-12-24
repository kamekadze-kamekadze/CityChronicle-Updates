using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
namespace City050.Lab.Editor {
public static class LabBuild {
 [Serializable] class StageReceipt {public string schema,sourceCommit,traceSha256;public Dependency[] files;}
 [Serializable] class Receipt {public string schema,control,sourceCommit,rootId;public int sourceTriangleInstances;}
 [Serializable] class Review {public string[] unresolved;public string materials,water,lights,labels,lod,rigs,sky,colorManagement,projection,geometry;public Dependency exactLabels;}
 const string Inputs="Assets/LabInputs/",Out="Assets/LabGenerated";
 static string PathOf(string rel){string root=Path.GetFullPath(Inputs).TrimEnd(Path.DirectorySeparatorChar)+Path.DirectorySeparatorChar;
    string target=Path.GetFullPath(Path.Combine(root,rel));Contract.Require(target.StartsWith(root,StringComparison.Ordinal),"path escape");return Inputs+rel;}
 static T Load<T>(string rel) where T:UnityEngine.Object {var o=AssetDatabase.LoadAssetAtPath<T>(PathOf(rel));Contract.Require(o!=null,"missing import: "+rel);return o;}
 static string Hash(Stream s){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(s)).Replace("-","").ToLowerInvariant();}
 static string Digest(string path){using(var s=File.OpenRead(path))return Hash(s);}
 static void Verify(string p,string digest){Contract.Require(Digest(PathOf(p))==digest,"input hash mismatch "+p);}
 static StageReceipt VerifyStage(){
    var expected=Environment.GetEnvironmentVariable("CITY050_STAGE_SHA256");
    Contract.Require(!string.IsNullOrEmpty(expected)&&expected.Length==64,"run reviewed Python input gate; direct build blocked");
    Verify("stage-receipt.json",expected);
    var stage=JsonUtility.FromJson<StageReceipt>(Load<TextAsset>("stage-receipt.json").text);
    Contract.Require(stage.schema=="city050-reviewed-stage-v1"&&stage.sourceCommit==Contract.Control&&!string.IsNullOrEmpty(stage.traceSha256),"wrong reviewed stage identity");
    Contract.Require(stage.files!=null&&stage.files.Select(x=>x.path).Distinct().Count()==stage.files.Length,"invalid stage manifest");
    foreach(var f in stage.files)Verify(f.path,f.sha256);
    foreach(string required in new[]{"bindings.json","lab-frames.bytes","geometry-validation.json"})Contract.Require(stage.files.Any(f=>f.path==required),"unreviewed stage missing "+required);
    // Stage receipt must cover every exact-label artifact and the reviewed mapping which authorized it.
    var b=JsonUtility.FromJson<Bindings>(Load<TextAsset>("bindings.json").text);
    Contract.Require(b!=null&&stage.files.Any(x=>x.path==b.mappingReview&&x.sha256==b.mappingReviewSha256),"review is outside verified stage");
    Verify(b.mappingReview,b.mappingReviewSha256);
    var review=JsonUtility.FromJson<Review>(Load<TextAsset>(b.mappingReview).text);
    Contract.Require(review!=null,"review is absent");
    PlayerLabelBake.VerifyReviewed(review.exactLabels,b,stage.files,PathOf);
    return stage;
 }
 static void CheckVersion(){Contract.Require(Application.unityVersion=="6000.3.31f1","unexpected Unity version");
    var pkgs=UnityEditor.PackageManager.PackageInfo.GetAllRegisteredPackages();
    Contract.Require(pkgs.Any(p=>p.name=="com.unity.render-pipelines.universal" && p.version=="17.3.0") &&
      pkgs.Any(p=>p.name=="com.unity.cloud.gltfast" && p.version=="6.22.0"),"unexpected package versions");}
 public static void SelfTest(){
    CheckVersion();
    var a=Metrics.Of(new double[]{10,20,30,40,50,60,70,80,90,100});
    Contract.Require(a.n==10&&Math.Abs(a.fps-1000/55.0)<1e-8 && a.p95==100 && a.p99==100 && a.low1==10 && a.over50==5 && a.over100==0,"metric self-test failed");
    var v=Enumerable.Repeat(10d,99).Concat(new double[]{100,200});var b=Metrics.Of(v);Contract.Require(Math.Abs(b.low1-1000/150.0)<1e-8,"worst ceil(1%) failed");
 }
 public static void PrepareReviewedAndroid(){SelfTest();VerifyStage();AndroidSettings();AssetDatabase.SaveAssets();Debug.Log("Android settings prepared; restart editor for active Linear profile");}
 static void AndroidSettings(){
    PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Android,Contract.Package);
    PlayerSettings.companyName="CityChronicleLab";PlayerSettings.productName="CityChronicle 050 Unity Lab";PlayerSettings.bundleVersion="0.5.0-lab";
    PlayerSettings.Android.bundleVersionCode=1;PlayerSettings.Android.targetArchitectures=AndroidArchitecture.ARM64;
    PlayerSettings.Android.useCustomKeystore=false;
    PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android,ScriptingImplementation.IL2CPP);
    PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android,false);PlayerSettings.SetGraphicsAPIs(BuildTarget.Android,new[]{GraphicsDeviceType.Vulkan});
    PlayerSettings.colorSpace=ColorSpace.Linear;PlayerSettings.enableFrameTimingStats=true;
    PlayerSettings.defaultInterfaceOrientation=UIOrientation.LandscapeLeft;PlayerSettings.Android.renderOutsideSafeArea=true;
    EditorUserBuildSettings.buildAppBundle=false;EditorUserBuildSettings.exportAsGoogleAndroidProject=false;
 }
 static SerializedProperty Must(SerializedObject so,string name){var property=so.FindProperty(name);Contract.Require(property!=null,"URP property missing: "+name);return property;}
 internal static UniversalRenderPipelineAsset Pipeline(string output=Out,bool liveFilmic=false){
    var renderer=ScriptableObject.CreateInstance<UniversalRendererData>();renderer.renderingMode=RenderingMode.Forward;
    AssetDatabase.CreateAsset(renderer,output+"/Forward.asset");
    var probe=ScriptableObject.CreateInstance<TargetProbe>();probe.name="Pre-resolve target observer";AssetDatabase.AddObjectToAsset(probe,renderer);renderer.rendererFeatures.Add(probe);EditorUtility.SetDirty(renderer);
    if(liveFilmic){var sh=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/SourceFilmicRenderGraph.shader");Contract.Require(sh&&sh.isSupported,"live Filmic shader unavailable");var mat=new Material(sh){name="Source Filmic"};AssetDatabase.AddObjectToAsset(mat,renderer);var fx=ScriptableObject.CreateInstance<SourceFilmicFeature>();fx.name="Source Filmic after all geometry";fx.material=mat;AssetDatabase.AddObjectToAsset(fx,renderer);renderer.rendererFeatures.Add(fx);EditorUtility.SetDirty(renderer);}
    var p=UniversalRenderPipelineAsset.Create(renderer);p.renderScale=1f;p.msaaSampleCount=4;p.shadowDistance=100;p.shadowCascadeCount=4;p.mainLightShadowmapResolution=4096;
    p.cascade4Split=new Vector3(.1f,.2f,.5f);p.maxAdditionalLightsCount=8;p.useAdaptivePerformance=false;
    var so=new SerializedObject(p);Must(so,"m_MainLightShadowsSupported").boolValue=true;
    Must(so,"m_AdditionalLightsRenderingMode").intValue=(int)LightRenderingMode.PerPixel;
    Must(so,"m_SoftShadowsSupported").boolValue=true;so.ApplyModifiedPropertiesWithoutUndo();
    Contract.Require(p.supportsMainLightShadows&&p.supportsSoftShadows&&p.additionalLightsRenderingMode==LightRenderingMode.PerPixel&&p.maxAdditionalLightsCount==8&&p.cascade4Split==new Vector3(.1f,.2f,.5f)&&!p.useAdaptivePerformance&&p.shadowCascadeCount==4&&p.shadowDistance==100&&p.mainLightShadowmapResolution==4096&&p.renderScale==1&&p.msaaSampleCount==4,"URP serialized profile mismatch");
    AssetDatabase.CreateAsset(p,output+"/Extreme.asset");GraphicsSettings.defaultRenderPipeline=p;
    int old=QualitySettings.GetQualityLevel();for(int i=0;i<QualitySettings.names.Length;i++){QualitySettings.SetQualityLevel(i,false);QualitySettings.renderPipeline=p;QualitySettings.antiAliasing=4;}QualitySettings.SetQualityLevel(old,false);
    AssetDatabase.SaveAssets();return p;
 }
 [MenuItem("CityChronicle Lab/Build private Android replay")]
 public static void Build(){
    SelfTest();Contract.Require(EditorUserBuildSettings.activeBuildTarget==BuildTarget.Android,"launch with -buildTarget Android");
    string revision=Environment.GetEnvironmentVariable("CITY050_LAB_REVISION");
    Contract.Require(revision!=null && System.Text.RegularExpressions.Regex.IsMatch(revision,"^[0-9a-f]{40}$"),"missing exact checked-out revision");
    var stage=VerifyStage();Contract.Require(QualitySettings.activeColorSpace==ColorSpace.Linear,"restart Editor after PrepareReviewedAndroid");var bindings=Load<TextAsset>("bindings.json");var b=JsonUtility.FromJson<Bindings>(bindings.text);Contract.Require(stage.traceSha256==b.traceSha256,"stage/trace identity differs");
    Contract.Require(b.schema=="city050-unity-bindings-v1"&&b.sourceCommit==Contract.Control && b.scope=="render-only"&&b.handedness=="mirrorX","unreviewed bindings");
    Verify(b.headerPath,b.headerSha256);Verify(b.rigsPath,b.rigsSha256);Verify(b.mappingReview,b.mappingReviewSha256);
    var review=JsonUtility.FromJson<Review>(Load<TextAsset>(b.mappingReview).text);
    Contract.Require(review!=null && review.unresolved!=null && review.unresolved.Length==0 &&
      new[]{review.materials,review.water,review.lights,review.labels,review.lod,review.rigs,review.sky,review.colorManagement,review.projection,review.geometry}.All(v=>!string.IsNullOrWhiteSpace(v)), "missing complete reviewed parity mappings");
    foreach(var dep in b.dependencies)Verify(dep.path,dep.sha256);
    Contract.Require(b.dependencies.Any(d=>d.path==b.skyPath) && b.dependencies.Any(d=>d.path==b.volumePath),"unhashed sky/filmic mapping");
    using(var raw=File.OpenRead(PathOf("lab-frames.bytes")))using(var gz=new GZipStream(raw,CompressionMode.Decompress))
        Contract.Require(Hash(gz)==b.traceSha256,"packed trace mismatch");
    Contract.Require(!AssetDatabase.IsValidFolder(Out),"use a clean private working copy (generated assets already exist)");
    AssetDatabase.CreateFolder("Assets","LabGenerated");AndroidSettings();Pipeline(Out,true);
    var labelBaker=new PlayerLabelBake(Out,PathOf(review.exactLabels.path));
    var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
    var host=new GameObject("Private render-only replay");var w=host.AddComponent<ReplayWorld>();
    w.bindingsJson=bindings;w.bindingsSha=Digest(PathOf("bindings.json"));w.labRevision=revision;w.compressedFrames=Load<TextAsset>("lab-frames.bytes");
    w.rigJson=Load<TextAsset>(b.rigsPath);w.headerJson=Load<TextAsset>(b.headerPath);
    w.sky=Load<Material>(b.skyPath);foreach(var prop in new[]{"_SkyTop","_SkyHorizon","_GroundBottom","_GroundHorizon"})Contract.Require(w.sky.HasProperty(prop),"unmapped sky field: "+prop);
    // Keep the prior hashed dependency gate; its VolumeProfile is deliberately not attached.
    Contract.Require(Load<VolumeProfile>(b.volumePath).components.Count>0,"missing legacy tone/color mapping evidence");
    w.eye=new GameObject("Replay camera").AddComponent<Camera>();w.eye.tag="MainCamera";w.eye.allowDynamicResolution=false;w.eye.allowMSAA=true;w.eye.allowHDR=true;w.eye.aspect=2712f/1220f;
    w.eye.GetUniversalAdditionalCameraData().renderPostProcessing=false;w.eye.clearFlags=CameraClearFlags.Skybox;
    w.sun=new GameObject("Directional sun").AddComponent<Light>();w.sun.type=LightType.Directional;w.sun.shadows=LightShadows.Soft;
    w.instances=new GameObject[b.objects.Length];
    for(int i=0;i<b.objects.Length;i++){var obj=b.objects[i];Verify(obj.path,obj.sha256);Verify(obj.sidecar,obj.sidecarSha256);
        if(obj.path.EndsWith(".glb",StringComparison.OrdinalIgnoreCase))AssetDatabase.ImportAsset(PathOf(obj.path),ImportAssetOptions.ForceSynchronousImport|ImportAssetOptions.ForceUpdate); var go=(GameObject)PrefabUtility.InstantiatePrefab(Load<GameObject>(obj.path));Contract.Require(go!=null,"GLB/prefab import failed "+obj.id);
        w.instances[i]=go;go.name=obj.id; foreach(var a in go.GetComponentsInChildren<Animator>(true))a.enabled=false;
        var rec=JsonUtility.FromJson<Receipt>(Load<TextAsset>(obj.sidecar).text);
        Contract.Require(rec.schema=="citychronicle.geometry/1" && rec.sourceCommit==Contract.Control && rec.control=="stream" && rec.rootId==obj.id,"wrong source geometry receipt");
        long tris=0;foreach(var rend in go.GetComponentsInChildren<Renderer>(true)){Mesh m=null;
            if(rend is SkinnedMeshRenderer sk)m=sk.sharedMesh;else if(rend.TryGetComponent<MeshFilter>(out var mf))m=mf.sharedMesh;
            if(m!=null)for(int j=0;j<m.subMeshCount;j++)if(m.GetTopology(j)==MeshTopology.Triangles)tris+=m.GetIndexCount(j)/3;
        }
        Contract.Require(tris>=rec.sourceTriangleInstances,"source triangles missing on "+obj.id);
        foreach(var r in go.GetComponentsInChildren<Renderer>(true))
            Contract.Require(r.sharedMaterials.All(m=>m!=null && m.shader!=null && m.shader.name!="Hidden/InternalErrorShader"),"unmapped shader on "+obj.id);
        labelBaker.Attach(go,obj.id,PathOf(obj.sidecar));
    }
    var runner=host.AddComponent<LabRunner>();runner.world=w;
    string duration=Environment.GetEnvironmentVariable("CITY050_LAB_MIN_SECONDS");
    if(!string.IsNullOrEmpty(duration)){Contract.Require(int.TryParse(duration,out int seconds) && seconds>=0 && seconds<=3600,"invalid minimum seconds");runner.minimumSeconds=seconds;}
    labelBaker.RequireTotals(17,33);
    PlayerLabelBake.CheckTone(scene,w.eye,Out+"/Forward.asset");
    var scenePath=Out+"/Replay.unity";Contract.Require(EditorSceneManager.SaveScene(scene,scenePath),"scene save failed");AssetDatabase.SaveAssets();
    var reopened=EditorSceneManager.OpenScene(scenePath,OpenSceneMode.Single);
    var replayRoots=reopened.GetRootGameObjects();
    var replay=replayRoots.SelectMany(x=>x.GetComponentsInChildren<ReplayWorld>(true)).Single();
    labelBaker.VerifyReopened(reopened);
    PlayerLabelBake.CheckTone(reopened,replay.eye,Out+"/Forward.asset");
    Directory.CreateDirectory("Builds");var result=BuildPipeline.BuildPlayer(new BuildPlayerOptions{scenes=new[]{scenePath},locationPathName="Builds/CityChronicle-050-UnityLab.apk",
      target=BuildTarget.Android,options=BuildOptions.StrictMode});
    Contract.Require(result.summary.result==BuildResult.Succeeded,"Android build failed "+result.summary.result);
 }
}
}
