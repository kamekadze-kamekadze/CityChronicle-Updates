extends SceneTree
const Game = preload("res://main.gd")
var fixture
var scene = Node3D.new()
var stage = Node3D.new()
var lens = Camera3D.new()

func _initialize():
	run.call_deferred()

func run():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-0442-Render" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	if OS.get_cmdline_user_args().has("world"):
		await world_run()
		return
	fixture = Game.new()
	root.add_child(scene)
	scene.add_child(fixture)
	fixture.hide()
	fixture.ui.hide()
	fixture.set_process(false)
	fixture.set_physics_process(false)
	scene.add_child(stage)
	scene.add_child(lens)
	lens.current = true
	var world = WorldEnvironment.new()
	var environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("142733")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d7e9ff")
	environment.ambient_light_energy = 0.60
	world.environment = environment
	scene.add_child(world)
	var sun = DirectionalLight3D.new()
	scene.add_child(sun)
	sun.rotation_degrees = Vector3(-35, -25, 0)
	if OS.get_cmdline_user_args().has("scale"):
		for qty in [1, 5, 10, 20, 50, 100]: await load_run(qty)
	else:
		await motion_run()
	scene.free()
	quit()

func actor_for(i):
	var actor = fixture.person("", i % 3, [0, 0, 1, 0, 0, 0, 0, 0])
	actor.reparent(stage)
	return actor

func rig(actor):
	return actor.get_node_or_null("CharacterVisual")

func select_motion(actor, motion):
	var visual = rig(actor)
	if visual:
		visual.explicit_motion = motion
		visual.explicit_speed = 3.0 if motion == "walk" else 0.0

func aim(pos, look, size):
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = size
	lens.position = pos
	lens.look_at(look)

func motion_run():
	var actor = actor_for(0)
	var views = {"front": Vector3(0, 1.3, 3.8), "side": Vector3(3.8, 1.3, 0), "back": Vector3(0, 1.3, -3.8)}
	for view in views:
		aim(views[view], Vector3(0, 0.95, 0), 2.5)
		select_motion(actor, "idle")
		for i in range(3): await RenderingServer.frame_post_draw
		select_motion(actor, "walk")
		var clips = {}
		var trace = {}
		for i in range(23):
			await RenderingServer.frame_post_draw
			grab("walk_%s_%02d" % [view, i])
			sample_limbs(actor, trace)
			for anim in actor.find_children("*", "AnimationPlayer", true, false):
				var clip = str(anim.current_animation)
				clips[clip] = true
		print("POSE ", JSON.stringify({"mode": "walk", "view": view, "clips": clips.keys(), "actor_position": str(actor.position), "ranges_m": limb_range(trace)}))
	select_motion(actor, "idle")
	for i in range(6):
		await RenderingServer.frame_post_draw
		grab("stop_%02d" % i)

func sample_limbs(actor, trace):
	var visual = rig(actor)
	if visual == null: return
	var skeletons = visual.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty(): return
	var skeleton = skeletons[0]
	for bone_name in ["hand.L", "hand.R", "foot.L", "foot.R"]:
		var bone = skeleton.find_bone(bone_name)
		if bone == -1: continue
		if not trace.has(bone_name): trace[bone_name] = []
		trace[bone_name].append(skeleton.get_bone_global_pose(bone).origin)

func limb_range(trace):
	var ranges = {}
	for bone_name in trace:
		var points = trace[bone_name]
		var span = 0.0
		for a in points:
			for b in points: span = maxf(span, a.distance_to(b))
		ranges[bone_name] = span
	return ranges

func grab(name):
	root.get_texture().get_image().save_png("user://" + name + ".png")

func load_run(quantity):
	for node in stage.get_children(): node.free()
	var width = ceili(sqrt(quantity))
	aim(Vector3(0.05, 5.0, 8.4), Vector3(0, 0.9, -width * 0.35), 3.1 + sqrt(quantity) * 0.92)
	for i in range(quantity):
		var actor = actor_for(i)
		actor.position = Vector3((i % width - (width - 1) * 0.5) * 0.87, 0, -float(i / width) * 0.88)
		select_motion(actor, "walk")
	for i in range(2): await RenderingServer.frame_post_draw
	await measure("rig_load_" + str(quantity), stage)

func measure(label, scope):
	var times: Array[float] = []
	var draws = 0.0
	var memory = OS.get_static_memory_usage()
	var animators = 0
	var start = Time.get_ticks_usec()
	var last = start
	while times.size() < 4 or (times.size() < 16 and Time.get_ticks_usec() - start < 900000):
		await RenderingServer.frame_post_draw
		var now = Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		memory = maxi(memory, OS.get_static_memory_usage())
		var count = 0
		for animator in scope.find_children("*", "AnimationPlayer", true, false):
			if animator.is_playing(): count += 1
		animators = maxi(animators, count)
	times.sort()
	print("PROFILE ", JSON.stringify({"scene": label, "frames": times.size(), "wall_fps": times.size()*1000000.0/(last-start),
		"p95_ms": times[ceili(times.size()*0.95)-1], "avg_draws": draws/times.size(), "static_bytes": memory,
		"playing_animators": animators}))

func world_run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.capital.select(2)
	game.nickname.text = "QA 0.4.4.2"
	game.tutorial = false
	game.open_world(false)
	if not game.running or game.me.is_empty():
		quit(3)
		return
	game.camera.size = 8.0
	for i in range(4): await RenderingServer.frame_post_draw
	await measure("live_street_idle", game)
	var actor = game.people[game.me.id]
	var origin = actor.position
	var first = game.roads.nearest(Vector2(origin.x + 3.0, origin.z))
	var second = game.roads.nearest(Vector2(origin.x + 3.0, origin.z + 3.0))
	game.command("go:%d:%d" % [first.x, first.y])
	game.command("go:%d:%d" % [second.x, second.y])
	var clips = {}
	var world_limbs = {}
	var moving_frames = 0
	for i in range(34):
		await RenderingServer.frame_post_draw
		grab("street_%02d" % i)
		if not Array(actor.get_meta("path", [])).is_empty():
			moving_frames += 1
			var visual = rig(actor)
			if visual: clips[str(visual.clip)] = clips.get(str(visual.clip), 0) + 1
			sample_limbs(actor, world_limbs)
	var street_distance = actor.position.distance_to(origin)
	print("WORLD ", JSON.stringify({"walk_finished": Array(actor.get_meta("path", [])).is_empty(), "distance": actor.position.distance_to(origin), "moving_frames": moving_frames, "clips_while_moving": clips, "ranges_m": limb_range(world_limbs)}))
	var result = game.host_server.request({"key": game.host_server.owner, "seq": int(game.me.seq) + 1, "action": "estate:rent:1"})
	if result.get("me", {}).get("room", 0) != 1:
		quit(4)
		return
	game.show_world(result)
	for i in range(5): await RenderingServer.frame_post_draw
	if not is_instance_valid(game.home_view):
		quit(5)
		return
	var flat = game.home_view.flat
	await measure("live_apartment_idle", game)
	var started = flat.perform(0, "rest")
	var pose = false
	var deadline = Time.get_ticks_msec() + 26000
	var index = 0
	while started and flat.doing != "" and Time.get_ticks_msec() < deadline:
		await RenderingServer.frame_post_draw
		grab("apartment_%02d" % index)
		index += 1
		pose = pose or (flat.path.is_empty() and flat.timer > 0.1)
	print("WORLD ", JSON.stringify({"rest_started": started, "rest_pose": pose, "rest_finished": flat.doing == ""}))
	var outcome = 0 if started and pose and flat.doing == "" and moving_frames > 0 and street_distance > 0.5 else 6
	current_scene = null
	game.queue_free()
	for i in range(3): await process_frame
	quit(outcome)
