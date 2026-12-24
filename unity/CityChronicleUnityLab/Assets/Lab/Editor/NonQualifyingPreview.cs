// Explicit editor-only non-qualifying visual preview. Never writes a player or approval.
using System;using System.IO;using System.Linq;using System.Collections.Generic;
using UnityEditor;using UnityEditor.SceneManagement;using UnityEngine;using UnityEngine.Rendering;using UnityEngine.Rendering.Universal;
namespace City050.Lab.Editor {
public static class NonQualifyingPreview {
 [Serializable] class RigArray{public Rig[] rigs;}
 [Serializable] class Note{public string kind="desktop Vulkan debug visual, EXPANDED instances; no performance or visual parity claim",segment,phase,device,api;public int tick,width,height,requestedSamples,allocatedSamples,activeRenderers,actualGraphFrame,graphW,graphH,graphSamples;public string[] unresolved;}
 public static void PrepareLinear(){LabBuild.SelfTest();PlayerSettings.colorSpace=ColorSpace.Linear;AssetDatabase.SaveAssets();Debug.Log("Configured Linear; restart Editor before render preview");}
 public static void Run(){
   LabBuild.SelfTest();Contract.Require(QualitySettings.activeColorSpace==ColorSpace.Linear,"preview requires active Linear color; rerun PrepareLinear then restart");Contract.Require(SystemInfo.graphicsDeviceType==GraphicsDeviceType.Vulkan,"desktop preview requires real Vulkan; no software override");
   string root=Environment.GetEnvironmentVariable("CITY050_CAPTURE_DIR");
   var all=JsonUtility.FromJson<Bindings>(File.ReadAllText(Path.Combine(root,"bindings.candidate.json")));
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
   string outDir="Assets/LabImportProbe/DesktopPreviewLinear";
   Directory.CreateDirectory(outDir);AssetDatabase.Refresh();Contract.Require(!File.Exists(outDir+"/Extreme.asset"),"use a fresh preview folder");
   var old=GraphicsSettings.defaultRenderPipeline;var oldQuality=QualitySettings.GetQualityLevel();var oldPipes=new RenderPipelineAsset[QualitySettings.names.Length];var oldAA=new int[oldPipes.Length];
   for(int i=0;i<oldPipes.Length;i++){QualitySettings.SetQualityLevel(i,false);oldPipes[i]=QualitySettings.renderPipeline;oldAA[i]=QualitySettings.antiAliasing;}QualitySettings.SetQualityLevel(oldQuality,false);
   try{
      LabBuild.Pipeline(outDir);Directory.CreateDirectory("preview-desktop-linear");
      foreach(var item in selected){
         Render(item.Value,all,header,rigs);
         EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
         EditorUtility.UnloadUnusedAssetsImmediate(false);
      }
   }finally{
     TargetProbe.eye=null;GraphicsSettings.defaultRenderPipeline=old;
     for(int i=0;i<oldPipes.Length;i++){QualitySettings.SetQualityLevel(i,false);QualitySettings.renderPipeline=oldPipes[i];QualitySettings.antiAliasing=oldAA[i];}
     QualitySettings.SetQualityLevel(oldQuality,false);AssetDatabase.SaveAssets();
   }
 }
 static void Render(Frame f,Bindings all,Header header,Rig[] rigs){
    EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
    var ids=new HashSet<string>(f.actors.Select(a=>a.binding));foreach(var v in f.vehicles)ids.Add(v.id);foreach(var c in f.cells)if(c.level<2&&c.visible)ids.Add(c.binding);
    ids.Add("horizon");if(f.cafeVisible)ids.Add("cafe");
    var subset=new Bindings{sourceCommit=all.sourceCommit,objects=all.objects.Where(o=>ids.Contains(o.id)).ToArray()};
    Contract.Require(subset.objects.Length==ids.Count,"missing real preview object");
    var host=new GameObject("NON-QUALIFYING PREVIEW");var w=host.AddComponent<ReplayWorld>();
    w.eye=new GameObject("Captured camera").AddComponent<Camera>();w.eye.enabled=false;w.eye.aspect=2712f/1220;w.eye.allowMSAA=true;w.eye.allowDynamicResolution=false;w.eye.GetUniversalAdditionalCameraData().renderPostProcessing=false;
    w.sun=new GameObject("Captured sun").AddComponent<Light>();w.sun.type=LightType.Directional;w.sun.shadows=LightShadows.Soft;
    var sky=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/ReplaySky.shader");var water=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/ReplayWater.shader");
    Contract.Require(sky&&water,"preview shader missing");w.sky=new Material(sky);
    var waterMat=new Material(water);w.instances=new GameObject[subset.objects.Length];
    for(int i=0;i<subset.objects.Length;i++){
      var spec=subset.objects[i];string path="Assets/LabImportProbe/"+Path.GetFileName(spec.path);
      AssetDatabase.ImportAsset(path,ImportAssetOptions.ForceSynchronousImport|ImportAssetOptions.ForceUpdate);
      var prefab=AssetDatabase.LoadAssetAtPath<GameObject>(path);Contract.Require(prefab!=null,"preview asset missing "+spec.id);
      var obj=(GameObject)PrefabUtility.InstantiatePrefab(prefab);obj.name=spec.id;w.instances[i]=obj;
      foreach(var anim in obj.GetComponentsInChildren<Animator>(true))anim.enabled=false;
      if(spec.id=="horizon"){var shore=obj.GetComponentsInChildren<Transform>(true).Single(n=>n.name=="CCN00009").GetComponent<Renderer>();Contract.Require(shore!=null,"actual water node unresolved");shore.sharedMaterial=waterMat;}
    }
    var rt=new RenderTexture(2712,1220,24,RenderTextureFormat.ARGB32,RenderTextureReadWrite.sRGB){antiAliasing=4,useDynamicScale=false};rt.Create();
    Contract.Require(rt.IsCreated()&&rt.width==2712&&rt.height==1220&&rt.antiAliasing==4,"desktop target allocation failed");
    w.eye.targetTexture=rt;w.BindForEditorPreview(subset,new Trace{frames=new[]{f},rigs=rigs,header=header});w.Apply(0);DynamicGI.UpdateEnvironment();
    var request=new UniversalRenderPipeline.SingleCameraRequest{destination=rt};
    Contract.Require(RenderPipeline.SupportsRenderRequest(w.eye,request),"URP single-camera request unavailable");
    TargetProbe.eye=w.eye;TargetProbe.checkAllocation=true;
    RenderPipeline.SubmitRenderRequest(w.eye,request);
    // Read back the native image; not a benchmark or display-present timing.
    var prev=RenderTexture.active;RenderTexture.active=rt;
    var pix=new Texture2D(2712,1220,TextureFormat.RGB24,false);pix.ReadPixels(new Rect(0,0,2712,1220),0,0);pix.Apply();
    File.WriteAllBytes("preview-desktop-linear/"+f.segment+"-"+f.tick+".png",pix.EncodeToPNG());
    var note=new Note{segment=f.segment,phase=f.phase,tick=f.tick,device=SystemInfo.graphicsDeviceName,api=SystemInfo.graphicsDeviceType.ToString(),
      width=rt.width,height=rt.height,requestedSamples=4,allocatedSamples=rt.antiAliasing,activeRenderers=w.instances.Sum(o=>o.GetComponentsInChildren<Renderer>(false).Count(r=>r.enabled)),actualGraphFrame=TargetProbe.frame,graphW=TargetProbe.w,graphH=TargetProbe.h,graphSamples=TargetProbe.samples,
      unresolved=new[]{"expanded original instances (not benchmark)","Godot reference screenshots not yet compared","font layout","mesh LOD selection","shadow proxies","photometric/IBL and filmic equivalence","native Android pre-resolve validation"}};
    File.WriteAllText("preview-desktop-linear/"+f.segment+"-"+f.tick+".json",JsonUtility.ToJson(note,true));
    RenderTexture.active=prev;TargetProbe.eye=null;TargetProbe.checkAllocation=false;w.eye.targetTexture=null;
    UnityEngine.Object.DestroyImmediate(pix);rt.Release();UnityEngine.Object.DestroyImmediate(rt);UnityEngine.Object.DestroyImmediate(waterMat);UnityEngine.Object.DestroyImmediate(w.sky);
 }
}
}
