extends SceneTree
const Frames = preload("res://perf/frame_histogram.gd")
var options: PackedStringArray

func _initialize() -> void:
	options = OS.get_cmdline_user_args()
	run.call_deferred()

func run() -> void:
	var mode: String = options[0] if options.size() else ""
	var output := OS.get_environment("CC484_AB_OUTPUT")
	if mode not in ["off","hidden","expanded"] or output.is_empty() or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	current_scene.tutorial = false
	current_scene.open_world(false)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	seed(484)
	var monitor := root.get_node("PerformanceMonitor")
	if mode != "off":
		monitor.get("_panel").set_mode(mode)
	elif not monitor.disabled:
		quit(3)
		return
	var warm_seconds := 4.0
	await create_timer(warm_seconds).timeout
	var elapsed_us := 0
	var observer_before: int = monitor._observer_total
	var observer_samples_before: int = monitor._observer_samples
	var measurement_start := Time.get_ticks_usec()
	var last := measurement_start
	var hist := Frames.new()
	var length := float(OS.get_environment("CC484_AB_DURATION"))
	while elapsed_us < int(maxf(3.0,length) * 1000000):
		await process_frame
		var now := Time.get_ticks_usec()
		hist.push(float(now-last) / 1000.0)
		elapsed_us = now-measurement_start
		last = now
	var data := hist.summary()
	data.merge({"mode":mode,"elapsed_seconds":elapsed_us/1000000.0, "warm_seconds":warm_seconds,
		"engine":Engine.get_version_info().string,"method":str(RenderingServer.get_current_rendering_method()),
		"adapter":RenderingServer.get_video_adapter_name(),"window":Array([DisplayServer.window_get_size().x,DisplayServer.window_get_size().y]),
		"vsync":int(DisplayServer.window_get_vsync_mode()),"fps_cap":Engine.max_fps,"profile":current_scene.graphics_settings.mode,
		"driver":DisplayServer.get_name(),"npc_registry":176,
		"observer_mean_us":float(monitor._observer_total-observer_before)/maxi(1,monitor._observer_samples-observer_samples_before)})
	var writer := FileAccess.open(output,FileAccess.WRITE)
	if writer == null: quit(4); return
	writer.store_string(JSON.stringify(data))
	print("PASS A/B ", mode, " ",JSON.stringify(data))
	quit(0)
