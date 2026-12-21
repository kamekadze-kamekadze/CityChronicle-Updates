extends RefCounted
## Fixture sorting and common art direction only; no gameplay lights are touched.
static func room(env: Environment, sun: DirectionalLight3D, state: Dictionary, interior: bool, artificial: bool):
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92 if interior else 1.02
	env.glow_bloom = 0.0
	env.glow_intensity = 0.21
	env.glow_hdr_threshold = 1.21
	env.fog_light_energy *= 0.88
	if not interior: return
	var day: float = 1.0 - state.night
	env.ambient_light_energy = lerpf(0.045,0.33,day) + (0.04 if artificial else 0.0)
	env.ambient_light_color = Color("a4b9d5").lerp(Color("e7edf4"),day)
	env.ambient_light_sky_contribution = 0.0
	sun.light_energy = state.direct * 0.42
	sun.visible = sun.light_energy > 0.015

static func is_vehicle(light: Light3D) -> bool:
	var label := str(light.name)
	return label.begins_with("HeadlampBeam") or label.begins_with("BusInteriorLight") or light.has_meta("vehicle_dynamic")

static func fixture_order(candidates: Array[Light3D], focus: Vector3) -> Array[Light3D]:
	var result: Array[Light3D] = []
	for lamp in candidates:
		if is_instance_valid(lamp): result.append(lamp)
	result.sort_custom(func(a: Light3D,b: Light3D) -> bool:
		return a.global_position.distance_squared_to(focus) < b.global_position.distance_squared_to(focus))
	return result
