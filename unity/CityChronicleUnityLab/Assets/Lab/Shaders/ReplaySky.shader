// Candidate sky radiance translation from Godot 4.7.2's ProceduralSkyMaterial
// parameters for District050. All colors are explicit linear RGB uniforms.
Shader "City050/ReplaySky" {
 Properties {
   _SkyTop ("Sky top linear", Vector) = (0.068478170,0.223227957,0.467783796,1)
   _SkyHorizon ("Sky horizon linear", Vector) = (0.679542470,0.715693501,0.617206562,1)
   _GroundBottom ("Ground bottom linear", Vector) = (0.198069320,0.191201683,0.149959790,1)
   _GroundHorizon ("Ground horizon linear", Vector) = (0.644479682,0.686685312,0.597201788,1)
   _City050SunDirection ("To sun", Vector) = (0,1,0,0)
   _City050SunRadiance ("Sky sun radiance, linear", Vector) = (1,1,1,1)
   _City050SunAngularDegrees ("Source angular distance", Float) = 0
 }
 SubShader {
 Tags {"RenderType"="Background" "Queue"="Background" "PreviewType"="Skybox" "RenderPipeline"="UniversalPipeline"}
 Cull Off ZWrite Off
 Pass {
   HLSLPROGRAM
   #pragma vertex Vert
   #pragma fragment Frag
   #pragma target 3.0
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
   CBUFFER_START(UnityPerMaterial)
   float4 _SkyTop,_SkyHorizon,_GroundBottom,_GroundHorizon,_City050SunDirection,_City050SunRadiance;
   float _City050SunAngularDegrees;
   CBUFFER_END
   struct A {float4 positionOS:POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID};
   struct V {float4 positionCS:SV_POSITION;float3 direction:TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO};
   V Vert(A i) {
     V o=(V)0;
     UNITY_SETUP_INSTANCE_ID(i);
     UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
     o.positionCS=TransformObjectToHClip(i.positionOS.xyz);
     o.direction=i.positionOS.xyz;
     return o;
   }
   float4 Frag(V i):SV_Target {
     float3 dir=normalize(i.direction);
     float y=clamp(dir.y,-1.,1.);
     if(y<0.) return float4(lerp(_GroundBottom.rgb,_GroundHorizon.rgb,pow(1.+y,30.)),1.);
     float3 sky=lerp(_SkyTop.rgb,_SkyHorizon.rgb,pow(1.-y,4.));
     float cosAngle=dot(normalize(_City050SunDirection.xyz),dir);
     const float haloOuter=0.9455185756; // cos(19 degrees)
     float diskCos=cos(radians(_City050SunAngularDegrees));
     float halo=pow(saturate((cosAngle-haloOuter)/max(diskCos-haloOuter,1e-6)),1.6/pow(.15,1.4));
     return float4(lerp(sky,_City050SunRadiance.rgb,halo),1.);
   }
   ENDHLSL
 }
 }
 Fallback Off
}
