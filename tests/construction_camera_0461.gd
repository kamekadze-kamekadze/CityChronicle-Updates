extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		print("FAIL ", label)

func run() -> void:
	if not ResourceLoader.exists("res://construction_camera_0461.gd"):
		print("FAIL no dedicated construction camera")
		quit(1)
		return
	var camera = load("res://construction_camera_0461.gd").new()
	root.add_child(camera)
	await process_frame
	check(camera.camera.position.y > 0, "perspective camera clears terrain")
	var start_distance: float = camera.distance
	var start_yaw: float = camera.yaw
	camera.touch_down(4, Vector2(24, 24))
	camera.touch_down(8, Vector2(124, 24))
	camera.touch_motion(8, Vector2(165, 44))
	check(camera.distance < start_distance, "pinch zooms in")
	check(not is_equal_approx(start_yaw, camera.yaw), "twist rotates camera")
	camera.touch_up(4)
	camera.touch_up(8)
	camera.set_top(true)
	check(camera.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "true top view")
	camera.pan(Vector2(100000, 100000))
	check(camera.target.x >= -1 and camera.target.x <= 16 and camera.target.z >= -5 and camera.target.z <= 7, "bounded panning")
	camera.zoom(0.0001)
	check(camera.distance >= 4, "near zoom bound")
	camera.zoom(1000.0)
	check(camera.distance <= 30, "far zoom bound")
	camera.set_floor(1)
	check(is_equal_approx(camera.target.y, 2.6) and camera.camera.position.y > camera.target.y, "switch floor without descending below it")
	camera.reset_view()
	check(camera.target.x == 7.5 and camera.target.z == 1.0, "recenter preview")
	camera.queue_free()
	await process_frame
	if failures == 0: print("PASS Android construction camera gestures and bounds")
	quit(failures)
