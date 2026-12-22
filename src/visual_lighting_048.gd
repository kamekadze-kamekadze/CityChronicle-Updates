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

static func configure_exterior(env: Environment, camera: Camera3D) -> MeshInstance3D:
	# A single far-depth backdrop avoids allocating a live cubemap on Compatibility.
	var backdrop := MeshInstance3D.new()
	backdrop.name = "VisualSky"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	backdrop.mesh = quad
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.custom_aabb = AABB(Vector3(-180, -180, -180), Vector3(360, 360, 360))
	var material := ShaderMaterial.new()
	material.shader = preload("res://visual_sky_048.gdshader")
	backdrop.material_override = material
	camera.add_child(backdrop)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return backdrop

# One shared float32 scratch slot; called only on the main presentation thread.
static var _professional_fog_scalar:=PackedFloat32Array([0.0])

static func exterior(sun: DirectionalLight3D, env: Environment, backdrop: MeshInstance3D, state: Dictionary, quality: Dictionary, professional:=false):
	sun.rotation_degrees = Vector3(-maxf(0.0, state.altitude), state.azimuth, 0.0)
	sun.light_energy = state.direct
	sun.light_color = state.sun
	sun.visible = state.direct > 0.003
	env.ambient_light_color = state.ambient
	env.ambient_light_energy = state.fill * (0.94 if quality.lighting == 0 else 1.0)
	env.background_color = state.horizon
	backdrop.visible = quality.atmosphere > 0
	var sky_mat := backdrop.material_override as ShaderMaterial
	if sky_mat != null:
		sky_mat.set_shader_parameter("horizon", state.horizon)
		sky_mat.set_shader_parameter("zenith", state.zenith)
		sky_mat.set_shader_parameter("cloud_cover", state.clouds)
		sky_mat.set_shader_parameter("night", state.night)
		sky_mat.set_shader_parameter("detail", float(quality.atmosphere - 1))
	env.fog_enabled = quality.atmosphere > 0
	env.fog_light_color = state.horizon
	var fog_energy:float=lerpf(0.65, 1.0, 1.0 - state.night)
	var density:float=0.0038 + state.clouds * 0.0032
	if professional:
		# Match the old Environment float32 getter before Lighting.room
		# scaled it. The old district wrote both unscaled and scaled fog
		# into the rendering server in the same update.
		_professional_fog_scalar[0]=fog_energy
		fog_energy=_professional_fog_scalar[0]*0.88
		density*=0.52
		env.background_mode=Environment.BG_COLOR
		env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
		env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure=1.02
		env.glow_bloom=0.0
		env.glow_intensity=0.21
		env.glow_hdr_threshold=1.21
	env.fog_light_energy=fog_energy
	env.fog_density=density
	env.fog_sky_affect=0.0

static func interior(sun: DirectionalLight3D, env: Environment, state: Dictionary, light_mix: float):
	# At night retain cool indirect visibility, not perpetual direct window light.
	# Fixture nodes add actual localized illumination on top of this small fill.
	sun.light_energy = 0.03 + state.direct * 0.62
	sun.light_color = state.sun.lerp(Color("a6bce5"), state.night * 0.91)
	env.ambient_light_color = state.ambient.lerp(Color("fff1d9"), light_mix * 0.14)
	env.ambient_light_energy = 0.17 + (1.0 - state.night) * 0.36 + light_mix * 0.045
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
