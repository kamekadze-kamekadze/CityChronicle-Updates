// Explicit editor-only non-qualifying visual preview. Never writes a player or approval.
using System;using System.IO;using System.Linq;using System.Collections.Generic;
using System.Security.Cryptography;using System.Diagnostics;using UnityEditor;using UnityEditor.SceneManagement;using UnityEngine;using UnityEngine.Rendering;using UnityEngine.Rendering.Universal;
namespace City050.Lab.Editor {
public static class NonQualifyingPreview {
 [Serializable] class RigArray{public Rig[] rigs;}
 [Serializable] class Note{public string kind="desktop Vulkan debug visual, EXPANDED instances; no performance or visual parity claim",segment,phase,device,api;public int tick,width,height,requestedSamples,allocatedSamples,activeRenderers,actualGraphFrame,graphW,graphH,graphSamples;public string[] unresolved;public int originalInstanceGroups,originalInstanceMatrices,instancedDrawSubmissions;public bool instancingSubmitVerified;public bool nativeFilmicPass;public string nativeFilmicHDRFormat,geometryHDRFormat;public int nativeFilmicSourceSamples;public long nativeFilmicRequests;public int exactSourceLabels,glyphLayers;public string labelsReceiptSha256;public string sourceFilmicPngSha256;public string traceSha256,pngSha256,settledPngSha256,repeatPngSha256;public bool repeatedPixelsStable,cameraTransformVerified,activeCameraVerified,nativeGraphAllocationVerified;public float[] renderedView,renderedProjection,renderedCameraWorld;public double firstSubmissionMs,settleSubmissionMs,repeatSubmissionMs;public NativeSkyIblCandidate.Evidence nativeSkyCandidate;}
 public static void RunMaterialDiagnostics(){Contract.Require(Environment.GetEnvironmentVariable("CITY050_PREVIEW_MODE")=="cafe-material-diagnostic","diagnostic mode required");Run();SourceMaterialMappingAudit.Run();}
 public static void PrepareLinear(){LabBuild.SelfTest();PlayerSettings.colorSpace=ColorSpace.Linear;AssetDatabase.SaveAssets();UnityEngine.Debug.Log("Configured Linear; restart Editor before render preview");}
 public static void Run(){
   LabBuild.SelfTest();Contract.Require(QualitySettings.activeColorSpace==ColorSpace.Linear,"preview requires active Linear color; rerun PrepareLinear then restart");Contract.Require(SystemInfo.graphicsDeviceType==GraphicsDeviceType.Vulkan,"desktop preview requires real Vulkan; no software override");
   string root=Environment.GetEnvironmentVariable("CITY050_CAPTURE_DIR");
   var all=JsonUtility.FromJson<Bindings>(File.ReadAllText(Path.Combine(root,"bindings.candidate.json")));Contract.Require(Digest(Path.Combine(root,"frames.jsonl"))==all.traceSha256,"trace digest mismatch");
   var rigs=JsonUtility.FromJson<RigArray>("{\"rigs\":"+File.ReadAllText(Path.Combine(root,"rigs.json"))+"}").rigs;
   var header=JsonUtility.FromJson<Header>(File.ReadAllText(Path.Combine(root,"header.json")));
   var selected=new Dictionary<string,Frame>();
   foreach(var line in File.ReadLines(Path.Combine(root,"frames.jsonl"))){
      // Source frames are not inferred from route coordinates.
      var f=JsonUtility.FromJson<Frame>(line);
      if(f.segment=="first_cafe"&&!f.cafeVisible)continue;
      if(!selected.ContainsKey(f.segment))selected.Add(f.segment,f);
      if(selected.Count==4)break;
   }
   Contract.Require(selected.Count==4,"missing actual captured clip");
   string mode=Environment.GetEnvironmentVariable("CITY050_PREVIEW_MODE");bool aba=mode=="cafe-lamps-aba";bool liveTone=mode=="filmic-labels-live";bool instanced=mode=="filmic-labels-instanced";bool mix=mode=="filmic-labels"||mode=="filmic-labels-ibl"||instanced||liveTone||aba;
   bool diagnostic=mode=="cafe-material-diagnostic",filmic=mode=="filmic-candidate"||mix,labels=mode=="labels-candidate"||mix,ibl=mode=="ibl-candidate"||mode=="filmic-labels-ibl";
   Contract.Require(mode==null||mode==""||diagnostic||filmic||labels||ibl,"unknown preview mode");
   string output=mix?"preview-desktop-"+mode:diagnostic?"preview-desktop-cafe-diagnostic":filmic?"preview-desktop-filmic-candidate":labels?"preview-desktop-labels-candidate-v2":ibl?"preview-desktop-native-ibl-candidate":"preview-desktop-linear-v3";
   string outDir="Assets/LabImportProbe/"+(mix?(aba?"CafeLampsABA":liveTone?"FilmicLabelsLive":instanced?"FilmicLabelsInstanced":ibl?"FilmicLabelsIbl":"FilmicLabels"):diagnostic?"CafeDiagnostic":filmic?"FilmicCandidate":labels?"LabelsCandidateV2":ibl?"NativeIblCandidate":"DesktopPreviewLinearV3");
   Directory.CreateDirectory(outDir);AssetDatabase.Refresh();Contract.Require(!File.Exists(outDir+"/Extreme.asset"),"use a fresh preview folder");
   var old=GraphicsSettings.defaultRenderPipeline;var oldQuality=QualitySettings.GetQualityLevel();var oldPipes=new RenderPipelineAsset[QualitySettings.names.Length];var oldAA=new int[oldPipes.Length];
   for(int i=0;i<oldPipes.Length;i++){QualitySettings.SetQualityLevel(i,false);oldPipes[i]=QualitySettings.renderPipeline;oldAA[i]=QualitySettings.antiAliasing;}QualitySettings.SetQualityLevel(oldQuality,false);
   try{
      LabBuild.Pipeline(outDir,liveTone);Directory.CreateDirectory(output);
      foreach(var item in selected){
         if((diagnostic||aba) && item.Key!="first_cafe")continue; Render(item.Value,all,header,rigs,output,diagnostic,filmic,labels,ibl,instanced,liveTone,aba,root);
         EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
         EditorUtility.UnloadUnusedAssetsImmediate(false);
      }
   }finally{
     TargetProbe.eye=null;GraphicsSettings.defaultRenderPipeline=old;
     for(int i=0;i<oldPipes.Length;i++){QualitySettings.SetQualityLevel(i,false);QualitySettings.renderPipeline=oldPipes[i];QualitySettings.antiAliasing=oldAA[i];}
     QualitySettings.SetQualityLevel(oldQuality,false);AssetDatabase.SaveAssets();
   }
 }
  static void CaptureDiagnostic(GameObject cafe,Camera eye,RenderTexture rt,UniversalRenderPipeline.SingleCameraRequest request,string dir){
    var p=GraphicsSettings.currentRenderPipeline as UniversalRenderPipelineAsset;Contract.Require(p!=null,"URP absent");
    bool original=p.useSRPBatcher;
    void Snap(string name){RenderPipeline.SubmitRenderRequest(eye,request);var old=RenderTexture.active;RenderTexture.active=rt;
      var img=new Texture2D(2712,1220,TextureFormat.RGB24,false);img.ReadPixels(new Rect(0,0,2712,1220),0,0);img.Apply();
      File.WriteAllBytes(dir+"/"+name+".png",img.EncodeToPNG());UnityEngine.Object.DestroyImmediate(img);RenderTexture.active=old;
      UnityEngine.Debug.Log("Nonqualifying material diagnostic: "+name+" actual SRP batcher flag "+GraphicsSettings.useScriptableRenderPipelineBatching);
    }
    p.useSRPBatcher=true;Snap("srp-on-A1");p.useSRPBatcher=false;Snap("srp-off-B");p.useSRPBatcher=true;Snap("srp-on-A2");p.useSRPBatcher=original;
    var debugShader=Shader.Find("Universal Render Pipeline/Unlit");Contract.Require(debugShader!=null,"URP unlit unavailable");
    var clones=new Dictionary<Material,Material>();var saved=new Dictionary<Renderer,Material[]>();
    try{
      foreach(var r in cafe.GetComponentsInChildren<Renderer>(true)){
        var current=r.sharedMaterials;saved.Add(r,current);var mapped=(Material[])current.Clone();
        for(int i=0;i<mapped.Length;i++){var m=mapped[i];
          // Only opaque glTF material surfaces. Glass stays in original shader.
          if(!m||m.renderQueue>2500||!m.HasProperty("baseColorFactor"))continue;
          if(!clones.TryGetValue(m,out var replacement)){
             replacement=new Material(debugShader);replacement.SetColor("_BaseColor",m.GetColor("baseColorFactor"));
             if(m.HasProperty("baseColorTexture")){replacement.SetTexture("_BaseMap",m.GetTexture("baseColorTexture"));replacement.SetTextureScale("_BaseMap",m.GetTextureScale("baseColorTexture"));replacement.SetTextureOffset("_BaseMap",m.GetTextureOffset("baseColorTexture"));}
             clones.Add(m,replacement);
          }
          mapped[i]=replacement;
        }
        r.sharedMaterials=mapped;
      }
      Snap("source-albedo-only-no-lighting-NOT-PARITY");
    }finally{foreach(var kv in saved)kv.Key.sharedMaterials=kv.Value;foreach(var m in clones.Values)UnityEngine.Object.DestroyImmediate(m);p.useSRPBatcher=original;}
 }

  internal static byte[] FilmReadback(RenderTexture source,bool apply){
    var shader=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/SourceFilmicPreview.shader");Contract.Require(shader!=null&&shader.isSupported,"filmic candidate unavailable");
    var material=new Material(shader);material.SetFloat("_ApplyFilmic",apply?1:0);
    var outTarget=new RenderTexture(2712,1220,0,RenderTextureFormat.ARGB32,RenderTextureReadWrite.sRGB);outTarget.Create();
    bool srgb=GL.sRGBWrite;var active=RenderTexture.active;
    try{GL.sRGBWrite=true;Graphics.Blit(source,outTarget,material);return ReadNative(outTarget);}
    finally{GL.sRGBWrite=srgb;RenderTexture.active=active;outTarget.Release();UnityEngine.Object.DestroyImmediate(outTarget);UnityEngine.Object.DestroyImmediate(material);}
 }
 static string Digest(string path){using(var h=SHA256.Create())using(var stream=File.OpenRead(path))return BitConverter.ToString(h.ComputeHash(stream)).Replace("-","").ToLowerInvariant();}
 static float[] Flat(Matrix4x4 m){var a=new float[16];for(int r=0;r<4;r++)for(int c=0;c<4;c++)a[r*4+c]=m[r,c];return a;}
 static bool CameraMatches(float[] a,float[] b){if(a==null||b==null||a.Length!=b.Length)return false;for(int i=0;i<a.Length;i++)if(Mathf.Abs(a[i]-b[i])>.0001f)return false;return true;}
 static byte[] ReadNative(RenderTexture rt){var prev=RenderTexture.active;RenderTexture.active=rt;var img=new Texture2D(2712,1220,TextureFormat.RGB24,false);try{img.ReadPixels(new Rect(0,0,2712,1220),0,0);img.Apply();return img.EncodeToPNG();}finally{RenderTexture.active=prev;UnityEngine.Object.DestroyImmediate(img);}}
 static void Render(Frame f,Bindings all,Header header,Rig[] rigs,string output,bool diagnostic,bool filmic,bool labels,bool ibl,bool instanced,bool liveTone,bool aba,string captureRoot){
    EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
    var ids=new HashSet<string>(f.actors.Select(a=>a.binding));foreach(var v in f.vehicles)ids.Add(v.id);foreach(var c in f.cells)if(c.level<2&&c.visible)ids.Add(c.binding);
    ids.Add("horizon");if(f.cafeVisible)ids.Add("cafe");
    var subset=new Bindings{sourceCommit=all.sourceCommit,objects=all.objects.Where(o=>ids.Contains(o.id)).ToArray()};
    Contract.Require(subset.objects.Length==ids.Count,"missing real preview object");
    var host=new GameObject("NON-QUALIFYING PREVIEW");var w=host.AddComponent<ReplayWorld>();
    w.eye=new GameObject("Captured camera").AddComponent<Camera>();w.eye.enabled=false;w.eye.aspect=2712f/1220;w.eye.allowMSAA=true;w.eye.allowHDR=filmic;w.eye.allowDynamicResolution=false;w.eye.GetUniversalAdditionalCameraData().renderPostProcessing=false;
    w.sun=new GameObject("Captured sun").AddComponent<Light>();w.sun.type=LightType.Directional;w.sun.shadows=LightShadows.Soft;
    var sky=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/ReplaySky.shader");var water=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/ReplayWater.shader");
    Contract.Require(sky&&water,"preview shader missing");w.sky=new Material(sky);
    var waterMat=new Material(water);w.instances=new GameObject[subset.objects.Length];var ownedLabels=new List<UnityEngine.Object>();int glyphLayers=0,labelCount=0;string labelBundle=Environment.GetEnvironmentVariable("CITY050_LABEL_BUNDLE");if(labels)Contract.Require(!string.IsNullOrEmpty(labelBundle)&&File.Exists(labelBundle),"missing exact Label3D source receipt");
    for(int i=0;i<subset.objects.Length;i++){
      var spec=subset.objects[i];string path="Assets/LabImportProbe/"+Path.GetFileName(spec.path);
      AssetDatabase.ImportAsset(path,ImportAssetOptions.ForceSynchronousImport|ImportAssetOptions.ForceUpdate);
      var prefab=AssetDatabase.LoadAssetAtPath<GameObject>(path);Contract.Require(prefab!=null,"preview asset missing "+spec.id);
      var obj=(GameObject)PrefabUtility.InstantiatePrefab(prefab);obj.name=spec.id;w.instances[i]=obj;
      foreach(var anim in obj.GetComponentsInChildren<Animator>(true))anim.enabled=false; if(labels){glyphLayers+=LabelPreviewAttach.Attach(obj,Path.Combine(captureRoot,spec.sidecar),labelBundle,ownedLabels,out int count);labelCount+=count;}
      if(spec.id=="horizon"){var shore=obj.GetComponentsInChildren<Transform>(true).Single(n=>n.name=="CCN00009").GetComponent<Renderer>();Contract.Require(shore!=null,"actual water node unresolved");shore.sharedMaterial=waterMat;}
    }
    var rt=new RenderTexture(2712,1220,24,filmic?RenderTextureFormat.ARGBHalf:RenderTextureFormat.ARGB32,filmic?RenderTextureReadWrite.Linear:RenderTextureReadWrite.sRGB){antiAliasing=4,useDynamicScale=false};rt.Create();
    Contract.Require(rt.IsCreated()&&rt.width==2712&&rt.height==1220&&rt.antiAliasing==4,"desktop target allocation failed");
    w.eye.targetTexture=rt;w.BindForEditorPreview(subset,new Trace{frames=new[]{f},rigs=rigs,header=header},!instanced);w.Apply(0);NativeSkyIblCandidate.Candidate nativeSky=null;if(ibl){nativeSky=NativeSkyIblCandidate.Prepare(Environment.GetEnvironmentVariable("CITY050_NATIVE_SKY_RECEIPT"),all.traceSha256);NativeSkyIblCandidate.Apply(nativeSky);}DynamicGI.UpdateEnvironment();
    var request=new UniversalRenderPipeline.SingleCameraRequest{destination=rt};
    Contract.Require(RenderPipeline.SupportsRenderRequest(w.eye,request),"URP single-camera request unavailable");
    TargetProbe.eye=w.eye;TargetProbe.checkAllocation=true;
    var groups=instanced?w.instances.SelectMany(o=>o.GetComponentsInChildren<SourceInstanceGroup>(false)).Where(g=>g.isActiveAndEnabled).ToArray():Array.Empty<SourceInstanceGroup>();int matrixCount=groups.Sum(g=>g.SourceInstanceCount),drawCount=0; if(instanced){Contract.Require(groups.Length>0 && matrixCount>0,"no original source instance groups");foreach(var g in groups)drawCount+=g.SubmitEditorPreview(w.eye);Contract.Require(drawCount>0,"no submitted instance batches");}
    var stamps=new double[3];var paths=new string[3];var matrices=new float[3][];var name=output+"/"+f.segment+"-"+f.tick;
    for(int i=0;i<3;i++){
      long toneSerial=SourceFilmicFeature.recorded;long serial=TargetProbe.observedSerial;var sw=Stopwatch.StartNew();RenderPipeline.SubmitRenderRequest(w.eye,request);sw.Stop();stamps[i]=sw.Elapsed.TotalMilliseconds;
      Contract.Require(TargetProbe.observedSerial>serial&&TargetProbe.w==2712&&TargetProbe.h==1220&&TargetProbe.samples==4,"no observed real camera render");
      if(liveTone)SourceFilmicFeature.RequireSignal(Time.frameCount);if(liveTone)Contract.Require(TargetProbe.physicalFormat==SourceFilmicFeature.sourceFormat&&SourceFilmicFeature.recorded==toneSerial+1&&SourceFilmicFeature.sourceWidth==2712&&SourceFilmicFeature.sourceHeight==1220,"live tone pass not observed on actual camera");var renderedWorld=TargetProbe.renderedView.inverse*Matrix4x4.Scale(new Vector3(1,1,-1));matrices[i]=Flat(renderedWorld);
      Contract.Require(CameraMatches(matrices[i],f.camera.world),"actual RenderGraph camera matrix differs from recorded source");
      paths[i]=name+(i==0?"-first":i==1?"-warm1":"-warm2")+".png";File.WriteAllBytes(paths[i],filmic?FilmReadback(rt,false):ReadNative(rt));
    }
    if(ibl)NativeSkyIblCandidate.VerifyAfterRender(nativeSky);var note=new Note{nativeFilmicHDRFormat=liveTone?SourceFilmicFeature.sourceFormat.ToString():"not-applicable",geometryHDRFormat=TargetProbe.physicalFormat.ToString(),nativeFilmicPass=liveTone,nativeFilmicSourceSamples=liveTone?SourceFilmicFeature.originalSamples:0,nativeFilmicRequests=liveTone?3:0,kind=instanced?"desktop Vulkan debug visual, ORIGINAL source instance groups submitted; visual equality/performance not implied":"desktop Vulkan debug visual, EXPANDED instances; no performance or visual parity claim",originalInstanceGroups=groups.Length,originalInstanceMatrices=matrixCount,instancedDrawSubmissions=drawCount,instancingSubmitVerified=instanced&&drawCount>0,nativeSkyCandidate=ibl?nativeSky.evidence:null,exactSourceLabels=labelCount,glyphLayers=glyphLayers,labelsReceiptSha256=labels?Digest(labelBundle):null,traceSha256=all.traceSha256,pngSha256=Digest(paths[0]),settledPngSha256=Digest(paths[1]),repeatPngSha256=Digest(paths[2]),repeatedPixelsStable=Digest(paths[1])==Digest(paths[2]),activeCameraVerified=true,cameraTransformVerified=true,renderedCameraWorld=matrices[2],renderedView=Flat(TargetProbe.renderedView),renderedProjection=Flat(TargetProbe.renderedProjection),
      nativeGraphAllocationVerified=TargetProbe.physicalW==2712&&TargetProbe.physicalH==1220&&TargetProbe.physicalSamples==4,
      firstSubmissionMs=stamps[0],settleSubmissionMs=stamps[1],repeatSubmissionMs=stamps[2],
      segment=f.segment,phase=f.phase,tick=f.tick,device=SystemInfo.graphicsDeviceName,api=SystemInfo.graphicsDeviceType.ToString(),
      width=rt.width,height=rt.height,requestedSamples=4,allocatedSamples=rt.antiAliasing,activeRenderers=w.instances.Sum(o=>o.GetComponentsInChildren<Renderer>(false).Count(r=>r.enabled)),actualGraphFrame=TargetProbe.frame,graphW=TargetProbe.w,graphH=TargetProbe.h,graphSamples=TargetProbe.samples,
      unresolved=new[]{instanced?"source group submissions; GPU culling/workload not proven":"expanded original instances (not benchmark)",labels?"glyph shape mapped; material appearance not proven":"font layout","mesh LOD selection","shadow proxies","photometric/IBL and filmic equivalence","native Android pre-resolve validation"}};
    if(filmic){File.WriteAllBytes(name+"-source-filmic-candidate.png",liveTone?File.ReadAllBytes(paths[2]):FilmReadback(rt,true));note.sourceFilmicPngSha256=Digest(name+"-source-filmic-candidate.png");File.WriteAllText(name+"-filmic-scope.txt",liveTone?"Live RenderGraph Filmic. Warm output already processed; this is not an identity vs curve pair. Compare against readback Filmic control.":"Same HDR warm input; source filmic curve, desktop diagnostic. Godot Mobile UNORM scaling, lighting/IBL and dithering unresolved. Never approval.");} File.WriteAllText(name+".json",JsonUtility.ToJson(note,true));if(aba)CafeLampAblation.Run(f,all.traceSha256,name,w.eye,rt,request,r=>FilmReadback(r,true),Digest);if(diagnostic)CaptureDiagnostic(w.instances.Single(x=>x.name=="cafe"),w.eye,rt,request,output);TargetProbe.eye=null;TargetProbe.checkAllocation=false;w.eye.targetTexture=null;
    if(nativeSky!=null){RenderSettings.skybox=null;UnityEngine.Object.DestroyImmediate(nativeSky.sky);UnityEngine.Object.DestroyImmediate(nativeSky.panorama);}rt.Release();UnityEngine.Object.DestroyImmediate(rt);UnityEngine.Object.DestroyImmediate(waterMat);UnityEngine.Object.DestroyImmediate(w.sky);foreach(var o in ownedLabels.Distinct())if(o)UnityEngine.Object.DestroyImmediate(o);
 }
}
}
