extends SceneTree
# Baseline, not a device benchmark. Run with a real display or software Xorg,
# never --headless if reporting rendering metrics.
var game

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-042" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func percentile(samples: Array[float], q: float) -> float:
	return samples[clampi(ceili(samples.size() * q) - 1, 0, samples.size() - 1)]

func measure(label):
	var begin = Time.get_ticks_msec()
	var frames = 0
	var draw_calls = 0.0
	var elapsed = 0.0
	var triangles := 0.0
	var samples: Array[float] = []
	var longest = 0.0
	var last = Time.get_ticks_usec()
	while Time.get_ticks_msec() - begin < 6000:
		await process_frame
		var dt = game.get_process_delta_time()
		var now = Time.get_ticks_usec()
		samples.append((now - last) / 1000.0)
		longest = maxf(longest, samples.back())
		last = now
		elapsed += dt
		draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		frames += 1
	var count = 0
	var multimesh = 0
	var materials = {}
	var todo = [game]
	while not todo.is_empty():
		var node = todo.pop_back()
		if node is MeshInstance3D:
			count += 1
			for i in range(node.get_surface_override_material_count()):
				var material = node.get_active_material(i)
				if material: materials[material.get_instance_id()] = true
		elif node is MultiMeshInstance3D: multimesh += 1
		todo.append_array(node.get_children())
	samples.sort()
	print("PROFILE ", JSON.stringify({"scene": label, "driver": DisplayServer.get_name(), "frames": frames,
		"width": root.size.x, "height": root.size.y, "wall_ms": Time.get_ticks_msec() - begin, "fps": 1000.0 * frames / maxi(1, Time.get_ticks_msec() - begin), "max_frame_ms": longest, "mean_draw_calls": draw_calls / frames,
		"mesh_nodes": count, "multimesh_nodes": multimesh, "unique_mesh_materials": materials.size(),
		"scene_nodes": get_node_count(), "triangles": triangles / frames,
		"p95_ms": percentile(samples, 0.95), "p99_ms": percentile(samples, 0.99),
		"one_percent_low": 1000 / percentile(samples, 0.99),
		"godot_static_bytes": OS.get_static_memory_usage(),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"visual_npc": game.boulevard.crowd.count}))

func run():
	var startup := Time.get_ticks_usec()
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	print("START_MS ", (Time.get_ticks_usec() - startup) / 1000.0)
	var mode := OS.get_cmdline_user_args()[0]
	if mode != "baseline":
		game.get("graphics_settings").choose(mode)
	game.capital.select(2)
	game.nickname.text = "QA 0.4.2"
	game.tutorial = false
	var enter_city := Time.get_ticks_usec()
	game.open_world(false)
	print("CITY_MS ", (Time.get_ticks_usec() - enter_city) / 1000.0)
	if not game.running or game.me.is_empty():
		quit(3)
		return
	var rails = 0
	var materials = {}
	for node in game.district.roofs.home.get_children():
		if node is MeshInstance3D and node.material_override.albedo_color == Color("29434a"):
			rails += 1
			materials[node.material_override.get_instance_id()] = true
	print("BALCONY_RAILS ", rails, " MATERIALS ", materials.size())
	if "--require-rail-share" in OS.get_cmdline_user_args() and (rails != 64 or materials.size() != 1):
		print("FAIL static rails should share one material")
		quit(6)
		return
	await create_timer(2.0).timeout
	await measure("city")
	root.get_texture().get_image().save_png("user://city.png")
	var id = game.host_server.owner
	var result = game.host_server.request({"key": id, "seq": 1, "action": "estate:rent:1"})
	if result.get("me", {}).get("room", 0) != 1:
		print("FAIL fixture apartment rent")
		quit(4)
		return
	var enter_apt := Time.get_ticks_usec()
	game.show_world(result)
	print("APT_MS ", (Time.get_ticks_usec() - enter_apt) / 1000.0)
	await create_timer(2.0).timeout
	if not is_instance_valid(game.home_view):
		print("FAIL fixture apartment was not rendered")
		quit(5)
		return
	await measure("apartment")
	root.get_texture().get_image().save_png("user://apartment.png")
	var apartment = game.home_view
	var initial_icons = []
	var visit = 0
	for group in [0, 1, 0]:
		var begin = Time.get_ticks_usec()
		apartment.catalog(group)
		var rebuild_ms = (Time.get_ticks_usec() - begin) / 1000.0
		await RenderingServer.frame_post_draw
		var icons = []
		var painted = 0
		var reused = 0
		for node in apartment.bottom.get_children():
			if not node is Button or node.icon == null: continue
			icons.append(node.icon.get_instance_id())
			if initial_icons.has(node.icon.get_instance_id()): reused += 1
			var img = node.icon.get_image()
			if img != null and not img.is_empty() and img.get_used_rect().has_area(): painted += 1
		if visit == 0: initial_icons = icons
		print("CATALOG ", JSON.stringify({"visit": visit, "group": group, "rebuild_ms": rebuild_ms,
			"icons": icons.size(), "painted": painted, "reused_from_first": reused}))
		visit += 1
	root.get_texture().get_image().save_png("user://catalog.png")
	quit()
