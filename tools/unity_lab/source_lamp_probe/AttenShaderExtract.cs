using System;
using System.IO;
using System.Linq;
using System.Reflection;
using UnityEditor;
using UnityEngine;
namespace City050.Lab.Editor {
public static class AttenShaderExtract {
 public static void Run() {
  if(!Application.isBatchMode) throw new Exception("private batch mode only");
  const string folder="Assets/LabImportProbe/AttenVariant";
  string graph="Packages/com.unity.cloud.gltfast/Runtime/Shader/glTF-pbrMetallicRoughness.shadergraph";
  string local=folder+"/AttenGraphSource.shadergraph";
  Directory.CreateDirectory(folder);
  if(!File.Exists(local)&&!AssetDatabase.CopyAsset(graph,local))throw new Exception("unable to copy specific source ShaderGraph");
  AssetDatabase.ImportAsset(local,ImportAssetOptions.ForceSynchronousImport);
  var importer=AssetImporter.GetAtPath(local);
  var m=importer.GetType().GetMethods(BindingFlags.Static|BindingFlags.NonPublic).Single(x=>x.Name=="GetShaderText"&&x.GetParameters().Length==4);
  var args=new object[]{local,null,null,null};string code=(string)m.Invoke(null,args);
  if(code.Length<10000||!code.Contains("UniversalForward")||code.Contains("Hidden/GraphErrorShader2"))throw new Exception("no URP graph");
  File.WriteAllText(folder+"/graph.generated.txt",code);
  Debug.Log("CITY050_ATTEN_GRAPH_OK chars="+code.Length);
 }
}
}
