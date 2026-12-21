extends SceneTree
const Before = preload("res://benchmark/character_482.gd")
const After = preload("res://benchmark/character_483.gd")
var path := OS.get_environment("CC483_CHARACTER_CAP")
var renderer := ""
var world := Node3D.new()
var camera := Camera3D.new()
func _initialize(): run.call_deferred()
func run():
	renderer = RenderingServer.get_current_rendering_method()
	if not path.is_absolute_path() or DisplayServer.get_name() == "headless":
		print("FAIL display and capture directory are required"); quit(2); return
	root.add_child(world)
	world.add_child(camera)
	camera.fov = 36
	camera.near = .035
	camera.current = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#536779")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#f0e0d1")
	env.environment.ambient_light_energy = .66
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24,-28,0)
	sun.light_energy = .90
	world.add_child(sun)
	var bounds := Vector3(0,1.626,0.018)
	var offset := Vector3(.045,.025,.422)
	camera.position = bounds + offset
	camera.look_at(bounds)
	var actor := Before.build(true)
	world.add_child(actor)
	if not await shot("stand-old"):
		quit(1);return
	actor.queue_free()
	for p in range(6):
		var art := After.build(p > 1)
		world.add_child(art)
		root.scaling_3d_scale = [0.62,0.74,0.85,0.94,1.0,1.15][p]
		root.msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_DISABLED,Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_2X,Viewport.MSAA_4X][p]
		camera.position = bounds + offset
		camera.look_at(bounds)
		if not await shot("stand-tier%d" % p):
			quit(1);return
		if p == 5:
			var crown := Vector3(0,1.683,-.032)
			camera.position = crown + Vector3(.029,.471,.119)
			camera.look_at(crown)
			if not await shot("stand-crown"):
				quit(1);return
		art.queue_free()
	quit(0)
func shot(name: String) -> bool:
	for frame in range(5):
		await process_frame
	var img := root.get_texture().get_image()
	var ok := img != null and img.save_png(path.path_join(renderer+"-"+name+".png")) == OK
	print("PASS" if ok else "FAIL"," isolated ",renderer," ",name)
	return ok
