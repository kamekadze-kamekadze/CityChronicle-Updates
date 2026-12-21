extends RefCounted
## Presentation only. No access to the world clock, save state or weather logic.
static func sample(minute: int, cloud_cover: float) -> Dictionary:
	var cycle := float(posmod(minute, 1440)) / 1440.0
	var altitude := sin(TAU * (cycle - 0.25))
	var daylight := smoothstep(-0.23, 0.42, altitude)
	var warmth := smoothstep(-0.22, 0.02, altitude) * (1.0 - smoothstep(0.04, 0.47, altitude))
	var overcast := clampf(float(cloud_cover) * 0.38, 0.0, 0.76)
	var horizon := Color("26384d").lerp(Color("cbdde0"), daylight).lerp(Color("ecab89"), warmth * (1.0 - overcast) * 0.76)
	var zenith := Color("111e32").lerp(Color("679cc2"), daylight).lerp(Color("92a4b1"), overcast * daylight)
	return {
		"azimuth": -82.0 + cycle * 360.0,
		"altitude": rad_to_deg(asin(clampf(altitude * 0.89, -1.0, 1.0))),
		"direct": smoothstep(0.0, 0.5, altitude) * (0.91 - 0.54 * overcast),
		"sun": Color("fff2dc").lerp(Color("ffd0a5"), warmth * (1.0 - overcast)),
		"ambient": Color("9db3d8").lerp(Color("e7edf4"), daylight),
		"fill": lerpf(0.31, 0.57, daylight) + overcast * daylight * 0.07,
		"horizon": horizon, "zenith": zenith,
		"night": 1.0 - daylight, "clouds": overcast,
	}

static func configure_exterior(env: Environment):
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var material := ShaderMaterial.new()
	material.shader = preload("res://visual_sky_048.gdshader")
	sky.sky_material = material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

static func exterior(sun: DirectionalLight3D, env: Environment, state: Dictionary, quality: Dictionary):
	sun.rotation_degrees = Vector3(-maxf(0.0, state.altitude), state.azimuth, 0.0)
	sun.light_energy = state.direct
	sun.light_color = state.sun
	sun.visible = state.direct > 0.003
	env.ambient_light_color = state.ambient
	env.ambient_light_energy = state.fill * (0.94 if quality.lighting == 0 else 1.0)
	env.background_color = state.horizon
	env.background_mode = Environment.BG_COLOR if quality.atmosphere == 0 else Environment.BG_SKY
	var sky_mat := env.sky.sky_material as ShaderMaterial
	if sky_mat != null:
		sky_mat.set_shader_parameter("horizon", state.horizon)
		sky_mat.set_shader_parameter("zenith", state.zenith)
		sky_mat.set_shader_parameter("cloud_cover", state.clouds)
		sky_mat.set_shader_parameter("night", state.night)
		sky_mat.set_shader_parameter("detail", float(quality.atmosphere - 1))
	env.fog_enabled = quality.atmosphere > 0
	env.fog_light_color = state.horizon
	env.fog_light_energy = lerpf(0.65, 1.0, 1.0 - state.night)
	env.fog_density = 0.0038 + state.clouds * 0.0032
	env.fog_sky_affect = 0.0

static func interior(sun: DirectionalLight3D, env: Environment, state: Dictionary, lights_on: bool):
	# A virtual window fill. No changes to the camera, target size or room tree.
	sun.light_energy = 0.24 + state.direct * 0.48
	sun.light_color = state.sun.lerp(Color("b4c7ec"), state.night * 0.7)
	env.ambient_light_color = state.ambient.lerp(Color("fff1d9"), 0.24 if lights_on else 0.0)
	env.ambient_light_energy = 0.40 + (1.0 - state.night) * 0.17 + (0.10 if lights_on else 0.0)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
