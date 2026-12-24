// Private Android candidate: bake the already reviewed exact source glyph materials/meshes/atlases.
using System;
using System.Linq;
using System.IO;
using System.Collections.Generic;
using System.Security.Cryptography;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
namespace City050.Lab.Editor {
public sealed class PlayerLabelBake {
 readonly string folder,bundlePath;
 readonly SourceLabelAdapter.LabelBundle bundle;
 sealed class LayerReceipt {
   public string root,anchor,child,mesh,material,atlas;public int vertices,indices,priority;
   public Vector3 anchorPosition,anchorScale;public Quaternion anchorRotation;
 }
 readonly List<LayerReceipt> layers=new List<LayerReceipt>();
 readonly HashSet<string> roots=new HashSet<string>();
 readonly Dictionary<int,string> persisted=new Dictionary<int,string>();
 int labelCount,counter;
 static string SHA(string file){using(var h=SHA256.Create())using(var s=File.OpenRead(file))return BitConverter.ToString(h.ComputeHash(s)).Replace("-","").ToLowerInvariant();}
 static bool HashPattern(string s)=>s!=null&&System.Text.RegularExpressions.Regex.IsMatch(s,"^[a-f0-9]{64}$");
 static SourceLabelAdapter.LabelBundle ReadBundle(string file){
   var b=JsonUtility.FromJson<SourceLabelAdapter.LabelBundle>(File.ReadAllText(file));
   Contract.Require(b!=null&&b.schema=="citychronicle.labels/1"&&b.sourceControl==Contract.Control&&b.exactEngine&&b.structuralPass&&!b.calibrationOnly&&!b.fontMSDF&&b.engineHash!=null&&b.engineHash.StartsWith("ed1daf0bf")&&b.labels!=null&&b.labels.Length==17&&b.labels.Sum(l=>l.surfaces.Length)==33,"wrong exact source label bundle");
   Contract.Require(b.labels.Select(l=>l.id+"|"+l.path+"|"+l.gltfNode).Distinct().Count()==17,"duplicate source labels");
   return b;
 }
 static string AtlasName(SourceLabelAdapter.Surface s){
   Contract.Require(s.atlas!=null&&System.Text.RegularExpressions.Regex.IsMatch(s.atlas,@"^atlas/[a-f0-9]{64}\.png$"),"invalid exact label atlas path");
   return Path.GetFileNameWithoutExtension(s.atlas);
 }
 public static string VerifyReviewed(Dependency receipt,Bindings bindings,Dependency[] staged,Func<string,string> pathOf){
   Contract.Require(receipt!=null&&receipt.path!=null&&HashPattern(receipt.sha256),"missing reviewed exact label receipt");
   Contract.Require(bindings!=null&&bindings.dependencies!=null&&staged!=null,"missing reviewed dependencies");
   void Verify(string path,string sha){
     Contract.Require(bindings.dependencies.Count(d=>d.path==path&&d.sha256==sha)==1&&staged.Count(d=>d.path==path&&d.sha256==sha)==1&&SHA(pathOf(path))==sha,"label dependency not reviewed/staged: "+path);
   }
   Verify(receipt.path,receipt.sha256);string file=pathOf(receipt.path);
   var b=ReadBundle(file);
   var ids=new HashSet<string>(bindings.objects.Select(x=>x.id));
   Contract.Require(b.labels.All(l=>ids.Contains(l.id)),"missing bound original labels");
   var prefix=(Path.GetDirectoryName(receipt.path)??string.Empty).Replace('\\','/');
   foreach(var s in b.labels.SelectMany(l=>l.surfaces)){
     string sha=AtlasName(s);
     Verify(string.IsNullOrEmpty(prefix)?s.atlas:prefix+"/"+s.atlas,sha);
   }
   return file;
 }
 public PlayerLabelBake(string path,string bundleFile){
   folder=path+"/ExactSourceGlyphs";bundlePath=bundleFile;bundle=ReadBundle(bundleFile);
   Contract.Require(!AssetDatabase.IsValidFolder(folder),"glyph bake destination already exists");
   Contract.Require(!string.IsNullOrEmpty(AssetDatabase.CreateFolder(path,"ExactSourceGlyphs")),"cannot create glyph assets");
 }
 string Persist(UnityEngine.Object obj){
   Contract.Require(obj,"missing baked glyph resource");
   if(persisted.TryGetValue(obj.GetInstanceID(),out var existing))return existing;
   Contract.Require(!AssetDatabase.Contains(obj),"unexpected persistent or shared source glyph asset");
   string path=folder+"/glyph-"+(++counter).ToString("D4")+".asset";
   var originalName=obj.name;AssetDatabase.CreateAsset(obj,path);obj.name=originalName;EditorUtility.SetDirty(obj);
   Contract.Require(AssetDatabase.Contains(obj)&&EditorUtility.IsPersistent(obj),"resource not persistent");
   persisted.Add(obj.GetInstanceID(),path);return path;
 }
 static string IndexedPath(Transform root,Transform t){
   var values=new List<int>();for(;t!=root;t=t.parent){Contract.Require(t&&t.parent,"anchor outside original root");values.Add(t.GetSiblingIndex());}
   values.Reverse();return string.Join("/",values);
 }
 static Transform Resolve(Transform root,string path){
   if(path.Length==0)return root;
   foreach(string value in path.Split('/')){int i=int.Parse(value);Contract.Require(i>=0&&i<root.childCount,"saved source anchor path absent");root=root.GetChild(i);}
   return root;
 }
 static bool Glyph(Transform t)=>t.name=="ExactGlyphOutline"||t.name=="ExactGlyphFill";
 public void Attach(GameObject root,string objectId,string sidecar){
   Contract.Require(root&&root.name==objectId&&roots.Add(objectId),"duplicate/wrong imported root");
   var own=bundle.labels.Where(l=>l.id==objectId).ToArray();
   Contract.Require(!root.GetComponentsInChildren<Transform>(true).Any(Glyph),"label renderers already exist: "+objectId);
   var objects=new List<UnityEngine.Object>();int count=LabelPreviewAttach.Attach(root,sidecar,bundlePath,objects,out int labels);
   Contract.Require(labels==own.Length&&count==own.Sum(l=>l.surfaces.Length),"original label counts differ: "+objectId);labelCount+=labels;
   var transforms=root.GetComponentsInChildren<Transform>(true);
   var generated=transforms.Where(Glyph).ToArray();Contract.Require(generated.Length==count,"added glyph surface count differs");
   foreach(var label in own){
     var anchor=transforms.Single(x=>x.name==label.gltfNode);
     foreach(var s in label.surfaces){
       var t=Enumerable.Range(0,anchor.childCount).Select(i=>anchor.GetChild(i)).Single(x=>x.name==(s.outline?"ExactGlyphOutline":"ExactGlyphFill"));
       var m=t.GetComponent<MeshFilter>().sharedMesh;var r=t.GetComponent<MeshRenderer>();var mat=r.sharedMaterial;
       var atlas=mat.GetTexture("_BaseMap") as Texture2D;string atlasSha=AtlasName(s);
       Contract.Require(m.vertexCount==s.glyphQuads*4&&m.GetIndexCount(0)==s.glyphQuads*6&&r.sortingOrder==s.priority&&atlas&&atlas.name=="GodotGlyph_"+atlasSha&&atlas.width==s.width&&atlas.height==s.height,"source layer differs");
       // Persist raw generated Texture2D, then mesh, then material referencing it; no PNG reimport, no atlas substitution.
       var ap=Persist(atlas);var mp=Persist(m);var matp=Persist(mat);EditorUtility.SetDirty(mat);
       layers.Add(new LayerReceipt{root=objectId,anchor=IndexedPath(root.transform,anchor),child=t.name,mesh=mp,material=matp,atlas=ap,vertices=m.vertexCount,indices=(int)m.GetIndexCount(0),priority=s.priority,anchorPosition=anchor.localPosition,anchorRotation=anchor.localRotation,anchorScale=anchor.localScale});
     }
   }
 }
 public void RequireTotals(int n,int layerCount){Contract.Require(labelCount==n&&layers.Count==layerCount&&layers.Select(l=>l.root+"|"+l.anchor+"|"+l.child).Distinct().Count()==layerCount,"original source glyph coverage incomplete");}
 public void VerifyReopened(Scene scene){
   var all=scene.GetRootGameObjects().SelectMany(r=>r.GetComponentsInChildren<Transform>(true)).ToArray();
   Contract.Require(all.Count(Glyph)==layers.Count,"saved scene label count mismatch");
   foreach(var e in layers){
     var root=scene.GetRootGameObjects().Single(r=>r.name==e.root);
     var a=Resolve(root.transform,e.anchor);
     Contract.Require(a.localPosition==e.anchorPosition&&a.localRotation==e.anchorRotation&&a.localScale==e.anchorScale,"saved original label anchor drift");
     var t=Enumerable.Range(0,a.childCount).Select(i=>a.GetChild(i)).Single(x=>x.name==e.child);
     Contract.Require(t.localPosition==Vector3.zero&&t.localRotation==Quaternion.identity&&t.localScale==Vector3.one,"saved glyph local anchor drift");
     var m=t.GetComponent<MeshFilter>().sharedMesh;var r=t.GetComponent<MeshRenderer>();var mat=r.sharedMaterial;
     var tex=mat.GetTexture("_BaseMap");
     foreach(var kv in new[]{new KeyValuePair<UnityEngine.Object,string>(m,e.mesh),new KeyValuePair<UnityEngine.Object,string>(mat,e.material),new KeyValuePair<UnityEngine.Object,string>(tex,e.atlas)})
       Contract.Require(kv.Key&&AssetDatabase.Contains(kv.Key)&&EditorUtility.IsPersistent(kv.Key)&&AssetDatabase.GetAssetPath(kv.Key)==kv.Value,"lost serialized source glyph resource");
     Contract.Require(m.vertexCount==e.vertices&&m.GetIndexCount(0)==e.indices&&r.sortingOrder==e.priority,"saved glyph geometry/priority drift");
   }
 }
 public static void CheckTone(Scene scene,Camera eye,string rendererPath){
   Contract.Require(eye&&eye.allowHDR&&!eye.GetUniversalAdditionalCameraData().renderPostProcessing,"double/missing tone mapping: camera must use HDR and disable URP post processing");
   Contract.Require(!scene.GetRootGameObjects().SelectMany(r=>r.GetComponentsInChildren<Volume>(true)).Any(),"second VolumeProfile forbidden in replay scene");
   var renderer=AssetDatabase.LoadAssetAtPath<UniversalRendererData>(rendererPath);
   Contract.Require(renderer&&renderer.rendererFeatures.Count(x=>x is SourceFilmicFeature)==1&&renderer.rendererFeatures.OfType<SourceFilmicFeature>().All(x=>x.isActive&&x.material&&x.material.shader.name=="Hidden/City050/SourceFilmicRenderGraph"),"exact single source Filmic feature required");
 }
 // Test setup and scene serialization only. No render/Android APK or reviewed stage substitution.
 public static void Smoke(){
   LabBuild.SelfTest();
   string dir="Assets/LabImportProbe/PlayerLabelsSmokeV2";
   Contract.Require(!AssetDatabase.IsValidFolder(dir),"use fresh smoke output");
   string file=Environment.GetEnvironmentVariable("CITY050_LABEL_BUNDLE");
   Contract.Require(File.Exists(file)&&SHA(file)=="abf0a47ce9c8704ea9eba014d701e4903f505c43aaae9a48530be3b6fd078b5e","smoke requires previously verified private exact labels");
   var capture=Environment.GetEnvironmentVariable("CITY050_CAPTURE_DIR");
   AssetDatabase.CreateFolder("Assets/LabImportProbe","PlayerLabelsSmokeV2");
   var old=GraphicsSettings.defaultRenderPipeline;var oldQ=QualitySettings.GetQualityLevel();
   var pipes=new RenderPipelineAsset[QualitySettings.names.Length];var aa=new int[pipes.Length];
   for(int i=0;i<pipes.Length;i++){QualitySettings.SetQualityLevel(i,false);pipes[i]=QualitySettings.renderPipeline;aa[i]=QualitySettings.antiAliasing;}QualitySettings.SetQualityLevel(oldQ,false);
   try{
     LabBuild.Pipeline(dir,true);
     var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
     var eye=new GameObject("Smoke camera").AddComponent<Camera>();eye.enabled=false;eye.allowHDR=true;eye.GetUniversalAdditionalCameraData().renderPostProcessing=false;
     var b=new PlayerLabelBake(dir,file);
     var db=ReadBundle(file);var sample=db.labels;
     var binding=JsonUtility.FromJson<Bindings>(File.ReadAllText(Path.Combine(capture,"bindings.candidate.json")));
     Contract.Require(binding.sourceCommit==Contract.Control,"wrong raw input identity");
     foreach(string id in sample.Select(l=>l.id).Distinct()){
        var original=binding.objects.Single(o=>o.id==id);
        var src=Path.Combine(capture,original.path);var receipt=Path.Combine(capture,original.sidecar);
        Contract.Require(SHA(src)==original.sha256&&SHA(receipt)==original.sidecarSha256,"raw label input changed");
        var prefab=AssetDatabase.LoadAssetAtPath<GameObject>("Assets/LabImportProbe/"+Path.GetFileName(original.path));Contract.Require(prefab,"missing actual label-bearing prefab "+id);
        var go=(GameObject)PrefabUtility.InstantiatePrefab(prefab);go.name=id;b.Attach(go,id,receipt);
     }
     b.RequireTotals(sample.Length,sample.Sum(l=>l.surfaces.Length));
     var renderer=dir+"/Forward.asset";
     CheckTone(scene,eye,renderer);
     void MustReject(Action action){bool rejected=false;try{action();}catch(InvalidOperationException){rejected=true;}Contract.Require(rejected,"negative profile/label gate failed");}
     eye.GetUniversalAdditionalCameraData().renderPostProcessing=true;MustReject(()=>CheckTone(scene,eye,renderer));eye.GetUniversalAdditionalCameraData().renderPostProcessing=false;
     var second=new GameObject("Reject second Volume");second.AddComponent<Volume>();MustReject(()=>CheckTone(scene,eye,renderer));UnityEngine.Object.DestroyImmediate(second);
     MustReject(()=>VerifyReviewed(null,null,null,x=>x));
     string path=dir+"/GlyphSmoke.unity";Contract.Require(EditorSceneManager.SaveScene(scene,path),"smoke scene save failed");AssetDatabase.SaveAssets();
     var reopened=EditorSceneManager.OpenScene(path,OpenSceneMode.Single);b.VerifyReopened(reopened);
     CheckTone(reopened,reopened.GetRootGameObjects().SelectMany(r=>r.GetComponentsInChildren<Camera>(true)).Single(),renderer);
     Debug.Log("PASS private persistent source glyph smoke: "+sample.Length+" labels / "+sample.Sum(l=>l.surfaces.Length)+" layers; negative second tone/receipt gates passed. No render or build.");
   }finally{
     GraphicsSettings.defaultRenderPipeline=old;for(int i=0;i<pipes.Length;i++){QualitySettings.SetQualityLevel(i,false);QualitySettings.renderPipeline=pipes[i];QualitySettings.antiAliasing=aa[i];}QualitySettings.SetQualityLevel(oldQ,false);
   }
 }
}
}
