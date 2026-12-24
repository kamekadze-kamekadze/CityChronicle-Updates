// Isolated editor-only PlayMode A/B/A, not an Android acceptance or benchmark.
using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Security.Cryptography;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace City050.Lab.Editor {
[InitializeOnLoad] public static class PlayLoopCandidate {
 const string RunKey="City050.PlayLoopCandidate.running",ExitKey="City050.PlayLoopCandidate.exit";
 const string TraceSha="8829dd4f1613a2c495557cdf8ba7fb571db0d4d5e3c86167cc01d90dcfd0cc26";
 [Serializable] class RigArray{public Rig[] rigs;}
 [Serializable] class Snap{
   public string arm,png,sha256,geometrySha,sourceHDRFormat,geometryHDRFormat;public int frame,physicalW,physicalH,physicalSamples,groups,matrices,lateUpdateDraws;
   public float[] view,projection,world;public string submission="normal PlayMode LateUpdate / RenderPipelineManager.endCameraRendering";
 }
 [Serializable] class Report{public string traceSha256=TraceSha;public int tick;public string segment,api,device,scope="Nonqualifying desktop normal-loop A/B/A; not performance or Android validation";
 public bool completed,expandedRestorationExact,allArmsStable,cameraVerified,geometryVerified;public Snap[] captures;public string error;}
 static string dir;static string selection;static Camera eye;static ReplayWorld world;static RenderTexture rt;
 static SourceInstanceGroup[] groups;static Frame f;
 static string geometry;static int arm,settled,lastFrame=-1,endFrame=-1,endDraws;static long endSerial=-1,beginSerial,beginTone;
 static bool running,failed;static double deadline;static List<Snap> captures=new List<Snap>();
 static RenderPipelineAsset oldDefault,oldQuality;static bool oldRun;static int oldVsync,oldFps;
 static string[] arms={"A1-expanded","B-source-groups","A2-expanded"};
 static PlayLoopCandidate(){EditorApplication.playModeStateChanged+=State;EditorApplication.update+=Poll;}
 public static void Run(){
   Contract.Require(Application.isBatchMode&&!EditorApplication.isPlayingOrWillChangePlaymode,"dedicated batch editor required; no -quit");
   string output=Environment.GetEnvironmentVariable("CITY050_PLAYLOOP_OUT");
   Contract.Require(Path.IsPathRooted(output)&&Directory.Exists(output)&&!Directory.EnumerateFileSystemEntries(output).Any(),"fresh output directory required");
   Contract.Require(!SessionState.GetBool(RunKey,false),"experiment already pending");
   EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
   SessionState.SetBool(RunKey,true);SessionState.SetInt(ExitKey,1);SessionState.SetFloat("City050.PlayLoopCandidate.start",(float)EditorApplication.timeSinceStartup);
   EditorApplication.EnterPlaymode();
 }
 static void State(PlayModeStateChange state){
   if(!SessionState.GetBool(RunKey,false))return;
   if(state==PlayModeStateChange.EnteredPlayMode){try{Setup();}catch(Exception e){Fail(e);}}
   if(state==PlayModeStateChange.EnteredEditMode){int code=SessionState.GetInt(ExitKey,1);SessionState.EraseBool(RunKey);EditorApplication.Exit(code);}
 }
 static string FileDigest(string p){using(var h=SHA256.Create())using(var s=File.OpenRead(p))return BitConverter.ToString(h.ComputeHash(s)).Replace("-","").ToLowerInvariant();}
 static string TextDigest(string text){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(System.Text.Encoding.UTF8.GetBytes(text))).Replace("-","").ToLowerInvariant();}
 static float[] Flat(Matrix4x4 m){var a=new float[16];for(int r=0;r<4;r++)for(int c=0;c<4;c++)a[r*4+c]=m[r,c];return a;}
 static bool Near(float[] a,float[] b)=>a.Length==b.Length&&a.Zip(b,(x,y)=>Mathf.Abs(x-y)<.0001f).All(x=>x);
 static string Geometry()=>TextDigest(string.Join("\n",groups.Select(g=>g.PlayLoopGeometryDigestLine())));
 static void Setup(){
   Contract.Require(QualitySettings.activeColorSpace==ColorSpace.Linear&&SystemInfo.graphicsDeviceType==GraphicsDeviceType.Vulkan,"actual Linear Vulkan required");
   dir=Environment.GetEnvironmentVariable("CITY050_PLAYLOOP_OUT");
   string root=Environment.GetEnvironmentVariable("CITY050_CAPTURE_DIR");
   var tracePath=Path.Combine(root,"frames.jsonl");Contract.Require(FileDigest(tracePath)==TraceSha,"trace drift");
   var all=JsonUtility.FromJson<Bindings>(File.ReadAllText(Path.Combine(root,"bindings.candidate.json")));
   Contract.Require(all.traceSha256==TraceSha,"mapping trace drift");
   var rigs=JsonUtility.FromJson<RigArray>("{\"rigs\":"+File.ReadAllText(Path.Combine(root,"rigs.json"))+"}").rigs;
   var hdr=JsonUtility.FromJson<Header>(File.ReadAllText(Path.Combine(root,"header.json")));
   selection=Environment.GetEnvironmentVariable("CITY050_PLAYLOOP_SEGMENT")??"day_park";
   var ticks=new Dictionary<string,int>{{"first_cafe",321},{"bus_approach",2388},{"bus_arrival",2917},{"day_park",3176}};
   Contract.Require(ticks.TryGetValue(selection,out int requestedTick),"unrecognized replay pose");
   f=File.ReadLines(tracePath).Select(s=>JsonUtility.FromJson<Frame>(s)).Single(x=>x.tick==requestedTick && x.segment==selection);
   Contract.Require(selection!="first_cafe"||f.cafeVisible,"source cafe must be active");
   var ids=new HashSet<string>(f.actors.Select(a=>a.binding));foreach(var v in f.vehicles)ids.Add(v.id);
   foreach(var c in f.cells)if(c.level<2&&c.visible)ids.Add(c.binding);ids.Add("horizon");if(f.cafeVisible)ids.Add("cafe");
   var subset=new Bindings{sourceCommit=all.sourceCommit,objects=all.objects.Where(o=>ids.Contains(o.id)).ToArray()};
   Contract.Require(subset.objects.Length==ids.Count,"incomplete actual bindings");
   oldDefault=GraphicsSettings.defaultRenderPipeline;oldQuality=QualitySettings.renderPipeline;oldRun=Application.runInBackground;oldVsync=QualitySettings.vSyncCount;oldFps=Application.targetFrameRate;
   Application.runInBackground=true;QualitySettings.vSyncCount=0;Application.targetFrameRate=60;
   var pipeline=AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>("Assets/LabImportProbe/FilmicLabelsLive/Extreme.asset");
   Contract.Require(pipeline&&pipeline.msaaSampleCount==4&&pipeline.renderScale==1f&&!pipeline.useAdaptivePerformance,"missing reviewed existing pipeline");
   GraphicsSettings.defaultRenderPipeline=pipeline;QualitySettings.renderPipeline=pipeline;
   world=new GameObject("PlayLoop NONQUALIFYING").AddComponent<ReplayWorld>();
   eye=new GameObject("Captured camera").AddComponent<Camera>();eye.enabled=false;world.eye=eye;eye.aspect=2712f/1220;eye.allowMSAA=true;eye.allowHDR=true;eye.allowDynamicResolution=false;
   eye.GetUniversalAdditionalCameraData().renderPostProcessing=false;
   world.sun=new GameObject("Captured sun").AddComponent<Light>();world.sun.type=LightType.Directional;world.sun.shadows=LightShadows.Soft;
   var sky=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/ReplaySky.shader");var water=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/ReplayWater.shader");
   Contract.Require(sky&&water,"missing actual shaders");world.sky=new Material(sky);var waterMat=new Material(water);
   var labelBundle=Environment.GetEnvironmentVariable("CITY050_LABEL_BUNDLE");Contract.Require(File.Exists(labelBundle),"missing source label receipt");
   var labelsOwned=new List<UnityEngine.Object>();world.instances=new GameObject[subset.objects.Length];
   for(int i=0;i<subset.objects.Length;i++){
      var spec=subset.objects[i];var path="Assets/LabImportProbe/"+Path.GetFileName(spec.path);
      var prefab=AssetDatabase.LoadAssetAtPath<GameObject>(path);Contract.Require(prefab,"actual imported prefab absent: "+path);
      var obj=UnityEngine.Object.Instantiate(prefab);obj.name=spec.id;world.instances[i]=obj;
      foreach(var anim in obj.GetComponentsInChildren<Animator>(true))anim.enabled=false;
      LabelPreviewAttach.Attach(obj,Path.Combine(root,spec.sidecar),labelBundle,labelsOwned,out _);
      if(spec.id=="horizon"){var r=obj.GetComponentsInChildren<Transform>(true).Single(n=>n.name=="CCN00009").GetComponent<Renderer>();Contract.Require(r,"native water absent");r.sharedMaterial=waterMat;}
   }
   rt=new RenderTexture(2712,1220,24,RenderTextureFormat.ARGBHalf,RenderTextureReadWrite.Linear){antiAliasing=4,useDynamicScale=false};rt.Create();
   Contract.Require(rt.IsCreated()&&rt.antiAliasing==4,"actual RT allocation absent");
   eye.targetTexture=rt;world.BindForEditorPreview(subset,new Trace{header=hdr,rigs=rigs,frames=new[]{f}},false);world.Apply(0);
   groups=world.instances.SelectMany(o=>o.GetComponentsInChildren<SourceInstanceGroup>(false)).Where(g=>g.isActiveAndEnabled).ToArray();
   Contract.Require(int.TryParse(Environment.GetEnvironmentVariable("CITY050_EXPECT_GROUPS"),out int expectedGroups)&&expectedGroups>0&&groups.Length==expectedGroups,"recorded active group count differs");
   Contract.Require(int.TryParse(Environment.GetEnvironmentVariable("CITY050_EXPECT_MATRICES"),out int expectedMatrices)&&expectedMatrices>0&&groups.Sum(g=>g.SourceInstanceCount)==expectedMatrices,"recorded active matrix count differs");
   Contract.Require(Camera.allCameras.All(c=>c==eye),"unexpected active scene camera");
   TargetProbe.eye=eye;TargetProbe.checkAllocation=true;
   DynamicGI.UpdateEnvironment();arm=0;SwitchArm();geometry=Geometry();
   RenderPipelineManager.beginCameraRendering+=BeginCamera;RenderPipelineManager.endCameraRendering+=EndCamera;
   deadline=EditorApplication.timeSinceStartup+150;running=true;eye.enabled=true;
 }
 static void SwitchArm(){settled=0;lastFrame=-1;endFrame=-1;endSerial=-1;
    foreach(var g in groups)g.SetPlayLoopExpanded(arm!=1);
    foreach(var g in groups)g.CheckPlayLoopMatrices(arm!=1);
 }
 static void BeginCamera(ScriptableRenderContext ctx,Camera c){
   if(!running||c!=eye)return;beginSerial=TargetProbe.observedSerial;beginTone=SourceFilmicFeature.recorded;
 }
 static void EndCamera(ScriptableRenderContext ctx,Camera c){
   if(!running||c!=eye)return;
   try{
    Contract.Require(c.enabled&&c.targetTexture==rt&&TargetProbe.frame==Time.frameCount&&TargetProbe.physicalFrame==Time.frameCount&&TargetProbe.observedSerial==beginSerial+1&&
       TargetProbe.physicalW==2712&&TargetProbe.physicalH==1220&&TargetProbe.physicalSamples==4&&SourceFilmicFeature.recorded==beginTone+1&&SourceFilmicFeature.originalSamples==4&&SourceFilmicFeature.IsApprovedHDR(TargetProbe.physicalFormat)&&TargetProbe.physicalFormat==SourceFilmicFeature.sourceFormat,"actual camera/physical target/Filmic pass not proven");
    Contract.Require(Near(Flat(TargetProbe.renderedView.inverse*Matrix4x4.Scale(new Vector3(1,1,-1))),f.camera.world),"native camera matrix drift");
    if(arm==1)Contract.Require(groups.All(g=>g.PlayLoopFrame==Time.frameCount&&g.PlayLoopDraws>0),"missing actual LateUpdate submission");
    else Contract.Require(groups.All(g=>!g.enabled&&g.PlayLoopDraws==0),"source draw leaked into expanded arm");
    Contract.Require(string.IsNullOrEmpty(SourceInstanceGroup.FatalReason),"source instancing fatal");
    endFrame=Time.frameCount;endSerial=TargetProbe.observedSerial;endDraws=groups.Sum(g=>g.PlayLoopDraws);
   }catch(Exception e){Fail(e);}
 }
 static void Poll(){
   if(!SessionState.GetBool(RunKey,false))return;
   if(!running){if(EditorApplication.timeSinceStartup-SessionState.GetFloat("City050.PlayLoopCandidate.start",0)>180 && !failed)Fail(new TimeoutException("enter-playmode deadline"));return;}
   if(EditorApplication.timeSinceStartup>deadline){Fail(new TimeoutException("real render loop deadline"));return;}
   if(endFrame==lastFrame||endFrame<0)return;
   try{
      // Read on subsequent Editor update, never WaitForEndOfFrame/SubmitRenderRequest. Reject superseding render.
      Contract.Require(endSerial==TargetProbe.observedSerial&&endFrame==TargetProbe.physicalFrame,"stale render signal");
      lastFrame=endFrame;settled++;
      if(settled<4)return;
      foreach(var g in groups)g.CheckPlayLoopMatrices(arm!=1);
      Contract.Require(Geometry()==geometry,"matrix/source identity changed");
      // Native output transfer matches the original Filmic readback control.
      string png=arms[arm]+(settled==4?"-warm1":"-warm2")+".png";var path=Path.Combine(dir,png);
      File.WriteAllBytes(path,NonQualifyingPreview.FilmReadback(rt,false));
      captures.Add(new Snap{sourceHDRFormat=SourceFilmicFeature.sourceFormat.ToString(),geometryHDRFormat=TargetProbe.physicalFormat.ToString(),arm=arms[arm],png=png,sha256=FileDigest(path),geometrySha=geometry,frame=endFrame,physicalW=TargetProbe.physicalW,physicalH=TargetProbe.physicalH,physicalSamples=TargetProbe.physicalSamples,groups=groups.Length,matrices=groups.Sum(g=>g.SourceInstanceCount),lateUpdateDraws=endDraws,view=Flat(TargetProbe.renderedView),projection=Flat(TargetProbe.renderedProjection),world=Flat(TargetProbe.renderedView.inverse*Matrix4x4.Scale(new Vector3(1,1,-1)))});
      if(settled==4)return;
      if(++arm<3){SwitchArm();return;}
      bool stable=Enumerable.Range(0,3).All(i=>captures[2*i].sha256==captures[2*i+1].sha256);
      bool restored=captures[0].sha256==captures[4].sha256;
      bool camera=captures.All(s=>Near(s.view,captures[0].view)&&Near(s.projection,captures[0].projection));
      WriteReport(new Report{segment=f.segment,tick=f.tick,api=SystemInfo.graphicsDeviceType.ToString(),device=SystemInfo.graphicsDeviceName,completed=stable&&restored&&camera,expandedRestorationExact=restored,allArmsStable=stable,cameraVerified=camera,geometryVerified=true,captures=captures.ToArray()});
      Finish(stable&&restored&&camera?0:1);
   }catch(Exception e){Fail(e);}
 }
 static void WriteReport(Report report){File.WriteAllText(Path.Combine(dir,"playloop-report.json"),JsonUtility.ToJson(report,true));}
 static void Fail(Exception e){if(failed)return;failed=true;Debug.LogException(e);
    if(!string.IsNullOrEmpty(dir)&&Directory.Exists(dir))try{WriteReport(new Report{error=e.ToString(),captures=captures.ToArray()});}catch(Exception io){Debug.LogException(io);}
    Finish(1);
 }
 static void Finish(int code){
   running=false;RenderPipelineManager.beginCameraRendering-=BeginCamera;RenderPipelineManager.endCameraRendering-=EndCamera;
   if(eye)eye.enabled=false;TargetProbe.eye=null;TargetProbe.checkAllocation=false;
   if(world){GraphicsSettings.defaultRenderPipeline=oldDefault;QualitySettings.renderPipeline=oldQuality;Application.runInBackground=oldRun;QualitySettings.vSyncCount=oldVsync;Application.targetFrameRate=oldFps;}
   SessionState.SetInt(ExitKey,code);
   if(EditorApplication.isPlayingOrWillChangePlaymode)EditorApplication.ExitPlaymode();else{SessionState.EraseBool(RunKey);EditorApplication.Exit(code);}
 }
}
}
