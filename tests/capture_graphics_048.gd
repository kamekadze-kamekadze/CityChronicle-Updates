extends SceneTree
var output: String
func _initialize():
	output = OS.get_environment("CC048_CAPTURE")
	if DisplayServer.get_name() == "headless" or not output.is_absolute_path() or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func shot(game, title: String, minute: int, frames: int):
	var snapshot: Dictionary = game.latest.duplicate()
	snapshot.minutes = minute
	game.show_world(snapshot)
	game.district.update(game, minute, str(game.me.get("place", "")))
	if is_instance_valid(game.home_view) and is_instance_valid(game.home_view.flat):
		game.latest.minutes = minute
		game.home_view.flat.refresh_room_state()
	for _i in range(6): await process_frame
	var values: Array[float] = []
	var draws: Array[float] = []
	var tris: Array[float] = []
	var previous := Time.get_ticks_usec()
	print("CAPTURE measuring ", title)
	for _i in range(frames):
		await process_frame
		var now := Time.get_ticks_usec()
		values.append((now - previous) / 1000.0)
		previous = now
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		tris.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var frame := root.get_texture().get_image()
	if frame == null or frame.save_png(output.path_join(title + ".png")) != OK:
		print("FAIL capture ", title)
		quit(3)
		return
	var measure := FileAccess.open(output.path_join(title + ".json"), FileAccess.WRITE)
	measure.store_string(JSON.stringify({"frame_ms": values, "draws": draws, "primitives": tris, "static": OS.get_static_memory_usage(), "video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED), "renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(), "camera": str(game.camera.global_transform)}))
	print("PASS visual ", title, " ", RenderingServer.get_current_rendering_method(), " ", RenderingServer.get_video_adapter_name())

func run():
	DirAccess.make_dir_recursive_absolute(output)
	print("CAPTURE begin ", output)
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	print("CAPTURE world opened")
	var host = game.host_server
	game.tracking = false
	game.yaw = -0.12
	game.pitch = 0.57
	game.camera.size = 14.5
	game.focus = Vector3(0.2, 1.65, 1.5)
	await process_frame
	game.set_process(false)
	game.graphics_settings.choose("medium")
	var hours := [12] if OS.get_environment("CC048_QUICK") == "1" else [7, 12, 18, 22]
	for hour in hours:
		await shot(game, "city_%02d" % hour, hour * 60, 24)
	for preset in ([] if hours.size() == 1 else game.graphics_settings.PRESETS.keys()):
		game.graphics_settings.choose(preset)
		await shot(game, "city_" + preset, 12 * 60, 24)
	game.graphics_settings.choose("medium")
	var original_camera: Transform3D = game.camera.global_transform
	game.camera.position = Vector3(3.0, 2.5, 15.6)
	game.camera.look_at(Vector3(-1.4, 6.0, -2.2))
	for hour in ([18] if hours.size() == 1 else [7, 12, 18, 22]):
		await shot(game, "sky_%02d" % hour, hour * 60, 12)
	game.camera.global_transform = original_camera
	var owner: String = host.owner
	host.request({"key":owner,"seq":int(host.world.players[owner].seq) + 1,"action":"test_cash_30"})
	game.show_world(host.request({"key":owner,"seq":int(host.world.players[owner].seq) + 1,"action":"estate:rent:1"}))
	game.sync_apartment()
	await process_frame
	await process_frame
	if not is_instance_valid(game.home_view) or not is_instance_valid(game.home_view.flat):
		print("FAIL apartment not visible"); quit(2); return
	for hour in [7, 12, 18, 22]:
		await shot(game, "flat_%02d" % hour, hour * 60, 24)
	quit()
