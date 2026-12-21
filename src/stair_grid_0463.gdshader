shader_type spatial;
render_mode unshaded, fog_disabled;

// Reuse the existing instanced box draw. Structure is plain and cells use local coordinates.
// Kind: 0=structure, .5=cell, 1=opening outline.
varying vec2 cell_coords;
varying float top_face;
varying float kind;

void vertex() {
	cell_coords = VERTEX.xz;
	top_face = NORMAL.y;
	kind = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 surface = COLOR.rgb;
	if (kind > 0.25) {
		vec2 edge = max(vec2(0.0), vec2(0.5) - abs(cell_coords));
		if (kind > 0.75 && (top_face < 0.5 || min(edge.x, edge.y) > 0.11)) {
			discard;
		}
		if (top_face > 0.5) {
			// fwidth maintains a one-pixel soft border under zoom and at oblique angles.
			vec2 pixel = clamp(fwidth(cell_coords), vec2(0.001), vec2(0.25));
			vec2 line = 1.0 - smoothstep(pixel * 0.45, pixel * 1.6, edge);
			float border = max(line.x, line.y);
			surface = mix(COLOR.rgb * 0.79, mix(COLOR.rgb, vec3(1.0), 0.64), border);
		} else {
			surface = COLOR.rgb * 0.68;
		}
	}
	ALBEDO = surface;
}
