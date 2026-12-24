using System;using System.Linq;using System.IO;using System.Collections.Generic;using System.Security.Cryptography;
using UnityEditor;using UnityEngine;using UnityEngine.Rendering;
namespace City050.Lab.Editor {
public static class LabImportAudit {
 const string Out="Assets/LabImportProbe";
 [Serializable] class Receipt{public string rootId,sourceCommit;public int sourceTriangleInstances;}
 [Serializable] class Item{public string id,role,status;public long expectedTriangles,actualTriangles;public int rendererCount,skinnedCount,materials,missingMaterials,missingBindingPaths;public string[] missingPaths,shaders;}
 [Serializable] class Audit{public string schema="city050-unity-import-audit-v1",scope="GLB importer structural audit; not visual parity or rendering benchmark",unity=Application.unityVersion;public Item[] objects;}
 static string Sha(string p){using(var s=File.OpenRead(p))using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(s)).Replace("-","").ToLowerInvariant();}
 static Transform Resolve(Transform root,string p,ILookup<string,Transform> names){
   if(p==".")return root;
   if(p.StartsWith("@name:")||p.StartsWith("@parent:")){bool parent=p.StartsWith("@parent:");var a=names[p.Substring(parent?8:6)].ToArray();return a.Length==1?(parent?a[0].parent:a[0]):null;}
   return root.Find(p);
 }
 public static void Run(){RunInternal();}
 public static void RunUrp(){
    LabBuild.SelfTest(); string path=Out+"/Pipeline-"+(Environment.GetEnvironmentVariable("CITY050_IMPORT_MODE")??"sample"); Directory.CreateDirectory(path); AssetDatabase.Refresh(); Contract.Require(!File.Exists(path+"/Extreme.asset"),"use fresh profile audit directory");
    var original=GraphicsSettings.defaultRenderPipeline; int current=QualitySettings.GetQualityLevel(); var rps=new RenderPipelineAsset[QualitySettings.names.Length]; var aa=new int[rps.Length];
    for(int i=0;i<rps.Length;i++){QualitySettings.SetQualityLevel(i,false);rps[i]=QualitySettings.renderPipeline;aa[i]=QualitySettings.antiAliasing;} QualitySettings.SetQualityLevel(current,false);
    try{var p=LabBuild.Pipeline(path);Contract.Require(GraphicsSettings.currentRenderPipeline==p,"URP not selected");RunInternal(true); }
    finally{GraphicsSettings.defaultRenderPipeline=original;for(int i=0;i<rps.Length;i++){QualitySettings.SetQualityLevel(i,false);QualitySettings.renderPipeline=rps[i];QualitySettings.antiAliasing=aa[i];}QualitySettings.SetQualityLevel(current,false);AssetDatabase.SaveAssets();}
 }
 static void RunInternal(bool urp=false){
   LabBuild.SelfTest();
   string capture=Environment.GetEnvironmentVariable("CITY050_CAPTURE_DIR");
   Contract.Require(!string.IsNullOrEmpty(capture),"missing capture directory");
   string root=Path.GetFullPath(capture).TrimEnd(Path.DirectorySeparatorChar)+Path.DirectorySeparatorChar;
   string Safe(string rel){string x=Path.GetFullPath(Path.Combine(root,rel));Contract.Require(x.StartsWith(root,StringComparison.OrdinalIgnoreCase),"path escape");return x;}
   var b=JsonUtility.FromJson<Bindings>(File.ReadAllText(Safe("bindings.candidate.json")));
   Contract.Require(b.sourceCommit==Contract.Control&&b.scope=="render-only","invalid capture");
   var all=b.objects;string mode=Environment.GetEnvironmentVariable("CITY050_IMPORT_MODE")??"sample";
   if(mode=="sample"){
     all=b.objects.GroupBy(a=>a.role).Select(g=>g.OrderByDescending(x=>x.instanceGroups?.Length??0).First()).Concat(b.objects.Where(a=>a.role=="vehicle")).Distinct().ToArray();
   }else Contract.Require(mode=="all","unknown audit mode");
   Directory.CreateDirectory(Out);var audit=new Audit();var rows=new List<Item>();
   string report="import-audit-"+(urp?"urp-":"")+mode+".json";
   foreach(var item in all){
     var row=new Item{id=item.id,role=item.role,status="pending"};
     try{
       string glb=Safe(item.path),sidecar=Safe(item.sidecar);
       Contract.Require(Sha(glb)==item.sha256&&Sha(sidecar)==item.sidecarSha256,"source digest mismatch");
       var rec=JsonUtility.FromJson<Receipt>(File.ReadAllText(sidecar));Contract.Require(rec.rootId==item.id&&rec.sourceCommit==Contract.Control,"receipt identity mismatch");
       row.expectedTriangles=rec.sourceTriangleInstances;
       string dest=Out+"/"+Path.GetFileName(glb);
       if(File.Exists(dest))Contract.Require(Sha(dest)==item.sha256,"existing import changed");else File.Copy(glb,dest);
       AssetDatabase.ImportAsset(dest,ImportAssetOptions.ForceSynchronousImport|(urp?ImportAssetOptions.ForceUpdate:0));
       var go=AssetDatabase.LoadAssetAtPath<GameObject>(dest);Contract.Require(go!=null,"glTFast did not produce a prefab");
       var transforms=go.GetComponentsInChildren<Transform>(true).ToLookup(x=>x.name);
       var paths=new List<string>();
       if(item.parts!=null)paths.AddRange(item.parts.Select(x=>x.nodePath));
       if(item.bonePaths!=null)paths.AddRange(item.bonePaths);
       if(!string.IsNullOrEmpty(item.skeletonPath))paths.Add(item.skeletonPath);
       if(item.initiallyHidden!=null)paths.AddRange(item.initiallyHidden);
       if(item.rendererSettings!=null)paths.AddRange(item.rendererSettings.Select(x=>x.nodePath));
       if(item.instanceGroups!=null)foreach(var group in item.instanceGroups){paths.Add(group.parentPath);paths.AddRange(group.instancePaths);}
       row.missingPaths=paths.Distinct().Where(x=>Resolve(go.transform,x,transforms)==null).ToArray();row.missingBindingPaths=row.missingPaths.Length;
       var rend=go.GetComponentsInChildren<Renderer>(true);row.rendererCount=rend.Length;
       foreach(var r in rend){
          Mesh m=null;if(r is SkinnedMeshRenderer skin){m=skin.sharedMesh;row.skinnedCount++;}
          else if(r.TryGetComponent<MeshFilter>(out var f))m=f.sharedMesh;
          if(m!=null)for(int i=0;i<m.subMeshCount;i++)if(m.GetTopology(i)==MeshTopology.Triangles)row.actualTriangles+=m.GetIndexCount(i)/3;
          row.materials+=r.sharedMaterials.Length;row.missingMaterials+=r.sharedMaterials.Count(x=>x==null||x.shader==null||x.shader.name=="Hidden/InternalErrorShader");
       }
       row.shaders=rend.SelectMany(x=>x.sharedMaterials).Where(m=>m!=null&&m.shader!=null).Select(m=>m.shader.name).Distinct().OrderBy(x=>x).ToArray(); if(urp && row.shaders.Any(x=>!(x.StartsWith("Universal Render Pipeline/")||x.StartsWith("Shader Graphs/")||x.StartsWith("glTF/"))))row.missingMaterials++;
       row.status=row.missingBindingPaths==0&&row.actualTriangles>=row.expectedTriangles&&row.missingMaterials==0?"raw-structure-ok":"mapping-required";
     }catch(Exception ex){row.status="import-failed: "+ex.Message;}
     rows.Add(row);audit.objects=rows.ToArray();File.WriteAllText(report,JsonUtility.ToJson(audit,true));Debug.Log("City050 import "+row.id+": "+row.status);
     EditorUtility.UnloadUnusedAssetsImmediate(false);
   }
   Debug.Log("City050 import audit complete: "+rows.Count+" records, not visually accepted");
 }
}
}
