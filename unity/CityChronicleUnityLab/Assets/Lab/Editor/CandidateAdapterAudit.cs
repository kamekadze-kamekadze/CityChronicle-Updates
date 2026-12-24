using System;using System.IO;using System.Linq;using System.Collections.Generic;using UnityEditor;using UnityEngine;
namespace City050.Lab.Editor {
public static class CandidateAdapterAudit {
 [Serializable] class Report {public string scope="candidate adapter audit, NOT accepted";public SourceMeshAdapter.Evidence[] meshes;public string[] shaderErrors;}
 public static void Run(){
    LabBuild.SelfTest();
    var report=new Report();var errors=new List<string>();
    foreach(var file in new[]{"ReplayWater.shader","ReplaySky.shader"}){
      var path="Assets/Lab/Shaders/"+file;AssetDatabase.ImportAsset(path,ImportAssetOptions.ForceSynchronousImport|ImportAssetOptions.ForceUpdate);
      var sh=AssetDatabase.LoadAssetAtPath<Shader>(path);
      if(sh==null){errors.Add("missing shader "+file);continue;}
      foreach(var m in ShaderUtil.GetShaderMessages(sh))if(m.severity.ToString()=="Error")errors.Add(file+": "+m.message);
    }
    string root=Environment.GetEnvironmentVariable("CITY050_CAPTURE_DIR");Contract.Require(!string.IsNullOrEmpty(root),"missing capture path");
    var b=JsonUtility.FromJson<Bindings>(File.ReadAllText(Path.Combine(root,"bindings.candidate.json")));
    var meshes=new List<SourceMeshAdapter.Evidence>();
    foreach(var a in b.objects){
      var go=AssetDatabase.LoadAssetAtPath<GameObject>("Assets/LabImportProbe/"+Path.GetFileName(a.path));Contract.Require(go!=null,"import audit prerequisite");
      var plans=SourceMeshAdapter.Prepare(go,Path.Combine(root,a.sidecar),root);
      meshes.AddRange(plans.Values.Select(v=>v.evidence));report.meshes=meshes.ToArray();report.shaderErrors=errors.ToArray();
      File.WriteAllText("import-audit-adapters.json",JsonUtility.ToJson(report,true));EditorUtility.UnloadUnusedAssetsImmediate(false);
    }
    Debug.Log("Candidate adapter structural report only; mesh mappings="+meshes.Count+" shader importer errors="+errors.Count);
 }
}
}
