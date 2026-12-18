extends SceneTree
# Software render only; app data must be a fresh isolated QA namespace.
var game
var evidence: FileAccess

func record(line: String):
	print(line)
	evidence.store_line(line)
	evidence.flush()

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-043" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func open_and_sample(label: String, action: Callable):
	var start := Time.get_ticks_usec()
	action.call()
	var call_ms := (Time.get_ticks_usec() - start) / 1000.0
	await RenderingServer.frame_post_draw
	var first_ms := (Time.get_ticks_usec() - start) / 1000.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png("user://" + label + ".png")
	if err != OK:
		push_error("screenshot write failed: " + label)
		quit(12)
	var begin := Time.get_ticks_usec()
	var last := begin
	var samples: Array[float] = []
	var draw_calls := 0.0
	var max_memory := 0
	while Time.get_ticks_usec() - begin < 3000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - last) / 1000.0)
		last = now
		draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		max_memory = maxi(max_memory, OS.get_static_memory_usage())
	samples.sort()
	var ui_nodes := 0
	var todo := [game.ui]
	while not todo.is_empty():
		var node = todo.pop_back()
		ui_nodes += 1
		todo.append_array(node.get_children())
	record("PROFILE " + JSON.stringify({
		"scene": label, "width": root.size.x, "height": root.size.y, "samples": samples.size(),
		"call_ms": call_ms, "first_post_draw_ms": first_ms,
		"fps": samples.size() * 1000000.0 / (last - begin),
		"p95_ms": samples[clampi(ceili(samples.size() * 0.95) - 1, 0, samples.size() - 1)],
		"draw_calls": draw_calls / samples.size(), "ui_nodes": ui_nodes, "godot_peak_static_bytes": max_memory}))

func run():
	evidence = FileAccess.open("user://metrics.log", FileAccess.WRITE)
	if evidence == null:
		quit(13)
		return
	var start := Time.get_ticks_usec()
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	record("LOAD_MS " + JSON.stringify({"scene_ready": (Time.get_ticks_usec() - start) / 1000.0}))
	game.get("graphics_settings").choose("low")
	await open_and_sample("menu", func(): game.screen("main"))
	await open_and_sample("settings", func(): game.screen("options"))
	game.capital.select(2)
	game.nickname.text = "QA 0.4.3"
	game.tutorial = false
	await open_and_sample("hud", func(): game.open_world(false))
	if not game.running or game.me.is_empty():
		quit(3)
		return
	await open_and_sample("phone", func(): game.open_mobile())
	if not is_instance_valid(game.mobile) or not game.mobile.visible:
		quit(4)
		return
	# Family sample uses a synthetic household on the isolated client only.
	game.me.household = {"id": "qa", "other": {"name": "Елена", "age": 27, "look": 1, "style": [], "cash": 0, "savings": 0},
		"activity": "Дома", "stage": 3, "love": 43, "fund": 100, "due": 0, "upset": false,
		"children": [{"name": "Саша", "born": 0, "look": 0, "style": []}], "memory": []}
	await open_and_sample("family", func(): game.mobile.house(0))
	game.me.erase("household")
	game.mobile.hide()
	await process_frame
	await process_frame
	await open_and_sample("estate", func(): game.real_estate(1, true))
	for child in game.ui.get_children():
		if child is Window and child.get_script() == load("res://estate.gd"): child.hide()
	await process_frame
	var id = game.host_server.owner
	var seq := int(game.me.seq) + 1
	var result = game.host_server.request({"key": id, "seq": seq, "action": "estate:rent:1"})
	if result.get("me", {}).get("room", 0) != 1:
		push_error("fixture apartment rent failed")
		quit(5)
		return
	start = Time.get_ticks_usec()
	game.show_world(result)
	record("LOAD_MS " + JSON.stringify({"apartment_call": (Time.get_ticks_usec() - start) / 1000.0}))
	await RenderingServer.frame_post_draw
	if not is_instance_valid(game.home_view):
		push_error("fixture apartment not rendered")
		quit(6)
		return
	await open_and_sample("catalog", func(): game.home_view.catalog(0))
	quit()
