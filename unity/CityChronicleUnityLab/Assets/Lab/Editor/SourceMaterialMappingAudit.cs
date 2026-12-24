using System;using System.IO;using System.Linq;using System.Collections.Generic;using UnityEditor;using UnityEngine;
namespace City050.Lab.Editor {
public static class SourceMaterialMappingAudit {
 [Serializable] class Definition{public int id,shadingMode;public string name;public float[] baseColor;public float metallic,roughness;public bool normalEnabled;}
 [Serializable] class Receipt{public Definition[] materials;public SourceMeshAdapter.SourceNode[] nodes;}
 [Serializable] class Result{public string sourceId,objectPath,status;public int surfaces,valuesPassed,unresolved;public string[] examples;}
 [Serializable] class Report{public string scope="source material slot/property matching only; does not test shader output, photometry or textures";public Result[] results;}
 static bool Eq(float a,float b)=>Mathf.Abs(a-b)<0.00002f;
 public static void Run(){
   LabBuild.SelfTest();string root=Environment.GetEnvironmentVariable("CITY050_CAPTURE_DIR");Contract.Require(!string.IsNullOrEmpty(root),"capture directory required");
   var bindings=JsonUtility.FromJson<Bindings>(File.ReadAllText(Path.Combine(root,"bindings.candidate.json")));
   var all=new List<Result>();
   foreach(var asset in bindings.objects){
     var prefab=AssetDatabase.LoadAssetAtPath<GameObject>("Assets/LabImportProbe/"+Path.GetFileName(asset.path));Contract.Require(prefab!=null,"run raw import audit first");
     var receipt=JsonUtility.FromJson<Receipt>(File.ReadAllText(Path.Combine(root,asset.sidecar)));var byId=receipt.materials.ToDictionary(m=>m.id);
     var names=prefab.GetComponentsInChildren<Transform>(true).ToLookup(t=>t.name);
     var errors=new List<string>();var r=new Result{sourceId=asset.id,objectPath=asset.path};
     foreach(var node in receipt.nodes.SelectMany(n=>new[]{n}.Concat(n.instances??Array.Empty<SourceMeshAdapter.SourceNode>()))){
       if(node.surfaceMaterials==null||node.surfaceMaterials.Length==0)continue;
       var ts=names[node.gltfNode].ToArray();
       if(ts.Length!=1){errors.Add(node.gltfNode+": missing node");continue;}
       var rend=ts[0].GetComponent<Renderer>();
       if(!rend||rend.sharedMaterials.Length!=node.surfaceMaterials.Length){errors.Add(node.gltfNode+": material-slot mismatch");continue;}
       for(int i=0;i<node.surfaceMaterials.Length;i++){
          r.surfaces++;var def=byId[node.surfaceMaterials[i]];var mat=rend.sharedMaterials[i];
          if(def.baseColor==null||def.baseColor.Length!=4||!mat||!mat.HasProperty("baseColorFactor")||!mat.HasProperty("metallicFactor")||!mat.HasProperty("roughnessFactor")){errors.Add(node.gltfNode+":"+i+": nonstandard/custom material requires separate audit");continue;}
          Color c=mat.GetColor("baseColorFactor");
          if(!Eq(c.r,def.baseColor[0])||!Eq(c.g,def.baseColor[1])||!Eq(c.b,def.baseColor[2])||!Eq(c.a,def.baseColor[3])||!Eq(mat.GetFloat("metallicFactor"),def.metallic)||!Eq(mat.GetFloat("roughnessFactor"),def.roughness)){
             errors.Add(node.gltfNode+":"+i+" expected "+def.name+"; imported "+mat.name+"; factors differ");continue;
          }
          r.valuesPassed++;
       }
     }
     r.unresolved=errors.Count;r.examples=errors.Take(30).ToArray();r.status=errors.Count==0?"slot-scalars-match":"unresolved";
     all.Add(r);File.WriteAllText("import-audit-material-slots.json",JsonUtility.ToJson(new Report{results=all.ToArray()},true));EditorUtility.UnloadUnusedAssetsImmediate(false);
   }
 }
}
}
