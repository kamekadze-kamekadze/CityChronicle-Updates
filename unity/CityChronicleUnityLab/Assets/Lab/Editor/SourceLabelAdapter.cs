// Geometry-only reconstruction of Godot Label3D glyph surfaces from exact pinned-engine receipts.
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Security.Cryptography;
using UnityEngine;

namespace City050.Lab.Editor
{
 public static class SourceLabelAdapter
 {
    [Serializable] public sealed class LabelBundle
    {
        public string schema, sourceControl, engine, engineHash, font, fontSha256, fontLicense;
        public bool exactEngine, structuralPass, calibrationOnly, rendererParity, fontMipmaps, fontMSDF;
        public Label[] labels;
    }
    [Serializable] public sealed class Label
    {
        public string id,path,gltfNode,text;
        public int fontSize,outlineSize,renderPriority,outlineRenderPriority,alignment,verticalAlignment,billboard,alphaCut,textureFilter,castShadow;
        public float pixelSize;
        public bool shaded,doubleSided,fixedSize,noDepthTest;
        public float[] fillColor,outlineColor;
        public Surface[] surfaces;
    }
    [Serializable] public sealed class Surface
    {
        public float[] vertices,normals,uv,sourceTint,sourceVertexColor;
        public int[] triangles;
        public string atlas;
        public int width,height,priority,glyphQuads;
        public bool outline;
    }
    [Serializable] public sealed class SourceReceipt
    {
        public string rootId,sourceCommit,control;
        public SourceNode[] nodes;
    }
    [Serializable] public sealed class SourceNode
    {
        public string path,gltfNode;
        public SourceLabel label;
    }
    [Serializable] public sealed class SourceLabel
    {
        public string text;
        public int alignment,verticalAlignment,fontSize,outline;
        public float pixelSize;
        public bool shaded,doubleSided;
        public float[] color;
    }
    public sealed class Candidate
    {
        public Transform anchor;
        public Label label;
        public List<Layer> layers = new List<Layer>();
        public bool rendererParity = false;
    }
    public sealed class Layer
    {
        public Mesh mesh;
        public Texture2D atlas;
        public Color sourceGammaTint,sourceVertexGamma;
        public int sourcePriority;
        public bool outline,shaded,doubleSided;
        // Create a renderer/material only after explicit caller review; no automatic scene activation.
        // Source blend normal alpha (depth test on, writes off); priority -1 outline, 0 fill.
        // Use an explicit alpha color/shading adapter; do not embed new font or invent glyphs.
    }
    static void Require(bool p,string message){if(!p)throw new InvalidDataException(message);}
    static string Hash(byte[] b)
    {
        using(var sha=SHA256.Create())return BitConverter.ToString(sha.ComputeHash(b)).Replace("-","").ToLowerInvariant();
    }
    static bool Finite(float x)=>!float.IsNaN(x)&&!float.IsInfinity(x);
    static Color Colour(float[] c)
    {
        Require(c!=null&&c.Length==4&&c.All(Finite),"Invalid glyph tint");
        return new Color(c[0],c[1],c[2],c[3]);
    }
    static bool ColourSame(float[] a,float[] b)
    {
        return a!=null&&b!=null&&a.Length==4&&b.Length==4&&a.Zip(b,(x,y)=>Mathf.Abs(x-y)<1.5f/255).All(x=>x);
    }
    static Texture2D ReadAtlas(string root,Surface s,bool mipmaps,Dictionary<string,Texture2D> cache)
    {
        if(cache.TryGetValue(s.atlas,out var exists))
        {
            Require(exists.width==s.width&&exists.height==s.height,"Shared atlas dimensions differ");
            return exists;
        }
        Require(!string.IsNullOrEmpty(s.atlas)&&s.atlas.StartsWith("atlas/",StringComparison.Ordinal),"Invalid atlas name");
        string full=Path.GetFullPath(Path.Combine(root,s.atlas));
        string prefix=Path.GetFullPath(Path.Combine(root,"atlas"))+Path.DirectorySeparatorChar;
        Require(full.StartsWith(prefix,StringComparison.OrdinalIgnoreCase)&&Path.GetExtension(full)==".png","Atlas path rejected");
        byte[] raw=File.ReadAllBytes(full);
        Require(Hash(raw)==Path.GetFileNameWithoutExtension(full),"Glyph atlas hash mismatch");
        // Actual gray-antialias alpha PNG, not a replacement font. Alpha sampled linearly.
        var tex=new Texture2D(2,2,TextureFormat.RGBA32,mipmaps,true){name="GodotGlyph_"+Path.GetFileNameWithoutExtension(full),filterMode=FilterMode.Bilinear,wrapMode=TextureWrapMode.Clamp};
        Require(ImageConversion.LoadImage(tex,raw,false)&&tex.width==s.width&&tex.height==s.height,"Glyph atlas dimensions/import mismatch");
        var px=tex.GetPixels32();
        Require(px.Any(x=>x.a==0)&&px.Any(x=>x.a>0),"Missing source glyph transparency/coverage");
        cache.Add(s.atlas,tex);return tex;
    }
    static Layer ReadSurface(string root,Label label,Surface s,bool mipmaps,Dictionary<string,Texture2D> cache)
    {
        Require(s.glyphQuads>0&&s.vertices!=null&&s.vertices.Length==s.glyphQuads*12&&s.vertices.All(Finite),"Invalid glyph coordinates");
        int n=s.vertices.Length/3;
        Require(s.normals!=null&&s.normals.Length==n*3&&s.normals.All(Finite)&&s.uv!=null&&s.uv.Length==n*2&&s.uv.All(x=>Finite(x)&&x>=0&&x<=1),"Invalid glyph attributes");
        Require(s.triangles!=null&&s.triangles.Length==s.glyphQuads*6&&s.triangles.All(x=>x>=0&&x<n),"Invalid glyph indices");
        Require(s.priority==(s.outline?label.outlineRenderPriority:label.renderPriority),"Label priority mismatch");
        Require(ColourSame(s.sourceTint,s.outline?label.outlineColor:label.fillColor)&&ColourSame(s.sourceTint,s.sourceVertexColor),"Glyph tint differs from actual source layer");
        var v=new Vector3[n];var normal=new Vector3[n];var uv=new Vector2[n];
        for(int i=0;i<n;i++)
        {
            // Same X reflection as imported glTF root; atlas origin Godot top-left -> Unity bottom-left.
            v[i]=new Vector3(-s.vertices[i*3],s.vertices[i*3+1],s.vertices[i*3+2]);
            normal[i]=new Vector3(-s.normals[i*3],s.normals[i*3+1],s.normals[i*3+2]);
            uv[i]=new Vector2(s.uv[i*2],1-s.uv[i*2+1]);
        }
        // All source Label3D surfaces double-sided. Initial mesh retains native indices;
        // renderer review checks front/back glyph orientation and source normal sign before acceptance.
        var mesh=new Mesh{name="NativeGlyphQuads_"+label.gltfNode+(s.outline?"_outline":"_fill")};
        mesh.vertices=v;mesh.normals=normal;mesh.uv=uv;mesh.triangles=s.triangles;mesh.RecalculateBounds();
        return new Layer{mesh=mesh,atlas=ReadAtlas(root,s,mipmaps,cache),sourceGammaTint=Colour(s.sourceTint),
             sourceVertexGamma=Colour(s.sourceVertexColor),sourcePriority=s.priority,outline=s.outline,shaded=label.shaded,doubleSided=label.doubleSided};
    }
    public static IReadOnlyList<Candidate> Prepare(GameObject importedRoot,string sidecarPath,string exactLabelsJsonPath)
    {
        Require(importedRoot!=null,"Imported root absent");
        var db=JsonUtility.FromJson<LabelBundle>(File.ReadAllText(exactLabelsJsonPath));
        Require(db!=null&&db.schema=="citychronicle.labels/1"&&db.sourceControl=="3b5d9c4846e669707ceda636c38cb2a28fdb6f9e"&&db.exactEngine&&db.structuralPass&&!db.calibrationOnly&&!db.fontMSDF&&db.engineHash.StartsWith("ed1daf0bf",StringComparison.Ordinal)&&db.font=="Open Sans SemiBold"&&db.fontSha256.Length==64&&db.labels.Length==17,"Exact Godot label evidence required");
        var receipt=JsonUtility.FromJson<SourceReceipt>(File.ReadAllText(sidecarPath));
        Require(receipt!=null&&receipt.control=="stream"&&receipt.sourceCommit==db.sourceControl,"Wrong private source control");
        var expected=(receipt.nodes??Array.Empty<SourceNode>()).Where(n=>n.label!=null&&!string.IsNullOrEmpty(n.label.text)&&n.label.fontSize>0&&n.label.pixelSize>0).ToArray();
        var own=db.labels.Where(l=>l.id==receipt.rootId).ToArray();
        Require(own.Length==expected.Length,"Label binding count mismatch for "+receipt.rootId+" expected "+expected.Length+" extracted "+own.Length);
        var all=importedRoot.GetComponentsInChildren<Transform>(true).GroupBy(t=>t.name,StringComparer.Ordinal).ToDictionary(x=>x.Key,x=>x.ToArray(),StringComparer.Ordinal);
        var textureCache=new Dictionary<string,Texture2D>();
        string labelRoot=Path.GetDirectoryName(Path.GetFullPath(exactLabelsJsonPath));
        var output=new List<Candidate>();
        foreach(var source in expected)
        {
            var l=own.Single(x=>x.path==source.path&&x.gltfNode==source.gltfNode);
            var a=source.label;
            Require(l.text==a.text&&l.fontSize==a.fontSize&&Mathf.Abs(l.pixelSize-a.pixelSize)<1e-8f&&l.shaded==a.shaded&&l.doubleSided==a.doubleSided&&l.alignment==a.alignment&&l.verticalAlignment==a.verticalAlignment&&l.outlineSize==a.outline&&ColourSame(l.fillColor,a.color),"Label attributes mismatch");
            Require(l.doubleSided&&!l.fixedSize&&!l.noDepthTest&&l.billboard==0&&l.alphaCut==0&&l.castShadow==0&&l.textureFilter==3,"Unexpected source glyph render state");
            Require(all.TryGetValue(source.gltfNode,out var anchors)&&anchors.Length==1,"Missing/duplicate Label3D anchor");
            Require(l.surfaces!=null&&l.surfaces.Length==(l.outlineSize>0?2:1)&&l.surfaces.Count(s=>s.outline)==(l.outlineSize>0?1:0),"Glyph layer count mismatch");
            var c=new Candidate{anchor=anchors[0],label=l};
            foreach(var s in l.surfaces.OrderBy(x=>x.priority)) c.layers.Add(ReadSurface(labelRoot,l,s,db.fontMipmaps,textureCache));
            output.Add(c);
        }
        return output;
    }
 }
}

