extends SceneTree
## Actual playable main scene, fixed location/camera/time plus matching old/current
## rendering presets. Uses a throwaway profile only; no Android FPS claim.
const PROFILE := "CityChronicle-QA-NPC-Capture047"
const TARGET_MINUTE := 800
func _initialize():
	if DisplayServer.get_name() == "headless" or ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists("user://quarter.json"):
		push_error("A graphical session and a clean QA profile are required")
		quit(2)
		return
	run.call_deferred()

func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	if not host: quit(2); return
	var hero: Dictionary = host.world.players[host.owner]
	# Use a reproducible spot by the café door with sidewalks and central square in frame.
	hero.place = "square"
	hero.tx = -21
	hero.tz = 10
	if host.has_method("living_city_step"):
		for minute in range(485,TARGET_MINUTE+1,5):
			host.world.seconds = (minute-480.0)/0.8
			host.living_city_step(minute)
	host.world.seconds = (TARGET_MINUTE-480.0)/0.8
	game.pending["npc_view_047"] = true
	game.show_world(host.request(game.pending))
	game.tracking = false
	game.yaw = 0.43
	game.pitch = 0.46
	game.camera.size = 16.0
	game.focus = Vector3(-4.7,0.65,2.45)
	var output := OS.get_environment("CC047_CAPTURE")
	if output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	for i in range(9): await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(output.path_join("street.png")) != OK:
		print("FAIL screenshot"); quit(1); return
	var frames: Array[float] = []
	var counts: Array[int] = []
	var draws: Array[int] = []
	var mem: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in range(45):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append((now-last)/1000.0)
		last = now
		counts.append(game.boulevard.crowd.visible_ids.size()+game.boulevard.walkers.filter(func(actor): return actor.visible).size())
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		mem.append(Performance.get_monitor(Performance.MEMORY_STATIC))
	var total := 0.0
	for value in frames: total += value
	frames.sort()
	counts.sort()
	draws.sort()
	var metrics := {"width":image.get_width(),"height":image.get_height(),"samples":frames.size(),"frame_ms_mean":total/frames.size(),
		"frame_ms_p50":frames[frames.size()/2],"frame_ms_p95":frames[ceili(frames.size()*0.95)-1],"draws_median":draws[draws.size()/2],
		"visible_npcs_median":counts[counts.size()/2],"static_bytes_start":mem.front(),"static_bytes_end":mem.back(),
		"minute_requested":TARGET_MINUTE,"projection_size":game.latest.get("npc_047",{}).size(),
		"graphics_mode":game.graphics_settings.mode,"renderer":RenderingServer.get_video_adapter_name()}
	var file := FileAccess.open(output.path_join("render_metrics.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics,"  "))
	print("PASS actual playable city capture ",JSON.stringify(metrics))
	quit()
