using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
namespace City050.Lab.Editor {
// Only annotate the transient scene copied into the Android build. Keep source scenes intact.
public sealed class VegetationBake : UnityEditor.Build.IProcessSceneWithReport {
 [Serializable] class Receipt {public string rootId;public Node[] nodes;}
 [Serializable] class Node {public string gltfNode,instanceSource;}
 public int callbackOrder=>0;
 public void OnProcessScene(Scene scene,BuildReport report){
  if(report==null||scene.path!=SharedTexturePlayer.ScenePath)return;
  var world=scene.GetRootGameObjects().SelectMany(g=>g.GetComponentsInChildren<ReplayWorld>(true)).Single();
  var bindings=JsonUtility.FromJson<Bindings>(world.bindingsJson.text);
  var keys=new List<string>();
  world.vegetationKeys=Array.Empty<string>();
  foreach(var obj in bindings.objects){
   if(obj.instanceGroups==null||obj.instanceGroups.Length==0)continue;
   string path=Path.Combine("../../../capture/District050-RenderReplay",obj.sidecar);
   if(!File.Exists(path)){
    Debug.LogWarning("No source receipts. Vegetation trial unavailable.");
    return;
   }
   byte[] bytes=File.ReadAllBytes(path);
   using(var sha=System.Security.Cryptography.SHA256.Create()){
    if(BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","").ToLowerInvariant()!=obj.sidecarSha256)
      throw new InvalidDataException("Unexpected group receipt "+obj.id);
   }
   var receipt=JsonUtility.FromJson<Receipt>(System.Text.Encoding.UTF8.GetString(bytes));
   if(receipt.rootId!=obj.id)throw new InvalidDataException("Group root mismatch");
   foreach(var group in obj.instanceGroups){
    var node=receipt.nodes.Single(n=>"@name:"+n.gltfNode==group.parentPath);
    if(node.instanceSource=="flora_transforms_050")keys.Add(obj.id+"|"+group.parentPath);
    else if(node.instanceSource!="cottage_shell_setter")throw new InvalidDataException("Unknown instance source "+obj.id);
   }
  }
  world.vegetationKeys=keys.ToArray();
  Debug.Log("ALPHA2_VEGETATION_GROUPS "+keys.Count);
 }
}
public static class SharedTexturePlayer {
 [Serializable] class Row {public string file,name,sha;public int width,height;}
 [Serializable] class Index {public Row[] rows;}
 const string Folder="Assets/LabImportProbe/Playable/SharedMaterials";
 public const string ScenePath="Assets/LabImportProbe/Playable/PackedDistrict.unity";
 static void Req(bool a,string m){if(!a)throw new InvalidDataException(m);}
 static void Make(){
  var scene=EditorSceneManager.OpenScene(FirstPlayableBuild.ScenePath,OpenSceneMode.Single);var roots=scene.GetRootGameObjects();
  var world=roots.SelectMany(x=>x.GetComponentsInChildren<ReplayWorld>(true)).Single();
  Req(world.instances.Length==158&&world.GetComponent<InteractiveDistrict>()&&world.GetComponent<PlayableDiagnostics>(),"Wrong playable scene");
  var rows=JsonUtility.FromJson<Index>(File.ReadAllText("Assets/LabImportProbe/FirstPlayableInputs/image-index.json")).rows;
  Req(rows.Length==1245&&rows.Select(x=>x.sha).Distinct().Count()==33,"Image index coverage changed");
  var lookup=rows.GroupBy(x=>x.file+"|"+x.name).ToDictionary(g=>g.Key,g=>{Req(g.Select(x=>x.sha).Distinct().Count()==1,"Ambiguous input SHA");return g.First();});
  Req(!AssetDatabase.IsValidFolder(Folder),"use completed shared scene or a clean generated pass");AssetDatabase.CreateFolder("Assets/LabImportProbe/Playable","SharedMaterials");
  var library=new Dictionary<string,Texture>();var map=new Dictionary<Material,Material>(); var keys=new Dictionary<int,string>();
  int changed=0,checkedReferences=0,unmatched=0;
  foreach(var obj in world.instances){
    if(PrefabUtility.IsPartOfPrefabInstance(obj))PrefabUtility.UnpackPrefabInstance(obj,PrefabUnpackMode.Completely,InteractionMode.AutomatedAction);
    foreach(var rr in obj.GetComponentsInChildren<Renderer>(true)){
      var mats=rr.sharedMaterials;bool modified=false;
      for(int i=0;i<mats.Length;i++){
        var orig=mats[i];Req(orig!=null,"missing original material");
        if(map.TryGetValue(orig,out var cached)){if(orig!=cached){mats[i]=cached;modified=true;}continue;}
        Material clone=null;
        foreach(string prop in orig.GetTexturePropertyNames()){
          var t=orig.GetTexture(prop);if(!t)continue;
          var asset=AssetDatabase.GetAssetPath(t);if(!asset.EndsWith(".glb",StringComparison.OrdinalIgnoreCase))continue;
          var name=t.name;var extra=name.LastIndexOf("_sampler",StringComparison.Ordinal);if(extra>=0 && int.TryParse(name.Substring(extra+8),out _))name=name.Substring(0,extra);
          if(!lookup.TryGetValue(Path.GetFileName(asset)+"|"+name,out var row)){unmatched++;continue;}
          Req(t.width==row.width&&t.height==row.height,"Texture source size changed: "+name);
          var key=string.Join("|",row.sha,t.width,t.height,t.dimension,t.graphicsFormat,t.mipmapCount,t.wrapModeU,t.wrapModeV,t.wrapModeW,t.filterMode,t.anisoLevel,t.mipMapBias.ToString("R",System.Globalization.CultureInfo.InvariantCulture));
          int tid=t.GetInstanceID();if(keys.TryGetValue(tid,out string old))Req(key==old,"Ambiguous texture mapping");else keys.Add(tid,key);checkedReferences++;
          if(!library.TryGetValue(key,out var canonical)){library[key]=t;continue;}
          if(canonical==t)continue;
          if(!clone)clone=new Material(orig){name=orig.name};clone.SetTexture(prop,canonical);changed++;
        }
        if(clone){AssetDatabase.CreateAsset(clone,Folder+"/material-"+map.Count.ToString("D4")+".mat");map[orig]=clone;mats[i]=clone;modified=true;}
        else map[orig]=orig;
      }
      if(modified)rr.sharedMaterials=mats;
    }
  }
  Req(library.Count>0&&changed>500,"Not enough duplicate texture references resolved");
  Debug.Log("FIRST_PLAYABLE_TEXTURES textureAssets="+keys.Count+" canonicalNativeVariants="+library.Count+" texRefs="+checkedReferences+" rewired="+changed+" unmatchedUntouched="+unmatched+" sourceImages=33 originalRoots="+world.instances.Length);
  Req(EditorSceneManager.SaveScene(scene,ScenePath,true),"Shared scene save failed");AssetDatabase.SaveAssets();
 }
 public static void Build(){
  FirstPlayableBuild.Settings();if(!File.Exists(ScenePath))Make();
  var scene=EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);var w=scene.GetRootGameObjects().SelectMany(g=>g.GetComponentsInChildren<ReplayWorld>(true)).Single();
  Req(w.instances.Length==158&&w.instances.All(o=>o)&&w.GetComponent<PlayableDiagnostics>()&&w.GetComponent<InteractiveDistrict>()&&w.instances.SelectMany(o=>o.GetComponentsInChildren<SkinnedMeshRenderer>(true)).Count()>100,"Optimized scene root/rig/controls mismatch");
  EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);EditorUtility.UnloadUnusedAssetsImmediate();Directory.CreateDirectory("Builds");
  EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene(ScenePath,true)};
  var result=BuildPipeline.BuildPlayer(new BuildPlayerOptions{scenes=new[]{ScenePath},locationPathName="Builds/CityChronicle-Unity-Alpha2.apk",target=BuildTarget.Android,options=BuildOptions.StrictMode|BuildOptions.CompressWithLz4HC});
  Debug.Log("FIRST_PLAYABLE_SHARED_BUILD "+result.summary.result+" errors="+result.summary.totalErrors+" bytes="+result.summary.totalSize);Req(result.summary.result==BuildResult.Succeeded,"Android build failed: "+result.summary.result);
 }
}}

