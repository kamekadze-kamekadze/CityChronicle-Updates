// Editor-only visual candidate. Actual glyph mesh/atlas from verified Godot Label3D.
// Renderer shading/material settings remain unapproved until comparable screenshots.
using System;using System.Collections.Generic;using UnityEngine;using UnityEngine.Rendering;
namespace City050.Lab.Editor {
public static class LabelPreviewAttach {
 public static int Attach(GameObject imported,string sidecar,string bundle,List<UnityEngine.Object> owned,out int labels){
    var candidates=SourceLabelAdapter.Prepare(imported,sidecar,bundle);labels=candidates.Count;int count=0;
    foreach(var c in candidates)foreach(var layer in c.layers){
       var shader=Shader.Find(layer.shaded?"Universal Render Pipeline/Lit":"Universal Render Pipeline/Unlit");Contract.Require(shader!=null&&shader.isSupported,"label shader unavailable");
       var mat=new Material(shader){name="NativeLabelCandidate",renderQueue=(int)RenderQueue.Transparent+layer.sourcePriority};
       mat.SetOverrideTag("RenderType","Transparent");mat.SetColor("_BaseColor",layer.sourceGammaTint);mat.SetTexture("_BaseMap",layer.atlas);
       mat.SetFloat("_Surface",1);mat.SetFloat("_Blend",0);mat.SetFloat("_AlphaClip",0);mat.SetFloat("_ZWrite",0);mat.SetFloat("_Cull",0);
       mat.SetFloat("_SrcBlend",(int)BlendMode.SrcAlpha);mat.SetFloat("_DstBlend",(int)BlendMode.OneMinusSrcAlpha);
       if(mat.HasProperty("_SrcBlendAlpha"))mat.SetFloat("_SrcBlendAlpha",(int)BlendMode.One);
       if(mat.HasProperty("_DstBlendAlpha"))mat.SetFloat("_DstBlendAlpha",(int)BlendMode.OneMinusSrcAlpha);
       if(mat.HasProperty("_Metallic"))mat.SetFloat("_Metallic",0);if(mat.HasProperty("_Smoothness"))mat.SetFloat("_Smoothness",0);
       mat.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");mat.DisableKeyword("_ALPHATEST_ON");mat.DisableKeyword("_ALPHAPREMULTIPLY_ON");mat.DisableKeyword("_ALPHAMODULATE_ON");
       var go=new GameObject(layer.outline?"ExactGlyphOutline":"ExactGlyphFill");go.transform.SetParent(c.anchor,false);go.layer=c.anchor.gameObject.layer;
       var filter=go.AddComponent<MeshFilter>();filter.sharedMesh=layer.mesh;var renderer=go.AddComponent<MeshRenderer>();
       renderer.sharedMaterial=mat;renderer.shadowCastingMode=ShadowCastingMode.Off;renderer.receiveShadows=layer.shaded;renderer.sortingOrder=layer.sourcePriority;
       owned.Add(mat);owned.Add(layer.mesh);owned.Add(layer.atlas);count++;
    }
    return count;
 }
}
}
