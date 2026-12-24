using System;
using System.Linq;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
namespace City050.Lab {
[Serializable] public class SourceGroupBinding {
 public string parentPath;public string[] instancePaths;public int layers,castsShadows;
 public float[] visibilityRange;public bool hasCustomData;
}
[Serializable] public class SourceNodeBinding {public string nodePath;public int layers,castsShadows;}
public sealed class SourceInstanceGroup : MonoBehaviour {
 // One source MultiMesh = one culling group; never merge different source groups/cells.
 public static string FatalReason {get;private set;}
 [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.SubsystemRegistration)]
 static void ResetFailure(){FatalReason=null;}
 const int MaxBatch=511;
 Transform[] sources; Mesh mesh;Material[] materials;Matrix4x4[][] matrices;bool receive;int layer;ShadowCastingMode shadow;
 public void Init(Transform root,Transform[] items,SourceGroupBinding spec){
    Contract.Require(SystemInfo.supportsInstancing && !spec.hasCustomData && spec.visibilityRange.All(v=>v==0),"custom instance/visibility mapping required");
    sources=items;layer=SourceLayer(spec.layers);shadow=(ShadowCastingMode)spec.castsShadows;
    Contract.Require(items.Length>0 && items.Distinct().Count()==items.Length,"duplicate/empty instance group");
    var expected=new List<MeshRenderer>();
    foreach(var child in items){var rs=child.GetComponentsInChildren<MeshRenderer>(true);
        Contract.Require(rs.Length==1 && rs[0].gameObject.activeSelf && rs[0].TryGetComponent<MeshFilter>(out _),"complex instance import; reviewed adapter required");
        var r=rs[0];var m=r.GetComponent<MeshFilter>().sharedMesh;
        if(expected.Count==0){mesh=m;materials=r.sharedMaterials;receive=r.receiveShadows;}
        Contract.Require(mesh && mesh==m && materials.Length==mesh.subMeshCount && materials.SequenceEqual(r.sharedMaterials) && receive==r.receiveShadows,"heterogeneous source group");
        expected.Add(r);
    }
    Contract.Require(materials.All(m=>m && m.renderQueue<=2500),"transparent instancing requires reviewed sort policy");
    var clones=new Material[materials.Length];for(int j=0;j<clones.Length;j++){
        clones[j]=new Material(materials[j]);clones[j].enableInstancing=true;
        Contract.Require(clones[j].enableInstancing,"instancing not supported by material");}
    materials=clones;
    #if UNITY_EDITOR
    playLoopRenderers=expected.ToArray();
    playLoopOriginalMaterials=playLoopRenderers.Select(r=>r.sharedMaterials).ToArray();
    #endif
    sources=expected.Select(r=>r.transform).ToArray();matrices=new Matrix4x4[(sources.Length+MaxBatch-1)/MaxBatch][];
    for(int b=0;b<matrices.Length;b++){matrices[b]=new Matrix4x4[Math.Min(MaxBatch,sources.Length-b*MaxBatch)];
        for(int i=0;i<matrices[b].Length;i++)matrices[b][i]=root.worldToLocalMatrix*sources[b*MaxBatch+i].localToWorldMatrix;}
    // Use original Unity instance transforms, audited against source setters before building. Source is rigid within this group.
    local=matrices.Select(a=>(Matrix4x4[])a.Clone()).ToArray();foreach(var r in expected)r.enabled=false;
 }
 Matrix4x4[][] local;Matrix4x4 last;bool ready;
 public static int SourceLayer(int mask){Contract.Require(mask>0 && (mask&(mask-1))==0,"multi-bit layer needs reviewed adapter");
    int i=0;while((mask>>i)!=1)i++;return i;}
 void LateUpdate(){
    if(FatalReason!=null)return;
    try{
      int draws=Submit();
      #if UNITY_EDITOR
      PlayLoopFrame=Time.frameCount;PlayLoopDraws=draws;
      #endif
    }catch(Exception ex){FatalReason="Instanced submission failed on "+gameObject.name+": "+ex;enabled=false;}
 }
 #if UNITY_EDITOR
 public int SourceInstanceCount => sources?.Length??0;
 MeshRenderer[] playLoopRenderers;
 Material[][] playLoopOriginalMaterials;
 public int PlayLoopFrame {get;private set;}=-1;
 public int PlayLoopDraws {get;private set;}
 public void SetPlayLoopExpanded(bool expanded){
    Contract.Require(Application.isPlaying && local!=null && playLoopRenderers.Length==SourceInstanceCount,"not a prepared PlayMode group");
    if(expanded)enabled=false;
    for(int i=0;i<playLoopRenderers.Length;i++){
       var r=playLoopRenderers[i];
       Contract.Require(r && r.gameObject.activeInHierarchy && r.sharedMaterials.SequenceEqual(playLoopOriginalMaterials[i]) &&
          r.GetComponent<MeshFilter>().sharedMesh==mesh && r.receiveShadows==receive,"instance material / mesh / receiver drift");
       // The source group is authoritative for both arms (the old expanded editor path did not copy these group settings).
       r.shadowCastingMode=shadow;r.gameObject.layer=layer;r.enabled=expanded;
    }
    PlayLoopFrame=-1;PlayLoopDraws=0;
    if(!expanded)enabled=true;
 }
 public void CheckPlayLoopMatrices(bool expanded){
    for(int b=0;b<local.Length;b++)for(int j=0;j<local[b].Length;j++){
       var r=playLoopRenderers[b*MaxBatch+j];
       var world=transform.localToWorldMatrix*local[b][j];
       var original=r.localToWorldMatrix;
       for(int i=0;i<16;i++) Contract.Require(Mathf.Abs(world[i]-original[i])<.0001f,"expanded / source matrix drift");
       Contract.Require(r.enabled==expanded && r.shadowCastingMode==shadow && r.gameObject.layer==layer,"instance visibility / shadow / layer drift");
    }
 }
 public string PlayLoopGeometryDigestLine(){
    var sb=new System.Text.StringBuilder();
    sb.Append(mesh.GetInstanceID()).Append('|').Append(shadow).Append('|').Append(receive).Append('|').Append(layer);
    foreach(var r in playLoopRenderers){foreach(var m in r.sharedMaterials)sb.Append('|').Append(m.GetInstanceID());
      for(int i=0;i<16;i++)sb.Append('|').Append(r.localToWorldMatrix[i].ToString("R",System.Globalization.CultureInfo.InvariantCulture));}
    return sb.ToString();
 }
 public int SubmitEditorPreview(Camera camera){Contract.Require(camera!=null&&isActiveAndEnabled,"unbound/inactive preview group");return Submit(camera);}
 #endif
 int Submit(Camera camera=null){
    if(local==null)return 0;int count=0;var world=transform.localToWorldMatrix;
    if(!ready||world!=last){for(int b=0;b<local.Length;b++)for(int j=0;j<local[b].Length;j++)matrices[b][j]=world*local[b][j];last=world;ready=true;}
    for(int j=0;j<materials.Length;j++){var args=new RenderParams(materials[j]){camera=camera,layer=layer,shadowCastingMode=shadow,receiveShadows=receive};
        foreach(var batch in matrices){Graphics.RenderMeshInstanced(args,mesh,j,batch);count++;}}return count;
 }
 void OnDestroy(){if(local!=null)foreach(var m in materials){if(Application.isPlaying)Destroy(m);else DestroyImmediate(m);}}
}
}
