extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless": quit(2); return
	change_scene_to_file("res://benchmark/benchmark_481.tscn")
	await scene_changed
	var monitor := root.get_node("PerformanceMonitor")
	monitor.get("_panel").set_mode("expanded")
	var target_modes := {"face_eyes":"Персонаж","taxi_inner":"Такси","bed_detail":"Квартира","cafe_inner":"Кофейня"}
	for target in target_modes:
		if not current_scene.set_target(target): fail("target " + target); return
		var end := Time.get_ticks_msec() + 8000
		while Time.get_ticks_msec() < end:
			await process_frame
			var snap: Dictionary = monitor.snapshot()
			if snap.get("location") == "Лаборатория: " + target_modes[target] and snap.get("renderer") == "mobile" and snap.get("draw_calls",0) > 0: break
		var s: Dictionary = monitor.snapshot()
		if s.get("location") != "Лаборатория: " + target_modes[target] or s.get("renderer") != "mobile" or int(s.get("draw_calls",0)) <= 0:
			fail("global observed renderer / target " + str(s)); return
	monitor.open_settings()
	if not monitor.settings_open() or not monitor.close_settings(): fail("lab modal"); return
	current_scene._photo()
	if not monitor.get("_panel").photo_suppressed: fail("lab photo suppression"); return
	current_scene._photo()
	print("PASS 0484 real Vulkan Mobile shader/render lab; 4 target contexts, live counters and photo HUD; software only")
	quit(0)

func fail(reason: String) -> void:
	push_error("FAIL " + reason)
	quit(1)
