using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.Rendering.RenderGraphModule;
namespace City050.Lab {
// Observe the active color attachment after opaques, before any final resolve/blit.
// Timed frames only inspect existing RenderGraph descriptors. Extra native-handle checks are outside timing.
public sealed class TargetProbe : ScriptableRendererFeature {
 public static Camera eye;public static bool checkAllocation;
 public static Matrix4x4 renderedView,renderedProjection;public static long observedSerial;
 public static UnityEngine.Experimental.Rendering.GraphicsFormat physicalFormat;
 public static int frame=-1,w,h,samples,physicalFrame=-1,physicalW,physicalH,physicalSamples;
 sealed class ProbePass : ScriptableRenderPass {
    sealed class Data {internal TextureHandle handle;}
    public override void RecordRenderGraph(RenderGraph graph,ContextContainer context) {
        var cameraData=context.Get<UniversalCameraData>();if(cameraData.camera!=eye)return;
        var handle=context.Get<UniversalResourceData>().activeColorTexture;
        if(!handle.IsValid())return;
        var desc=handle.GetDescriptor(graph);frame=Time.frameCount;w=desc.width;h=desc.height;samples=(int)desc.msaaSamples;
        if(!checkAllocation)return; renderedView=cameraData.GetViewMatrix(); renderedProjection=cameraData.GetProjectionMatrix(); observedSerial++;
        using(var builder=graph.AddUnsafePass<Data>("City050 outside-timing allocation verification",out var data)){
            data.handle=handle;builder.UseTexture(handle,AccessFlags.Read);builder.AllowPassCulling(false);
            builder.SetRenderFunc((Data d,UnsafeGraphContext ctx)=>{
                RenderTexture rt=d.handle;physicalFrame=Time.frameCount;physicalFormat=rt&&rt.IsCreated()?rt.graphicsFormat:UnityEngine.Experimental.Rendering.GraphicsFormat.None;
                physicalW=rt && rt.IsCreated()?rt.width:-1;physicalH=rt && rt.IsCreated()?rt.height:-1;physicalSamples=rt && rt.IsCreated()?rt.antiAliasing:-1;
            });
        }
    }
 }
 ProbePass pass;
 public override void Create(){pass=new ProbePass{renderPassEvent=RenderPassEvent.AfterRenderingOpaques};}
 public override void AddRenderPasses(ScriptableRenderer renderer,ref RenderingData renderingData){if(renderingData.cameraData.camera==eye)renderer.EnqueuePass(pass);}
}
}
