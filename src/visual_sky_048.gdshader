shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
varying vec2 ndc;
void vertex() {
	ndc = VERTEX.xy;
	POSITION = vec4(ndc, CLIP_SPACE_FAR, 1.0);
}
uniform vec4 horizon : source_color = vec4(0.60, 0.74, 0.79, 1.0);
uniform vec4 zenith : source_color = vec4(0.26, 0.49, 0.67, 1.0);
uniform float cloud_cover = 0.0;
uniform float night = 0.0;
uniform float detail = 0.0;

void fragment() {
	vec4 eye = INV_PROJECTION_MATRIX * vec4(ndc, 1.0, 1.0);
	vec3 direction = normalize((INV_VIEW_MATRIX * vec4(eye.xyz, 0.0)).xyz);
	float h = max(direction.y, 0.0);
	vec3 color = mix(horizon.rgb, zenith.rgb, sqrt(h));
	if (detail > 0.0) {
		// Broad cloud bands in direction space; no animated cubemap or noise texture.
		vec2 p = direction.xz / (max(0.08, h) + 0.29);
		float shape = 0.53 + 0.21 * sin(6.1 * p.x + 2.4 * p.y)
			+ 0.16 * cos(3.2 * p.x - 8.7 * p.y)
			+ 0.10 * cos(11.0 * p.x + 7.1 * p.y);
		float cloud = smoothstep(0.75 - cloud_cover * 0.55, 0.99 - cloud_cover * 0.48, shape);
		color = mix(color, mix(vec3(0.16, 0.20, 0.28), vec3(0.92, 0.93, 0.92), 1.0 - night),
		            cloud * smoothstep(0.04, 0.4, h) * 0.63);
	}
	ALBEDO = color;
}
