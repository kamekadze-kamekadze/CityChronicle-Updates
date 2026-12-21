extends SceneTree
## Run on both trees with the same renderer, resolution, and command-line options.
const Editor = preload("res://construction_editor_0461.gd")
const Preview = preload("res://construction_camera_0461.gd")
const Lots = preload("res://lots.gd")
const SIZES := [Vector2(768, 300), Vector2(769, 300), Vector2(970, 420)]

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() != 1 or DisplayServer.get_name() == "headless":
		quit(2)
		return
	run.call_deferred()

func save_image(image: Image, name: String) -> bool:
	return not image.is_empty() and image.save_png(OS.get_cmdline_user_args()[0].path_join(name)) == OK

func run() -> void:
	var ui = Editor.new()
	root.add_child(ui)
	ui.configure(Lots.plan(Lots.rect(7, 8)), {}, 100000)
	ui.size = Vector2(960, 500)
	await process_frame
	ui.place_anchor(Vector2i(7, 5))
	for _i in 4:
		await RenderingServer.frame_post_draw
	if not save_image(root.get_texture().get_image(), "stair_toolbar.png"):
		quit(3)
		return
	ui.queue_free()
	await process_frame

	var view = Preview.new()
	if "high_detail" in view:
		view.high_detail = true
	root.add_child(view)
	var plan: String = Lots.rect(9, 7)
	view.set_plan(plan, plan, [Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3), Vector2i(10, 3)], true)
	var measurements: Array = []
	for surface_size in SIZES:
		view.size = surface_size
		view.reset_view()
		for _i in 4:
			await RenderingServer.frame_post_draw
		if not save_image(root.get_texture().get_image().get_region(Rect2i(Vector2i.ZERO, Vector2i(view.size))),
			"stair_grid_%d.png" % int(surface_size.x)):
			quit(4)
			return
		var samples: Array[float] = []
		var draws: Array[int] = []
		for i in 84:
			# Small, repeatable alternating rotation; render every submitted preview frame.
			var start := Time.get_ticks_usec()
			view.rotate(0.012 if i % 2 == 0 else -0.012)
			await RenderingServer.frame_post_draw
			if i >= 12:
				samples.append(float(Time.get_ticks_usec() - start) / 1000.0)
				draws.append(view.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,
					Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		samples.sort()
		draws.sort()
		var actual: Vector2i = view.viewport.size
		measurements.append({"display": [int(surface_size.x), int(surface_size.y)],
			"viewport": [actual.x, actual.y], "frames": samples.size(),
			"median_ms": samples[samples.size() / 2], "p95_ms": samples[ceili(samples.size() * 0.95) - 1],
			"median_viewport_draws": draws[draws.size() / 2]})
	var file := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("stairs_measurements.json"), FileAccess.WRITE)
	if file == null:
		quit(5)
		return
	file.store_string(JSON.stringify(measurements, "  ") + "\n")
	print("PASS captured actual rendered staircase controls and preview")
	quit()
