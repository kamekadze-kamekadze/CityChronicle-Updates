shader_type spatial;
render_mode unshaded, fog_disabled;

// Use local geometric coordinates, not a raster texture or coplanar overlays.
varying vec2 cell_coords;
varying float top_face;

void vertex() {
	cell_coords = VERTEX.xz;
	top_face = NORMAL.y;
}

void fragment() {
	vec2 edge = max(vec2(0.0), vec2(0.5) - abs(cell_coords));
	// fwidth maintains a one-pixel soft border under zoom and at oblique angles.
	vec2 pixel = clamp(fwidth(cell_coords), vec2(0.001), vec2(0.25));
	vec2 line = 1.0 - smoothstep(pixel * 0.45, pixel * 1.6, edge);
	float border = max(line.x, line.y);
	if (COLOR.a < 0.5) {
		// Opening marker, without a depth-writing floor across the hole.
		if (top_face < 0.5 || min(edge.x, edge.y) > 0.11) {
			discard;
		}
	}
	ALBEDO = top_face > 0.5 ? mix(COLOR.rgb * 0.79, mix(COLOR.rgb, vec3(1.0), 0.64), border) : COLOR.rgb * 0.68;
}
