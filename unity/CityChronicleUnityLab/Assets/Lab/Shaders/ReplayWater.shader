// CityChronicle lab-only shader candidate. Source: district shore_water.gdshader,
// pinned 3b5d9c4846e669707ceda636c38cb2a28fdb6f9e. Wave field/normal/Fresnel
// translated exactly; URP BRDF, shadows, fog and reflections require visual review.
Shader "City050/ReplayWater" {
    SubShader {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry" }
        Cull Off
        Pass {
            Name "Forward"
            Tags { "LightMode"="UniversalForward" }
            ZWrite On
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma target 3.5
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fog
            #pragma multi_compile_instancing
            #define _SPECULAR_SETUP 1
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            // Global, not material property: drive from recorded source tick every pose.
            float _City050ReplaySeconds;
            float4 _City050FogRadiance; // xyz linear color; w radial density
            struct Attributes {float4 positionOS:POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID};
            struct Varyings {
                float4 positionCS:SV_POSITION;
                float3 positionWS:TEXCOORD0;
                float fog:TEXCOORD1;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };
            Varyings Vert(Attributes a) {
                Varyings o=(Varyings)0;
                UNITY_SETUP_INSTANCE_ID(a);
                UNITY_TRANSFER_INSTANCE_ID(a,o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                VertexPositionInputs p=GetVertexPositionInputs(a.positionOS.xyz);
                o.positionCS=p.positionCS;
                o.positionWS=p.positionWS;
                o.fog=ComputeFogFactor(p.positionCS.z);
                return o;
            }
            half4 Frag(Varyings i):SV_Target {
                UNITY_SETUP_INSTANCE_ID(i);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float2 sourceXZ=float2(-i.positionWS.x,i.positionWS.z);
                float t=_City050ReplaySeconds;
                float a=sin(dot(sourceXZ,float2(.85,.48))+t*.8);
                float b=sin(dot(sourceXZ,float2(1.31,-2.14))-t*1.16);
                float c=sin(dot(sourceXZ,float2(3.3,.73))+t*1.4);
                float3 n=normalize(float3(-(.036*a+.016*c),1.,.044*b-.011*c));
                float3 v=GetWorldSpaceNormalizeViewDir(i.positionWS);
                float fres=pow(1.-saturate(dot(n,v)),3.);
                float3 alb=lerp(float3(.025,.115,.115),float3(.15,.32,.34),.22+.75*fres+.03*a);
                SurfaceData surface=(SurfaceData)0;
                surface.albedo=alb;
                surface.metallic=.10;
                // Godot dielectric F0=0.16*specular^2; URP Lit metallic
                // workflow fixes dielectric F0. Use specular workflow to retain
                // combined Fresnel-zero term; diffuse partition is not identical.
                surface.specular=lerp(float3(.082944,.082944,.082944),alb,.10);
                surface.smoothness=1.-(.25+.04*b);
                surface.normalTS=half3(0,0,1);
                surface.occlusion=1.;
                surface.alpha=1.;
                InputData input=(InputData)0;
                input.positionWS=i.positionWS;
                input.positionCS=i.positionCS;
                input.normalWS=n;
                input.viewDirectionWS=v;
                input.shadowCoord=TransformWorldToShadowCoord(i.positionWS);
                input.fogCoord=i.fog;
                input.bakedGI=SampleSH(n);
                input.normalizedScreenSpaceUV=GetNormalizedScreenSpaceUV(i.positionCS);
                input.shadowMask=half4(1,1,1,1);
                input.vertexLighting=VertexLighting(i.positionWS,n);
                half4 result=UniversalFragmentPBR(input,surface);
                float fogAlpha=1.-exp(-length(GetCameraPositionWS()-i.positionWS)*max(_City050FogRadiance.w,0.));
                result.rgb=lerp(result.rgb,_City050FogRadiance.rgb,fogAlpha);
                return result;
            }
            ENDHLSL
        }
        // Depth and shadow pass parity is a distinct integration requirement.
        // Water's original renderer setting/geometry must drive shadow casting;
        // do not use a fallback surface shader as evidence of matching images.
        Pass {
            Name "DepthOnly"
            Tags {"LightMode"="DepthOnly"}
            ZWrite On
            ColorMask 0
            HLSLPROGRAM
            #pragma vertex DepthVert
            #pragma fragment DepthFrag
            #pragma multi_compile_instancing
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            struct A {float4 positionOS:POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID};
            struct V {float4 positionCS:SV_POSITION; UNITY_VERTEX_OUTPUT_STEREO};
            V DepthVert(A i){V o=(V)0;UNITY_SETUP_INSTANCE_ID(i);UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);o.positionCS=TransformObjectToHClip(i.positionOS.xyz);return o;}
            half4 DepthFrag(V i):SV_Target{return 0;}
            ENDHLSL
        }
    }
    FallBack Off
}
