shader_type spatial;
render_mode specular_disabled;

// Custom vertex channels are left leg, right leg, left arm, right arm,
// collapsed from the pilot's actual skin weights. No per-person skeleton.
// Custom instance data carries the resident's gait phase (sin/cos) and pace;
// idle residents have zero pace. Preserve the path transform and proportions.
vec3 rotate_pitch(vec3 v, float a) {
	float s = sin(a);
	float c = cos(a);
	return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z);
}

vec3 leg_offset(vec3 v, float a, float lift) {
	vec3 hip = vec3(0.0, 0.911, 0.0);
	vec3 p = rotate_pitch(v - hip, a) + hip;
	// Keep the lower foot near sidewalk height even when it swings forward.
	// The swing-side foot alone gets an added clearance above the sidewalk.
	float toe_heel = max(0.0, sin(a)) * 0.155 + max(0.0, -sin(a)) * 0.052;
	float ankle_weight = 1.0 - smoothstep(0.12, 0.86, v.y);
	p.y += ((cos(a) - 1.0) * 0.89 + toe_heel + lift) * ankle_weight;
	return p - v;
}

void vertex() {
	float pace = INSTANCE_CUSTOM.b;
	float swing = (INSTANCE_CUSTOM.r * 2.0 - 1.0) * pace;
	float step = (INSTANCE_CUSTOM.g * 2.0 - 1.0) * pace;
	vec4 w = CUSTOM0;
	float leg = swing * 0.43;
	float arm = -swing * 0.31;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	vec3 shoulder = vec3(0.0, 1.351, 0.0);
	VERTEX += leg_offset(v, leg, max(0.0, step) * 0.068) * w.x
		+ leg_offset(v, -leg, max(0.0, -step) * 0.068) * w.y
		+ (rotate_pitch(v - shoulder, arm) + shoulder - v) * w.z
		+ (rotate_pitch(v - shoulder, -arm) + shoulder - v) * w.w;
	NORMAL = normalize(n + (rotate_pitch(n, leg) - n) * w.x
		+ (rotate_pitch(n, -leg) - n) * w.y
		+ (rotate_pitch(n, arm) - n) * w.z
		+ (rotate_pitch(n, -arm) - n) * w.w);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
