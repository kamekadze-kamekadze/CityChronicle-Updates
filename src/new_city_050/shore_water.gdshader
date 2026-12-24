shader_type spatial;
render_mode cull_disabled;
varying vec2 world_xz;
void vertex() {world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment() {
	vec2 p=world_xz;
	float a=sin(dot(p,vec2(.85,.48))+TIME*.8);
	float b=sin(dot(p,vec2(1.31,-2.14))-TIME*1.16);
	float c=sin(dot(p,vec2(3.3,.73))+TIME*1.4);
	vec3 world_normal=normalize(vec3(.036*a+.016*c,1.,.044*b-.011*c));
	NORMAL=normalize(mat3(VIEW_MATRIX)*world_normal);
	float fres=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO=mix(vec3(.025,.115,.115),vec3(.15,.32,.34),.22+.75*fres+.03*a);
	METALLIC=.10; ROUGHNESS=.25+.04*b; SPECULAR=.72;
}
