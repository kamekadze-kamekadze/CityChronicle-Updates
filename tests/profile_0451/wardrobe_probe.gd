extends SceneTree
const Game = preload("res://main.gd")
const ROLES = ["barista","courier","clerk","office","cleaner"]
var scene := Node3D.new()
var stage := Node3D.new()
var lens := Camera3D.new()
var fixture
func _initialize():
	run.call_deferred()
func run():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	root.add_child(scene)
	fixture = Game.new()
	scene.add_child(fixture)
	fixture.hide()
	fixture.ui.hide()
	fixture.set_process(false)
	fixture.set_physics_process(false)
	scene.add_child(stage)
	scene.add_child(lens)
	lens.current = true
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("253946")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e3f4ff")
	environment.ambient_light_energy = 0.68
	world.environment = environment
	scene.add_child(world)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-35, 14, 0)
	lamp.light_energy = 1.15
	scene.add_child(lamp)
	if OS.get_cmdline_user_args().has("scale"):
		for qty in [1,5,10,20,50,100]:
			await scaled(qty, false)
			await scaled(qty, true)
	else:
		await gallery()
	scene.free()
	quit()
func dress(id: int, role: String, lod: int):
	var actor = fixture.person("", id % 3, [id % 2, id % 3, 1, 0, id % 3, 0, 0, 0], 24, role)
	actor.reparent(stage, false)
	var rig = actor.get_node("CharacterVisual")
	rig.override_level = lod
	rig.refresh_now()
	return actor
func aim(at: Vector3, target: Vector3, size: float):
	lens.size = size
	lens.position = at
	lens.look_at(target)
func gallery():
	# A controlled render of actual game meshes, clothing and animation. It
	# supplements the separate live cafe demo; it is not an artist mock-up.
	for role in ROLES:
		for lod in [0, 2]:
			var item = dress(0, role, lod)
			var rig = item.get_node("CharacterVisual")
			for entry in [["front", Vector3(0,1.13,3.7)], ["side",Vector3(3.7,1.13,0)], ["back",Vector3(0,1.13,-3.7)]]:
				aim(entry[1], Vector3(0,0.95,0), 2.12)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://%s_%d_%s.png" % [role,lod,entry[0]])
			if lod == 0:
				aim(Vector3(1.75,1.25,3.7),Vector3(0,.95,0),2.12)
				for spec in [["walk",1.65],["run",3.25]]:
					rig.explicit_motion = spec[0]
					rig.explicit_speed = spec[1]
					for j in range(6):
						await RenderingServer.frame_post_draw
						root.get_texture().get_image().save_png("user://%s_%s_%d.png" % [role,spec[0],j])
			item.free()
		var civilian = dress(0, "", 0)
		aim(Vector3(0,1.13,3.7),Vector3(0,.95,0),2.12)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://%s_off.png" % role)
		civilian.free()
	print("GALLERY 5 roles")
func scaled(qty: int, work: bool):
	for node in stage.get_children(): node.free()
	var width := ceili(sqrt(qty))
	var t := Time.get_ticks_usec()
	aim(Vector3(0,4,9.5), Vector3(0,.92,-width*.30), 2.7 + sqrt(qty)*0.91)
	for i in range(qty):
		var actor = dress(i, ROLES[i % 5] if work else "", 2)
		actor.position = Vector3((i % width - (width - 1)*0.5)*.81,0,-float(i / width)*0.88)
		actor.get_node("CharacterVisual").explicit_motion = "walk"
		actor.get_node("CharacterVisual").explicit_speed = 1.65
	var create_time := (Time.get_ticks_usec() - t) / 1000.0
	for i in range(3): await RenderingServer.frame_post_draw
	var total := 0.0
	var draws := 0.0
	var triangles := 0.0
	var times: Array[float] = []
	t = Time.get_ticks_usec()
	for i in range(12):
		await RenderingServer.frame_post_draw
		var next := Time.get_ticks_usec()
		var sample := (next - t) / 1000.0
		t = next
		total += sample
		times.append(sample)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	times.sort()
	var moving := 0
	for actor in stage.get_children():
		if actor.get_node("CharacterVisual").clip == "walk": moving += 1
	var switch_ms := -1.0
	if qty == 1:
		t = Time.get_ticks_usec()
		stage.get_child(0).free()
		var opposite = dress(0, "" if work else "barista", 2)
		opposite.free()
		switch_ms = (Time.get_ticks_usec() - t)/1000.0
	print("RIGPROFILE " + JSON.stringify({"count":qty,"uniform":work,"fps":12000/total,"mean_ms":total/12,"p95_ms":times[11],"dc":draws/12,"triangles":triangles/12,"static_bytes":OS.get_static_memory_usage(),"create_ms":create_time,"switch_ms":switch_ms,"animators":moving}))
