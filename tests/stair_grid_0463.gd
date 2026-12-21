extends SceneTree
## Render-output assertions run only with a real Compatibility context.
## In headless mode verifies viewport sizing, draw lifecycle, cell assignments and route picking.
const Preview = preload("res://construction_camera_0461.gd")
const Lots = preload("res://lots.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL " + what)

func run() -> void:
	var camera_view = Preview.new()
	camera_view.high_detail = true
	camera_view.size = Vector2(480, 300)
	root.add_child(camera_view)
	await process_frame
	var cells: Array[Vector2i] = [Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3), Vector2i(10, 3)]
	var plan: String = Lots.rect(9, 7)
	camera_view.set_plan(plan, plan, cells, true)
	await process_frame
	var a = camera_view.viewport.get_instance_id()
	check(camera_view.viewport.size == Vector2i(480, 300), "phone-sized grid renders without forced half-resolution")
	check(camera_view.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "no nearest-neighbor upsampling")
	var floor_grid: MultiMeshInstance3D = camera_view.viewport.get_node_or_null("GridAndStructure")
	check(is_instance_valid(floor_grid), "depth-tested procedural cells use the existing batched geometry")
	var points: Array[Vector2i] = []
	camera_view.cell_selected.connect(func(cell: Vector2i): points.append(cell))
	camera_view.placement_enabled = true
	for top in [false, true]:
		camera_view.set_top(top)
		for direction in [0.0, 0.78, -0.91]:
			camera_view.rotate(direction)
			camera_view.zoom(0.96)
			var p: Vector2 = camera_view.camera.unproject_position(Vector3(7.5, 0.0, 3.5))
			p *= camera_view.size / Vector2(camera_view.viewport.size)
			camera_view.tap_possible = true
			camera_view.tap_origin = p
			camera_view._finish_tap(p)
	check(points.size() == 6 and points.count(Vector2i(7, 3)) == 6, "grid picks same cell through zoom and yaw")
	camera_view.size = Vector2(768, 300)
	await process_frame
	var before_threshold: int = camera_view.viewport.size.x
	camera_view.size = Vector2(769, 300)
	await process_frame
	check(camera_view.viewport.size.x >= before_threshold, "adding one pixel does not halve viewport resolution")
	camera_view.size = Vector2(1920, 1200)
	await process_frame
	check(camera_view.viewport.size.x <= 1024 and camera_view.viewport.size.y <= 640, "large previews have bounded raster cost")
	check(camera_view.viewport.get_instance_id() == a, "resizing and camera changes reuse viewport")
	camera_view.size = Vector2(480, 300)
	await process_frame
	check(camera_view.viewport.size == Vector2i(480, 300), "back to native resolution at phone size")
	if is_instance_valid(floor_grid):
		var mm := floor_grid.multimesh
		check(mm.use_colors and mm.use_custom_data and mm.mesh.surface_get_material(0) is ShaderMaterial, "cells share one procedural batch")
		for status in [Color("66e7ac"), Color("ff716c"), Color("ffcf71")]:
			camera_view.set_stair_tint(status)
			var count := 0
			for item in camera_view._grid_draw_items():
				if Color(item[1]).is_equal_approx(status): count += 1
			check(count == cells.size(), "exact route highlighted only once per floor cell: " + status.to_html())
		camera_view.set_floor(1)
		var positions := {}
		for item in camera_view._grid_draw_items():
			var origin: Vector3 = item[0].origin
			check(origin.y < 0.10 or (origin.y > 2.5 and origin.y < 2.7), "surfaces remain tied to floor elevations")
			var slot := Vector3i(floori(origin.x), roundi(origin.y / 2.6), floori(origin.z))
			check(not positions.has(slot), "one opaque surface per tile and floor")
			positions[slot] = true
		camera_view.set_floor(0)
		camera_view.set_plan(plan, plan, [], false)
		for item in camera_view._grid_draw_items():
			check(not Color(item[1]).is_equal_approx(Color("ffcf71")), "cancel clears warning footprint")
		camera_view.set_plan(plan, plan, cells, true)
		camera_view.set_stair_tint(Color("66e7ac"))
		camera_view.set_top(false)
		camera_view.reset_view()
	var args := OS.get_cmdline_user_args()
	if args.size() == 1 and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var capture: Image = root.get_texture().get_image()
		check(not capture.is_empty() and capture.save_png(args[0]) == OK, "captured rendered frame")
	if failures == 0: print("PASS stair grid native preview, batch, status, camera and picking")
	quit(0 if failures == 0 else 1)
