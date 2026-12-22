extends SceneTree
## Developer benchmark: real Godot scene, synthetic save, identical fixed scenario.
## This is not an Android measurement.
var output := ""
var rows: Array[Dictionary] = []
var frames: Array[float] = []
var phase := "boot"
var started := 0
var last := 0
func _initialize():
	output = OS.get_environment("CC485_OUTPUT")
	if output.is_empty() or FileAccess.file_exists("user://quarter.json"): quit(2); return
	started = Time.get_ticks_usec()
	last = started
	process_frame.connect(record_frame)
	run.call_deferred()
func record_frame():
	var now := Time.get_ticks_usec()
	var ms := (now-last)/1000.0
	last = now
	if ms > 0:
		frames.append(ms)
		rows.append({"t":(now-started)/1000000.0,"ms":ms,"phase":phase})
func capture(label: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null: image.save_png(output.path_join(label+".png"))
func wait_wall(seconds:float):
	var deadline := Time.get_ticks_usec()+int(seconds*1000000)
	while Time.get_ticks_usec() < deadline: await process_frame
func run():
	DirAccess.make_dir_recursive_absolute(output)
	seed(485)
	var opening := Time.get_ticks_usec()
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	await scene_changed
	await process_frame
	var startup_deadline := Time.get_ticks_msec()+60000
	while (current_scene == null or not current_scene.has_method("open_world")) and Time.get_ticks_msec()<startup_deadline:
		await process_frame
	if current_scene == null or not current_scene.has_method("open_world"): push_error("FAIL staged main not reached"); quit(1); return
	var game = current_scene
	# Some versions stage startup; wait for full menu readiness if exposed.
	var deadline := Time.get_ticks_msec()+45000
	while game.has_method("performance_startup_ready") and not game.performance_startup_ready() and Time.get_ticks_msec()<deadline: await process_frame
	while not is_instance_valid(game.play_btn) and Time.get_ticks_msec()<deadline: await process_frame
	var menu_ms := (Time.get_ticks_usec()-opening)/1000.0
	game.tutorial = false
	phase = "menu"
	await wait_wall(2)
	await capture("menu")
	phase = "world_load"
	var world_at := Time.get_ticks_usec()
	game.open_world(false)
	deadline = Time.get_ticks_msec()+45000
	while (game.me.is_empty() or game.host_server==null) and Time.get_ticks_msec()<deadline: await process_frame
	if game.me.is_empty() or game.host_server == null: push_error("FAIL open world"); quit(1); return
	var world_ms := (Time.get_ticks_usec()-world_at)/1000.0
	phase = "play"
	await wait_wall(10)
	await capture("street")
	var monitor = root.get_node_or_null("PerformanceMonitor")
	var report: Dictionary = monitor.report() if monitor else {}
	var payload := {"engine": Engine.get_version_info().string,"method":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"menu_ms":menu_ms,"world_ms":world_ms,"samples":rows,"monitor":report,"residents":game.host_server.world.get("npc_047",{}).get("agents",{}).size()}
	var f:=FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(payload))
	f.close()
	print("PASS compare world startup, session:", payload.residents," NPCs, ", frames.size()," frames")
	quit()
