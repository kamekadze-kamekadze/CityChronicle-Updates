using System;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Experimental.Rendering;
using UnityEngine.Rendering.RenderGraphModule;
using UnityEngine.Rendering.RenderGraphModule.Util;
using UnityEngine.Rendering.Universal;

namespace City050.Lab {
// After all scene geometry, not a screenshot/readback. Intended for this one-camera replay only.
// Benchmarks must count this full-screen pass and intermediate color store/resolve.
public sealed class SourceFilmicFeature : ScriptableRendererFeature {
    public Material material;
    public static long recorded;
    public static int sourceWidth,sourceHeight,originalSamples,observedFrame=-1;
    public static GraphicsFormat sourceFormat;
    public static bool IsApprovedHDR(GraphicsFormat x) => x==GraphicsFormat.R16G16B16A16_SFloat || x==GraphicsFormat.B10G11R11_UFloatPack32;
    public static void RequireSignal(int expectedFrame){
        if(observedFrame!=expectedFrame||sourceWidth!=2712||sourceHeight!=1220||originalSamples!=4||!IsApprovedHDR(sourceFormat))
            throw new InvalidOperationException("Live source Filmic not observed on a verified native HDR/MSAA4 camera attachment");
    }
    sealed class TonePass : ScriptableRenderPass {
        internal Material curve;
        public TonePass(){renderPassEvent=RenderPassEvent.BeforeRenderingPostProcessing;requiresIntermediateTexture=true;}
        public override void RecordRenderGraph(RenderGraph graph,ContextContainer ctx){
            var c=ctx.Get<UniversalCameraData>().camera;if(c!=TargetProbe.eye)return;
            var r=ctx.Get<UniversalResourceData>();
            if(r.isActiveTargetBackBuffer||!r.activeColorTexture.IsValid()||curve==null)
                throw new InvalidOperationException("Source Filmic needs a real HDR camera color attachment");
            var src=r.activeColorTexture;var desc=src.GetDescriptor(graph);
            sourceWidth=desc.width;sourceHeight=desc.height;originalSamples=(int)desc.msaaSamples;sourceFormat=desc.colorFormat;observedFrame=Time.frameCount;RequireSignal(Time.frameCount);
            if(sourceWidth!=2712||sourceHeight!=1220)
                throw new InvalidOperationException("Unexpected Filmic input dimensions");
            desc.name="City050 source-filmic output";desc.clearBuffer=false;
            desc.msaaSamples=MSAASamples.None;desc.bindTextureMS=false;
            var destination=graph.CreateTexture(desc);
            graph.AddBlitPass(new RenderGraphUtils.BlitMaterialParameters(src,destination,curve,0),
                passName:"City050 source Filmic after transparent geometry");
            r.cameraColor=destination;recorded++;
        }
    }
    TonePass tone;
    public override void Create(){tone=new TonePass();}
    public override void AddRenderPasses(ScriptableRenderer renderer,ref RenderingData data){
        if(data.cameraData.camera!=TargetProbe.eye)return;
        if(!material||!material.shader||!material.shader.isSupported)throw new InvalidOperationException("Missing source Filmic material");
        tone.curve=material;renderer.EnqueuePass(tone);
    }
}
}
