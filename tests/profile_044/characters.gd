extends SceneTree
# Real graphical render in an isolated QA stage, not a gameplay FPS benchmark.
const Game = preload("res://main.gd")
var fixture: Node3D
var scene := Node3D.new()
var stage := Node3D.new()
var lens := Camera3D.new()
var log_file: FileAccess

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-044-Render":
		quit(2)
		return
	log_file = FileAccess.open("user://metrics.log", FileAccess.WRITE)
	if not log_file:
		quit(2)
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
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("142733")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d7e9ff")
	environment.ambient_light_energy = 0.42
	world.environment = environment
	scene.add_child(world)
	for light in [Vector3(-35, -25, 0), Vector3(-15, 145, 0)]:
		var sun := DirectionalLight3D.new()
		scene.add_child(sun)
		sun.rotation_degrees = light
		sun.light_energy = 0.75
	for qty in [1, 5, 10, 20, 50, 100]:
		await sample(qty, "medium")
	if fixture.get("graphics_settings") != null:
		for mode in ["low", "high"]: await sample(10, mode)
	scene.free()
	quit()

func sample(quantity: int, mode: String) -> void:
	for node in stage.get_children(): node.free()
	fixture.graphics_settings.choose(mode)
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = 2.25 if quantity == 1 else 3.1 + sqrt(quantity) * 0.85
	lens.position = Vector3(0.05, 1.38, 3.35) if quantity == 1 else Vector3(0.05, 5.0, 8.4)
	lens.look_at(Vector3(0, 0.91, 0.0))
	var start := Time.get_ticks_usec()
	var per_row := ceili(sqrt(quantity))
	for i in range(quantity):
		var style := [i % 2, i % 3, i % 4, i % 4, i % 3, 0, 0, 0]
		var actor: Node3D = fixture.person("", i % 3, style)
		actor.reparent(stage)
		if quantity != 1:
			actor.position = Vector3((i % per_row - (per_row - 1) * 0.5) * 0.87, 0.0, -float(i / per_row) * 0.88)
		var visual := actor.get_node_or_null("CharacterVisual")
		if visual: visual.refresh_now()
	var create_ms := (Time.get_ticks_usec() - start) / 1000.0
	for i in range(3): await RenderingServer.frame_post_draw
	var label := "%s_%d" % [mode, quantity]
	if quantity in [1, 20] or mode != "medium":
		root.get_texture().get_image().save_png("user://%s.png" % label)
	var samples: Array[float] = []
	var calls := 0.0
	var primitives := 0.0
	var mem := 0
	start = Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < 1500000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now-last)/1000.0)
		last = now
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		mem = maxi(mem, OS.get_static_memory_usage())
	samples.sort()
	var tail_count := maxi(1, ceili(samples.size() * 0.01))
	var tail_ms := 0.0
	for i in range(samples.size() - tail_count, samples.size()): tail_ms += samples[i]
	var row := JSON.stringify({
		"scene": label, "count": quantity, "samples": samples.size(), "mode": mode,
		"fps": samples.size() * 1000000.0 / (last-start), "low_1_fps": 1000.0*tail_count/tail_ms,
		"p95_ms": samples[ceili(samples.size()*0.95)-1], "draw_calls": calls / samples.size(),
		"primitives": primitives / samples.size(), "godot_peak_static_bytes": mem, "create_ms": create_ms
	})
	print(row)
	log_file.store_line(row)
	log_file.flush()
