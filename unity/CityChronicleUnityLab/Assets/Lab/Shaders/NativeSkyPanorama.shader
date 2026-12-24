// Sample actual native Godot linear sky panorama in corresponding Unity reflected world direction.
Shader "City050/NativeSkyPanorama" {
 Properties { _NativeSky ("Native sky radiance",2D)="black" {} _NativeSize ("Size and reciprocal",Vector)=(512,256,.001953125,.00390625) }
 SubShader { Tags {"RenderType"="Background" "Queue"="Background" "PreviewType"="Skybox" "RenderPipeline"="UniversalPipeline"} Cull Off ZWrite Off
 Pass { HLSLPROGRAM
 #pragma vertex Vert
 #pragma fragment Frag
 #pragma target 3.0
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 TEXTURE2D(_NativeSky); SAMPLER(sampler_NativeSky);float4 _NativeSize;
 struct A{float4 positionOS:POSITION;UNITY_VERTEX_INPUT_INSTANCE_ID};
 struct V{float4 positionCS:SV_POSITION;float3 direction:TEXCOORD0;UNITY_VERTEX_OUTPUT_STEREO};
 V Vert(A i){V o=(V)0;UNITY_SETUP_INSTANCE_ID(i);UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);o.positionCS=TransformObjectToHClip(i.positionOS.xyz);o.direction=i.positionOS.xyz;return o;}
 float4 Frag(V i):SV_Target{
    float3 d=normalize(i.direction);float u=frac(atan2(d.x,-d.z)/6.28318530718+1.0);float v=acos(clamp(d.y,-1,1))/3.14159265359;
    // Godot bake samples at integer coordinates (not pixel centers), source top rows flipped on Unity texture upload.
    float2 uv=float2(frac(u+.5*_NativeSize.z),clamp(1-v-.5*_NativeSize.w,.5*_NativeSize.w,1-.5*_NativeSize.w));
    return SAMPLE_TEXTURE2D(_NativeSky,sampler_NativeSky,uv);
 }
 ENDHLSL } } Fallback Off
}
