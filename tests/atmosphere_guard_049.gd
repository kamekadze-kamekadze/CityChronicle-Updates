extends SceneTree
const Landscape=preload("res://landscape.gd")
var failed:=0
func check(ok:bool,label:String):
	if not ok:failed+=1;printerr("FAIL ",label)
func _initialize(): run.call_deferred()
func run():
	var scene:=Landscape.new()
	if not scene.has_method("apply_atmosphere_if_changed"):
		printerr("FAIL redundant atmosphere setters are not guarded");quit(1);return
	var sky:=ProceduralSkyMaterial.new()
	var env:=Environment.new()
	var reference_sky:=ProceduralSkyMaterial.new()
	var reference_env:=Environment.new()
	for day in [0.0,0.25,0.7,1.0,0.0]:
		var horizon:=Color("26384d").lerp(Color("cbdde0"),day)
		reference_sky.sky_horizon_color=horizon
		reference_sky.ground_horizon_color=horizon
		reference_sky.ground_bottom_color=horizon.darkened(0.08)
		reference_sky.sky_top_color=Color("111935").lerp(Color("327eae"),day)
		reference_env.fog_light_color=horizon
		reference_env.fog_light_energy=0.47+0.42*day
		scene.apply_atmosphere_if_changed(sky,env,day,horizon)
		check(sky.sky_horizon_color==reference_sky.sky_horizon_color and sky.ground_horizon_color==reference_sky.ground_horizon_color and sky.ground_bottom_color==reference_sky.ground_bottom_color and sky.sky_top_color==reference_sky.sky_top_color and env.fog_light_color==reference_env.fog_light_color and env.fog_light_energy==reference_env.fog_light_energy,"exact unchanged values")
		for i in 5:check(scene.apply_atmosphere_if_changed(sky,env,day,horizon)==0,"unchanged frame performs zero setter calls")
		env.fog_light_energy=0.91
		check(scene.apply_atmosphere_if_changed(sky,env,day,horizon)==1 and env.fog_light_energy==reference_env.fog_light_energy,"external district fog update still corrected")
	print("ATMOSPHERE_GUARD failures=",failed)
	quit(failed)
