extends SceneTree
const New=preload("res://visual_lighting_048.gd")
const Room=preload("res://benchmark/lighting_482.gd")
var failed=0
const PROPERTIES=["ambient_light_color","ambient_light_energy","background_color","fog_enabled","fog_light_color","fog_light_energy","fog_density","fog_sky_affect","background_mode","fog_mode","tonemap_mode","tonemap_exposure","glow_bloom","glow_intensity","glow_hdr_threshold"]
const SUN_PROPERTIES=["rotation_degrees","light_energy","light_color","visible"]
const SHADER_PARAMS=["horizon","zenith","cloud_cover","night","detail"]
func _initialize(): run.call_deferred()
func build()->Dictionary:
	var sun=DirectionalLight3D.new()
	var env=Environment.new()
	var camera=Camera3D.new()
	root.add_child(sun)
	root.add_child(camera)
	var backdrop=New.configure_exterior(env,camera)
	return {"sun":sun,"env":env,"camera":camera,"backdrop":backdrop}
static func baseline_exterior(sun: DirectionalLight3D, env: Environment, backdrop: MeshInstance3D, state: Dictionary, quality: Dictionary):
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
	env.fog_light_energy = lerpf(0.65, 1.0, 1.0 - state.night)
	env.fog_density = 0.0038 + state.clouds * 0.0032
	env.fog_sky_affect = 0.0

func reference(f:Dictionary,state:Dictionary,quality:Dictionary,professional:bool):
	baseline_exterior(f.sun,f.env,f.backdrop,state,quality)
	if professional:
		f.env.background_mode=Environment.BG_COLOR
		f.env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
		f.env.fog_density=(0.0038+state.clouds*0.0032)*0.52
		Room.room(f.env,f.sun,state,false,false)
func run():
	var a=build();var b=build()
	var quality=[{"lighting":0,"atmosphere":0},{"lighting":0,"atmosphere":0},{"lighting":1,"atmosphere":1},{"lighting":2,"atmosphere":2},{"lighting":2,"atmosphere":2},{"lighting":2,"atmosphere":2}]
	var states=[]
	for i in 1440:states.append(New.sample(i,float(i/240%3)))
	for professional in [false,true]:
		for q in quality:
			for state in states:
				reference(a,state,q,professional)
				New.exterior(b.sun,b.env,b.backdrop,state,q,professional)
				for key in PROPERTIES:
					if a.env.get(key)!=b.env.get(key):
						failed+=1
						if failed<15:print("ENV_DIFF ",key," ",a.env.get(key)," ",b.env.get(key))
				for key in SUN_PROPERTIES:
					if a.sun.get(key)!=b.sun.get(key):
						failed+=1
						if failed<15:print("SUN_DIFF ",key," ",a.sun.get(key)," ",b.sun.get(key))
				for key in SHADER_PARAMS:
					if a.backdrop.material_override.get_shader_parameter(key)!=b.backdrop.material_override.get_shader_parameter(key):
						failed+=1
						if failed<15:print("SHADER_DIFF ",key)
				if a.backdrop.visible!=b.backdrop.visible:failed+=1
	var ms_old=[]
	var ms_new=[]
	
	for round in 3:
		var start=Time.get_ticks_usec()
		for repeat in 8:
			for st in states:reference(a,st,quality[4],true)
		ms_old.append((Time.get_ticks_usec()-start)/1000.)
		start=Time.get_ticks_usec()
		
		for repeat in 8:
			for st in states:New.exterior(b.sun,b.env,b.backdrop,st,quality[4],true)
		ms_new.append((Time.get_ticks_usec()-start)/1000.)
	print("LIGHT_SUBMISSION_0492 failed=",failed," old_ms=",ms_old," new_ms=",ms_new," calls=11520")
	quit(1 if failed else 0)
