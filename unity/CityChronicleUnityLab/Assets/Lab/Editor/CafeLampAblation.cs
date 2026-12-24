using System;using System.IO;using System.Linq;using System.Collections.Generic;using UnityEngine;using UnityEngine.Rendering;using UnityEngine.Rendering.Universal;
namespace City050.Lab.Editor{
// Isolated experimental replay only. A/B/A with the original five lamps; never changes a prefab or production save.
public static class CafeLampAblation {
 [Serializable] public class Sample{public string id,sourceFilmicPNG,sha256,linearHDR,linearSha256;public int enabledLamps;public long requestCount;}
 [Serializable] public class Result{public string scope="single settled desktop pose, five original cafe point lights; no Android performance proof";public string traceSha256;public int tick,width,height,geometrySamples;public float[] attenuation,energy,ranges;public Sample[] samples;}
 public static void Run(Frame frame,string trace,string prefix,Camera camera,RenderTexture rt,UniversalRenderPipeline.SingleCameraRequest request,Func<RenderTexture,byte[]> filmic,Func<string,string> hash){
    Contract.Require(frame.segment=="first_cafe"&&frame.tick==321&&frame.lights.Length==5,"wrong cafe fixture");
    var lights=UnityEngine.Object.FindObjectsByType<Light>(FindObjectsInactive.Exclude,FindObjectsSortMode.None).Where(x=>x.enabled&&x.type==LightType.Point).OrderBy(x=>x.name,StringComparer.Ordinal).ToArray();
    Contract.Require(lights.Length==5,"unexpected point light");
    for(int j=0;j<5;j++){var l=lights[j];var s=frame.lights[j];Contract.Require(l.name=="TraceLamp"+j&&s.type=="OmniLight3D"&&!s.shadows&&s.attenuation>0&&Math.Abs(l.range-s.range)<.0001f&&Math.Abs(l.intensity-s.energy)<.0001f,"source fixture mapping mismatch");}
    var states=new[]{true,false,true};var samples=new List<Sample>();
    try{for(int ix=0;ix<3;ix++){bool on=states[ix];foreach(var l in lights)l.enabled=on;
        long serial=TargetProbe.observedSerial;for(int w=0;w<3;w++){RenderPipeline.SubmitRenderRequest(camera,request);Contract.Require(TargetProbe.observedSerial==serial+w+1&&TargetProbe.physicalW==2712&&TargetProbe.physicalH==1220&&TargetProbe.physicalSamples==4,"cafe ABA sample target mismatch");}
        string id=(new[]{"lit-A1","unlit-B","lit-A2"})[ix];string pic=prefix+"-"+id+".png",hdr=prefix+"-"+id+".exr";File.WriteAllBytes(pic,filmic(rt));SaveLinear(rt,hdr);
        samples.Add(new Sample{id=id,sourceFilmicPNG=Path.GetFileName(pic),sha256=hash(pic),linearHDR=Path.GetFileName(hdr),linearSha256=hash(hdr),enabledLamps=lights.Count(l=>l.enabled),requestCount=TargetProbe.observedSerial-serial});}}
    finally{foreach(var l in lights)l.enabled=true;}
    Contract.Require(samples[0].sha256==samples[2].sha256&&samples[0].linearSha256==samples[2].linearSha256&&samples[1].sha256!=samples[0].sha256,"source lamps must change pixels and restore both levels exactly");
    File.WriteAllText(prefix+"-local-lights.json",JsonUtility.ToJson(new Result{traceSha256=trace,tick=frame.tick,width=2712,height=1220,geometrySamples=4,attenuation=frame.lights.Select(l=>l.attenuation).ToArray(),energy=frame.lights.Select(l=>l.energy).ToArray(),ranges=frame.lights.Select(l=>l.range).ToArray(),samples=samples.ToArray()},true));
 }
 static void SaveLinear(RenderTexture original,string outfile){
    var rt=new RenderTexture(2712,1220,0,RenderTextureFormat.ARGBHalf,RenderTextureReadWrite.Linear){antiAliasing=1,useDynamicScale=false};var prev=RenderTexture.active;bool srgb=GL.sRGBWrite;var img=new Texture2D(2712,1220,TextureFormat.RGBAHalf,false,true);
    try{Contract.Require(rt.Create(),"HDR resolve failed");GL.sRGBWrite=false;Graphics.Blit(original,rt);RenderTexture.active=rt;img.ReadPixels(new Rect(0,0,2712,1220),0,0);img.Apply(false);File.WriteAllBytes(outfile,img.EncodeToEXR(Texture2D.EXRFlags.CompressZIP));}
    finally{RenderTexture.active=prev;GL.sRGBWrite=srgb;UnityEngine.Object.DestroyImmediate(img);rt.Release();UnityEngine.Object.DestroyImmediate(rt);}
 }
}
}