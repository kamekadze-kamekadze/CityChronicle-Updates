using System;using System.Linq;using System.IO;using System.Collections.Generic;using UnityEditor;using UnityEngine;using UnityEngine.Rendering;
namespace City050.Lab.Editor {
public static class MaterialImportAudit {
 [Serializable] class Row{public string file,node,name,shader;public string[] properties;}
 public static void Run(){
    LabBuild.SelfTest();var rows=new List<Row>();
    foreach(string fn in new[]{"cafe.glb","horizon.glb","cell_1_2_lod0.glb","bus.glb"}){
      var prefab=AssetDatabase.LoadAssetAtPath<GameObject>("Assets/LabImportProbe/"+fn);Contract.Require(prefab!=null,"import prerequisite");
      foreach(var rr in prefab.GetComponentsInChildren<Renderer>(true))foreach(var m in rr.sharedMaterials){
       if(m==null||m.shader==null)continue;var values=new List<string>();
       if(rows.Any(r=>r.file==fn&&r.name==m.name))continue;
       for(int i=0;i<m.shader.GetPropertyCount();i++){
          string p=m.shader.GetPropertyName(i);var type=m.shader.GetPropertyType(i);string val="";
          switch(type){case ShaderPropertyType.Color: val=m.GetColor(p).ToString("F6");break;case ShaderPropertyType.Vector:val=m.GetVector(p).ToString("F6");break;
             case ShaderPropertyType.Texture:var t=m.GetTexture(p);val=t? t.name+" ("+t.width+"x"+t.height+")":"NULL";break;
             default:val=m.GetFloat(p).ToString(System.Globalization.CultureInfo.InvariantCulture);break;}
          values.Add(p+"="+val);
       }
       rows.Add(new Row{file=fn,node=rr.name,name=m.name,shader=m.shader.name,properties=values.ToArray()});
      }
    }
    File.WriteAllText("import-audit-materials.json",JsonUtility.ToJson(new Wrapper{rows=rows.ToArray()},true));
 }
 [Serializable] class Wrapper{public Row[] rows;}
}
}
