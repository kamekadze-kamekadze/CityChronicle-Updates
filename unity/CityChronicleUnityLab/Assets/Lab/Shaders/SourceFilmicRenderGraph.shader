Shader "Hidden/City050/SourceFilmicRenderGraph" {
 SubShader {
 Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" }
 Pass {
  ZWrite Off ZTest Always Cull Off
  HLSLPROGRAM
  #pragma target 3.5
  #pragma vertex Vert
  #pragma fragment Tone
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.core/Runtime/Utilities/Blit.hlsl"
  float3 SourceCurve(float3 x){return (x*(.88*x+.06)+.002)/(x*(.88*x+.6)+.06)-(1.0/30.0);}
  float4 Tone(Varyings i):SV_Target {
    UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
    float4 v=SAMPLE_TEXTURE2D_X_LOD(_BlitTexture,sampler_LinearClamp,i.texcoord.xy,0);
    return float4(saturate(SourceCurve(max(v.rgb,0))/SourceCurve(float3(1,1,1))),v.a);
  }
  ENDHLSL
 }
 } Fallback Off
}
