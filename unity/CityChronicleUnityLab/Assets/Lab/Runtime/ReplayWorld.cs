using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using UnityEngine;
namespace City050.Lab {
// Binds actual imported dispatch objects once, before the timed windows. Never constructs substitute art.
public sealed class ReplayWorld : MonoBehaviour {
 public TextAsset bindingsJson,compressedFrames,rigJson,headerJson; public string labRevision,bindingsSha;
 public Camera eye;public Light sun;public Material sky;public GameObject[] instances;
 public Bindings b {get;private set;} public Trace trace {get;private set;}
 sealed class Node {
    public Transform root,skeleton;public ObjectBinding spec;public Transform[] bones;
    public Dictionary<string,Transform> parts=new Dictionary<string,Transform>();public int seen=-1;
 }
 Dictionary<string,Node> nodes=new Dictionary<string,Node>();
 List<Light> lamps=new List<Light>();
 [Serializable] class RigArray { public Rig[] rigs; }
 List<Node> temporal=new List<Node>(),cafes=new List<Node>();
 readonly Dictionary<string,Transform> lookup=new Dictionary<string,Transform>();
 void Index(Transform root){
    lookup.Clear();
    foreach(var t in root.GetComponentsInChildren<Transform>(true)){
        if(lookup.ContainsKey(t.name))lookup[t.name]=null;else lookup.Add(t.name,t);}
 }
 Transform Find(Transform root,string path){if(path!=null && (path.StartsWith("@name:") || path.StartsWith("@parent:"))){
        bool parent=path.StartsWith("@parent:");string name=path.Substring(parent?8:6);
        Contract.Require(lookup.TryGetValue(name,out var target) && target!=null,"ambiguous/missing imported node "+path);return parent?target.parent:target;}
      var t=path=="."?root:(!string.IsNullOrEmpty(path)?root.Find(path):null);
    Contract.Require(t!=null,"unresolved import path: "+root.name+"/"+path);return t;}
 static void Active(Transform root,bool yes){if(root.gameObject.activeSelf!=yes)root.gameObject.SetActive(yes);}
 public void Bind(){
    b=JsonUtility.FromJson<Bindings>(bindingsJson.text);var frames=new List<Frame>();
    using(var raw=new MemoryStream(compressedFrames.bytes,false))
    using(var gzip=new GZipStream(raw,CompressionMode.Decompress))
    using(var reader=new StreamReader(gzip)){string line;while((line=reader.ReadLine())!=null)frames.Add(JsonUtility.FromJson<Frame>(line));}
    trace=new Trace{frames=frames.ToArray(),header=JsonUtility.FromJson<Header>(headerJson.text),rigs=JsonUtility.FromJson<RigArray>("{\"rigs\":"+rigJson.text+"}").rigs};
    BindObjects(false);
 }
 #if UNITY_EDITOR
 public void BindForEditorPreview(Bindings prepared,Trace source,bool expanded=true){b=prepared;trace=source;BindObjects(expanded);}
 #endif
 // Added to the built player by the Editor. Missing provenance disables only the foliage trial.
 [HideInInspector] public string[] vegetationKeys;
 internal readonly List<SourceInstanceGroup> Vegetation=new List<SourceInstanceGroup>();
 void BindObjects(bool expandedEditorPreview){
    var vegetation=new HashSet<string>(vegetationKeys??Array.Empty<string>());
    for(int j=0;j<trace.frames.Max(f=>f.lights.Length);j++){var lamp=new GameObject("TraceLamp"+j).AddComponent<Light>();lamp.type=LightType.Point;lamp.enabled=false;lamps.Add(lamp);}
    foreach(var existing in instances.SelectMany(x=>x.GetComponentsInChildren<Light>(true)))existing.enabled=false;
    Contract.Require(b.sourceCommit==Contract.Control && trace.header.sourceCommit==Contract.Control && trace.header.variant=="stream" &&
        trace.header.width==2712 && trace.header.height==1220 && trace.header.fixedHz==60,"bad trace control");
    Contract.Require(instances.Length==b.objects.Length && sky!=null,"missing visual mappings");
    var rigs=new Dictionary<string,Rig>();foreach(var r in trace.rigs)rigs.Add(r.id,r);
    for(int i=0;i<b.objects.Length;i++){
        var a=b.objects[i];
        Contract.Require(instances[i].GetComponentsInChildren<Renderer>(true).All(r=>r.sharedMaterials.All(m=>m && m.shader && m.shader.isSupported && m.shader.name!="Hidden/InternalErrorShader")),"unsupported physical shader "+a.id);
        var n=new Node{spec=a,root=instances[i].transform};nodes.Add(a.id,n);
        Index(n.root);Contract.Set(n.root,a.placement,true);
        if(a.initiallyHidden!=null)foreach(var path in a.initiallyHidden)Active(Find(n.root,path),false);
        if(a.rendererSettings!=null)foreach(var rs in a.rendererSettings){var t=Find(n.root,rs.nodePath);
            foreach(var r in t.GetComponents<Renderer>()){r.gameObject.layer=SourceInstanceGroup.SourceLayer(rs.layers);r.shadowCastingMode=(UnityEngine.Rendering.ShadowCastingMode)rs.castsShadows;}}
        if(!expandedEditorPreview&&a.instanceGroups!=null)foreach(var g in a.instanceGroups){
            var t=Find(n.root,g.parentPath);var items=Array.ConvertAll(g.instancePaths,x=>Find(n.root,x));
            var group=t.gameObject.AddComponent<SourceInstanceGroup>();
            group.Init(t,items,g);
            if(vegetation.Contains(a.id+"|"+g.parentPath))Vegetation.Add(group);
        }
        if(a.parts!=null)foreach(var part in a.parts)n.parts.Add(part.indexPath,Find(n.root,part.nodePath));
        if(a.role=="actor"){
            n.skeleton=Find(n.root,a.skeletonPath);var rig=rigs[a.rig];Contract.Require(a.bonePaths.Length==rig.names.Length,"rig width mismatch");n.bones=Array.ConvertAll(a.bonePaths,p=>Find(n.root,p));
            for(int j=0;j<n.bones.Length;j++)Contract.Require(rig.parents[j]<0 || n.bones[j].parent==n.bones[rig.parents[j]],"bone hierarchy mismatch");
        }
        if(a.role=="cafe")cafes.Add(n);
        if(a.role!="horizon" && a.role!="cafe"){temporal.Add(n);Active(n.root,false);}
    }
    lookup.Clear();RenderSettings.skybox=sky;RenderSettings.ambientMode=UnityEngine.Rendering.AmbientMode.Skybox;RenderSettings.defaultReflectionMode=UnityEngine.Rendering.DefaultReflectionMode.Skybox;RenderSettings.sun=sun;RenderSettings.fogMode=FogMode.Exponential;RenderSettings.fog=true;
 }
 void Show(Node n,int i){n.seen=i;Active(n.root,true);}
 // Explicit diagnostic experiment only: never attached to ReplayWorld or initialized by Bind.
 // Dropping the controller's delegate releases the entire experiment object and pose arrays.
 internal sealed class PoseCacheExperiment {
    readonly ReplayWorld world;
    readonly Dictionary<float[],Contract.LocalPose[]> cache=new Dictionary<float[],Contract.LocalPose[]>();
    internal PoseCacheExperiment(ReplayWorld world,List<int> selected){
      this.world=world;
      int count=selected==null?world.trace.frames.Length:selected.Count;
      for(int i=0;i<count;i++){
        var frame=world.trace.frames[selected==null?i:selected[i]];
        foreach(var actor in frame.actors){
          var data=actor.bones;
          if(cache.ContainsKey(data))continue;
          var poses=new Contract.LocalPose[data.Length/16];
          for(int j=0;j<poses.Length;j++)poses[j]=Contract.Bone(data,j*16);
          cache.Add(data,poses);
        }
      }
    }
    internal void Apply(int i){
      var f=world.ApplyScene(i);
      foreach(var a in f.actors){
        var n=world.ActorRoot(a,i);var poses=cache[a.bones];
        for(int j=0;j<n.bones.Length;j++)poses[j].Apply(n.bones[j]);
      }
      world.EndFrame(i);
    }
 }
 public void Apply(int i){
    var f=ApplyScene(i);
    foreach(var a in f.actors){
      var n=ActorRoot(a,i);
      for(int j=0;j<n.bones.Length;j++)Contract.Set(n.bones[j],a.bones,false,j*16);
    }
    EndFrame(i);
 }
 Frame ApplyScene(int i){
    var f=trace.frames[i];Contract.Set(eye.transform,f.camera.world,true);eye.cullingMask=f.camera.cullMask;eye.fieldOfView=f.camera.fov;eye.nearClipPlane=f.camera.near;eye.farClipPlane=f.camera.far;
    Contract.Set(sun.transform,f.sun.world,true);sun.color=Contract.Color4(f.sun.color);sun.intensity=f.sun.energy;
    var e=f.environment;RenderSettings.ambientIntensity=e.ambientEnergy;RenderSettings.fogDensity=e.fogDensity;RenderSettings.fogColor=Contract.Color4(e.fogColor);
    Shader.SetGlobalFloat("_City050ReplaySeconds",(float)f.t);
    var fog=Contract.Color4(e.fogColor).linear;Shader.SetGlobalVector("_City050FogRadiance",new Vector4(fog.r,fog.g,fog.b,e.fogDensity));
    if(sky.shader.name=="City050/ReplaySky"){
       sky.SetVector("_SkyTop",Contract.Color4(e.skyTop).linear);sky.SetVector("_SkyHorizon",Contract.Color4(e.skyHorizon).linear);
       sky.SetVector("_GroundBottom",Contract.Color4(e.groundBottom).linear);sky.SetVector("_GroundHorizon",Contract.Color4(e.groundHorizon).linear);
       sky.SetVector("_City050SunDirection",-sun.transform.forward);sky.SetVector("_City050SunRadiance",Contract.Color4(f.sun.color).linear*f.sun.energy);
       sky.SetFloat("_City050SunAngularDegrees",0);eye.clearFlags=CameraClearFlags.SolidColor;eye.backgroundColor=Contract.Color4(e.fogColor);
    }else{
       sky.SetColor("_SkyTop",Contract.Color4(e.skyTop));sky.SetColor("_SkyHorizon",Contract.Color4(e.skyHorizon));
       sky.SetColor("_GroundBottom",Contract.Color4(e.groundBottom));sky.SetColor("_GroundHorizon",Contract.Color4(e.groundHorizon));
    }
    for(int j=0;j<lamps.Count;j++){var l=lamps[j];l.enabled=j<f.lights.Length;if(!l.enabled)continue;var p=f.lights[j];
        Contract.Require(p.type=="OmniLight3D","unsupported light type");Contract.Set(l.transform,p.world,true);l.color=Contract.Color4(p.color);l.intensity=p.energy;l.range=p.range;l.shadows=p.shadows?LightShadows.Soft:LightShadows.None;}
    var probe=f.camera.probe;var pos=probe.unityWorld;var q=eye.WorldToViewportPoint(new Vector3(pos[0],pos[1],pos[2]));
    Contract.Require(q.z>0 && Mathf.Abs(2712*q.x-probe.godotPixelTopLeft[0])<1f && Mathf.Abs(1220*(1f-q.y)-probe.godotPixelTopLeft[1])<1f,"camera landmark projection mismatch");
    foreach(var n in cafes){Active(n.root,f.cafeVisible);if(f.cafeVisible)Contract.Set(n.root,f.cafeWorld,true);}
    var horizon=nodes["horizon"];Contract.Set(horizon.root,f.horizonWorld,true);
    foreach(var c in f.cells){
        if(c.level<2 && c.visible){var n=nodes[c.binding];Show(n,i);Contract.Set(n.root,c.world,true);foreach(var s in c.shells)Active(n.parts[s.indexPath],s.visible);}
        foreach(var p in c.farParts)Active(horizon.parts[p.indexPath],p.visible);
    }
    foreach(var v in f.vehicles){var n=nodes[v.id];Show(n,i);Contract.Set(n.root,v.world,true);foreach(var p in v.parts)Contract.Set(n.parts[p.indexPath],p.local);}
    return f;
 }
 Node ActorRoot(ActorPose a,int i){
    var n=nodes[a.binding];Show(n,i);Contract.Require(n.spec.rig==a.rig && a.bones.Length==n.bones.Length*16,"unmatched rig");
    Contract.Set(n.root,a.world,true);Contract.Set(n.skeleton,a.skeletonWorld,true);
    return n;
 }
 void EndFrame(int i){
    foreach(var n in temporal)if(n.seen!=i)Active(n.root,false);
 }
}
}
