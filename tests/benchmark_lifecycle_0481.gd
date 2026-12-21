extends SceneTree
func _initialize():
	run.call_deferred()
func check(condition: bool, label: String) -> bool:
	if not condition: print("FAIL ",label)
	return condition
func run():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-Benchmark-QA-481" or FileAccess.file_exists("user://quarter.json"):
		quit(2); return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	if not check(game.host_server.save(),"mock world created"): quit(1); return
	var initial := FileAccess.get_sha256("user://quarter.json")
	var original_preset = game.graphics_settings.mode
	game.set_process(false)
	var entry: Button
	for control in game.pages.main.get_children():
		if control is Button and control.text == "Тест графики нового поколения": entry = control
	if not check(entry != null,"main menu entry"): quit(1); return
	entry.pressed.emit()
	await process_frame
	await process_frame
	var lab = current_scene
	if not check(lab.assets.size() >= 7 and lab.preset == 2,"all six original assets and street initialize"):
		quit(1); return
	for id in lab.TARGETS:
		if not check(lab.set_target(id),"reachable camera "+id): quit(1); return
	lab._set_preset(5)
	if not check(lab.quality.textures == 4096 and lab.quality.aa == 2,"Extreme real settings"):
		quit(1); return
	lab._set_preset(0)
	if not check(lab.active_actor == lab.actor_low and lab.road_texture == 512,"minimum uses distinct LOD and map"):
		quit(1); return
	lab._safe()
	lab._set_load("actor",5)
	if not check(lab.extras.size() == 4,"explicit stress count"): quit(1); return
	lab._safe()
	if not check(lab.extras.is_empty(),"reset stress"): quit(1); return
	lab.start_benchmark(false,1)
	lab.lab_clock += 1.0
	lab._process(0.016)
	lab.stop_benchmark()
	if not check(FileAccess.file_exists(lab.REPORT_PATH),"locally export benchmark"): quit(1); return
	lab._exit_lab()
	await process_frame
	await process_frame
	var returning = current_scene
	if not check(returning.has_method("open_world") and FileAccess.get_sha256("user://quarter.json") == initial and returning.graphics_settings.mode == original_preset,"benchmark did not modify saved world/settings"):
		quit(1); return
	print("PASS main entry, all cameras, quality, stress, JSON, restoration and same save digest")
	quit()
