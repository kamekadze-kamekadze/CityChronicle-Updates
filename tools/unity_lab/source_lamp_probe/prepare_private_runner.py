from pathlib import Path
import sys,hashlib
p=Path(sys.argv[1]); src=p/'Assets/Lab/Editor/PlayLoopCandidate.cs'
if hashlib.sha256(src.read_text('utf-8-sig').encode()).hexdigest()!='968978201a6475c5e2c54f7c8222c8ac2007b59bf6f45694b9a57f3a1ce0d9ce':raise RuntimeError('Unreviewed PlayLoopCandidate source; stop')
s=src.read_text('utf-8-sig').replace('PlayLoopCandidate','AttenPlayLoop')
s=s.replace('public int frame,physicalW','public int mappedMaterials,enabledLampCount; public float sourceExponent; public bool exactLaw;public int frame,physicalW')
s=s.replace('expandedRestorationExact,allArmsStable','expandedRestorationExact,identityCloneMatchesOriginal,unlitChangedIfCafe,allArmsStable')
s=s.replace('Nonqualifying desktop normal-loop A/B/A; not performance or Android validation','Private isolated source radial attenuation, grouped normal PlayMode; not performance or Android validation')
s=s.replace('static string[] arms={"A1-expanded","B-source-groups","A2-expanded"};', '''
 static string[] arms={"A1-stock","C1-clone-off","B-source-radial","C2-clone-off","U-lamps-off","A2-stock"};
 static readonly Dictionary<Material,Material> copied=new Dictionary<Material,Material>(), baseline=new Dictionary<Material,Material>();
 static Shader sourceGraph,variant;static Light[] targetLights;static int enabledNow;
 static void CloneGltfOnly(GameObject root){
   foreach(var r in root.GetComponentsInChildren<Renderer>(true)){
      var ms=r.sharedMaterials;bool any=false;
      for(int i=0;i<ms.Length;i++){
        var m=ms[i];if(!m||m.shader.name!="Shader Graphs/glTF-pbrMetallicRoughness")continue;
        Contract.Require(sourceGraph==null||sourceGraph==m.shader,"ambiguous source PBR graph"); sourceGraph=m.shader;
        if(!copied.TryGetValue(m,out var clone)){clone=new Material(m);copied.Add(m,clone);}
        ms[i]=clone;any=true;
      }
      if(any)r.sharedMaterials=ms;
   }
 }
 static void PrepareRadial(){
    variant=AssetDatabase.LoadAssetAtPath<Shader>("Assets/LabImportProbe/AttenVariant/SourceLampVariant.shader");
    Contract.Require(sourceGraph&&variant&&variant.isSupported&&!ShaderUtil.ShaderHasError(variant),"source or generated PBR graph unavailable");
    foreach(var m in copied.Values)baseline[m]=new Material(m);
    // The regular group owns additional private instanced copies. Never modify imported shared assets.
    var field=typeof(SourceInstanceGroup).GetField("materials",System.Reflection.BindingFlags.NonPublic|System.Reflection.BindingFlags.Instance);
    foreach(var g in groups) foreach(var m in (Material[])field.GetValue(g))
       if(m&&m.shader==sourceGraph&&!baseline.ContainsKey(m)){Contract.Require(!EditorUtility.IsPersistent(m),"persistent group material");baseline[m]=new Material(m);}
    Contract.Require(baseline.Count>0&&baseline.Keys.All(m=>!EditorUtility.IsPersistent(m)),"no transient PBR materials");
    targetLights=UnityEngine.Object.FindObjectsByType<Light>(FindObjectsInactive.Exclude,FindObjectsSortMode.None).Where(l=>l.enabled&&l.type==LightType.Point).OrderBy(l=>l.name,StringComparer.Ordinal).ToArray();
    Contract.Require(targetLights.Length==f.lights.Length&&targetLights.Length==(selection=="first_cafe"?5:0),"unexpected source local lights");
    var pos=new Vector4[5];var decay=new Vector4[5];
    for(int i=0;i<targetLights.Length;i++){
      var l=targetLights[i];var q=f.lights[i];var xyz=l.transform.position;
      Contract.Require(l.name=="TraceLamp"+i&&!q.shadows&&l.shadows==LightShadows.None&&Mathf.Abs(l.range-q.range)<.00001f&&Mathf.Abs(q.attenuation-1.35f)<.00001f&&Mathf.Abs(l.intensity-q.energy)<.00001f&&q.type=="OmniLight3D","source lamp state changed");
      pos[i]=new Vector4(xyz.x,xyz.y,xyz.z,q.range);decay[i]=new Vector4(q.attenuation,0,0,0);
    }
    Shader.SetGlobalVectorArray("_CC050LampPosRange",pos);Shader.SetGlobalVectorArray("_CC050LampDecay",decay);
 }
 static void ApplyRadial(){
    bool useClone=arm>=1&&arm<=3;Shader desired=useClone?variant:sourceGraph;
    foreach(var kv in baseline){var m=kv.Key;var orig=kv.Value;
      if(m.shader!=desired){m.shader=desired;m.CopyPropertiesFromMaterial(orig);m.shaderKeywords=orig.shaderKeywords;m.enableInstancing=orig.enableInstancing;}
      Contract.Require(m.shader==desired&&m.enableInstancing==orig.enableInstancing&&m.renderQueue==orig.renderQueue,"candidate material state drift");
    }
    Shader.SetGlobalFloat("_CC050LampTest",arm==2?1f:0f);
    foreach(var l in targetLights)l.enabled=arm!=4;enabledNow=targetLights.Count(l=>l.enabled);
 }
''')
s=s.replace('LabelPreviewAttach.Attach(obj,','CloneGltfOnly(obj); LabelPreviewAttach.Attach(obj,')
s=s.replace('DynamicGI.UpdateEnvironment();arm=0;', 'PrepareRadial();DynamicGI.UpdateEnvironment();arm=0;')
s=s.replace('foreach(var g in groups)g.SetPlayLoopExpanded(arm!=1);','ApplyRadial();foreach(var g in groups)g.SetPlayLoopExpanded(false);').replace('g.CheckPlayLoopMatrices(arm!=1)','g.CheckPlayLoopMatrices(false)')
i=s.index('    if(arm==1)Contract.Require(');j=s.index('    Contract.Require(string.IsNullOrEmpty(SourceInstanceGroup.FatalReason)',i)
s=s[:i]+'''    Contract.Require(groups.All(g=>g.PlayLoopFrame==Time.frameCount&&g.PlayLoopDraws>0),"missing actual LateUpdate submission");
'''+s[j:]
s=s.replace('deadline=EditorApplication.timeSinceStartup+150','deadline=EditorApplication.timeSinceStartup+320')
s=s.replace('settled<4','settled<9').replace('settled==4','settled==9')
s=s.replace('captures.Add(new Snap{sourceHDRFormat','captures.Add(new Snap{mappedMaterials=baseline.Count,enabledLampCount=enabledNow,sourceExponent=targetLights.Length>0?f.lights[0].attenuation:0,exactLaw=arm==2,sourceHDRFormat')
s=s.replace('if(++arm<3)','if(++arm<arms.Length)').replace('Range(0,3)','Range(0,arms.Length)')
s=s.replace('bool restored=captures[0].sha256==captures[4].sha256;', '''bool restored=captures[0].sha256==captures[10].sha256&&captures[2].sha256==captures[6].sha256;
      bool identity=captures[0].sha256==captures[2].sha256;
      bool changed=(captures[0].sha256!=captures[8].sha256)==(targetLights.Length>0);''')
s=s.replace('completed=stable&&restored&&camera,','completed=stable&&restored&&camera&&identity&&changed,identityCloneMatchesOriginal=identity,unlitChangedIfCafe=changed,')
s=s.replace('Finish(stable&&restored&&camera?0:1)','Finish(stable&&restored&&camera&&identity&&changed?0:1)')
s=s.replace('SessionState.SetInt(ExitKey,code);','Shader.SetGlobalFloat("_CC050LampTest",0f);SessionState.SetInt(ExitKey,code);')
assert s.count('PrepareRadial();DynamicGI')==1 and 'SetPlayLoopExpanded(arm!=1)' not in s and 'B-source-radial' in s
(p/'Assets/LabImportProbe/AttenTools/Editor/AttenPlayLoop.cs').write_text(s,encoding='utf8',newline='\n')
