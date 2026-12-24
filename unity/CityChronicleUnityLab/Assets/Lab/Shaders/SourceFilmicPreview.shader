// Godot 4.7.2 MIT filmic curve candidate for isolated full-screen comparison.
// Diagnostic only: Source Mobile luminance scaling, dithering and quantization remain unresolved.
Shader "Hidden/City050/SourceFilmicPreview" {
 Properties { _MainTex ("Linear HDR input", 2D)="white" {} _ApplyFilmic("Apply source filmic curve", Float)=1 }
 SubShader { Cull Off ZTest Always ZWrite Off Pass {
 CGPROGRAM
 #pragma vertex vert_img
 #pragma fragment frag
 #pragma target 3.0
 #include "UnityCG.cginc"
 sampler2D _MainTex;
 float _ApplyFilmic;
 float3 curve(float3 x){return (x*(.88*x+.06)+.002)/(x*(.88*x+.6)+.06)-(1.0/30.0);}
 float4 frag(v2f_img i):SV_Target{
    float3 c=max(tex2D(_MainTex,i.uv).rgb,0);
    float3 mapped=curve(c)/curve(float3(1,1,1));
    return float4(saturate(lerp(c,mapped,_ApplyFilmic)),1);
 }
 ENDCG
 } }
 Fallback Off
}
