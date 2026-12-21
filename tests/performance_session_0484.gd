extends SceneTree

var monitor
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_environment("XDG_DATA_HOME").contains("cc484"):
		push_error("Test requires isolated cc484 sandbox")
		quit(2)
		return
	monitor = root.get_node("PerformanceMonitor")
	if not check(change_scene_to_file("res://main.tscn") == OK,"main load"): return
	await scene_changed
	await create_timer(0.6).timeout
	var game = current_scene
	if not check(monitor.snapshot().get("location") == "Главное меню","menu context"): return
	game.open_performance()
	if not check(monitor.settings_open() and game.world_modal_active(),"settings open pass"): return
	if not check(monitor.close_settings() and not monitor.settings_open(),"close settings"): return
	game.tutorial = false
	game.open_world(false)
	var deadline := Time.get_ticks_msec() + 4500
	while monitor.snapshot().get("phase") != "play" and Time.get_ticks_msec() < deadline:
		await process_frame
	var snapshot: Dictionary = monitor.snapshot()
	if not check(snapshot.get("npc_registry") == 176 and snapshot.get("npc_active") == 176 and snapshot.get("phase") == "play","actual 176 NPC world and context: %s" % [snapshot.get("phase")]): return
	game.open_mobile()
	if not check(await wait_location("Игровой телефон"),"phone context"): return
	game.mobile.bank()
	if not check(await wait_location("Банк"),"bank context"): return
	game.mobile.hide()
	await create_timer(0.4).timeout
	# Proof that the monitor records an actual frame interval and nearby mark.
	await create_timer(0.8).timeout
	var prior: int = int(monitor.report().event_count)
	monitor.marker(&"household_action")
	OS.delay_msec(110)
	await create_timer(0.55).timeout
	if not check(int(monitor.report().event_count) > prior,"actual injected >100ms stall"): return
	var resumed_count: int = int(monitor.report().event_count)
	monitor.set_background(true)
	var active_seconds: float = monitor.elapsed
	OS.delay_msec(280)
	await process_frame
	if not check(is_equal_approx(monitor.elapsed,active_seconds),"no elapsed video while background"): return
	monitor.set_background(false)
	await process_frame
	if not check(int(monitor.report().event_count) == resumed_count,"no event on resume"): return
	var old := FileAccess.get_sha256("user://quarter.json")
	var path: String = monitor.export_report("html")
	if not check(path.ends_with(".html") and FileAccess.file_exists(path),"HTML export"): return
	if not check(monitor.export_report("csv").ends_with(".csv") and monitor.export_report("json").ends_with(".json"),"CSV and JSON export"): return
	var output: Dictionary = monitor.report()
	var found := false
	for e in output.events:
		for stamp in e.stamps:
			if stamp.type == "household_action" and e.peak_ms >= 100.0:
				found = true
	if not check(found,"synthetic delay classified as event with action marker"): return
	monitor.clear_history()
	if not check(not old.is_empty() and old == FileAccess.get_sha256("user://quarter.json"),"cleanup cannot alter world file"): return
	if not check(monitor.report().event_count == 0 and monitor.report().summary.samples == 0,"cleanup resets active sample safely"): return
	game.me.place = "home"
	game.me.room = 1
	game.sync_apartment()
	if not check(await wait_location("Квартира"),"real apartment context"): return
	if not check(is_instance_valid(game.home_view),"interior exists"): return
	print("PASS 0484 real main, settings, 176 residents, phone/bank, apartment, stutter, background, exports, isolated world file")
	quit(0)

func wait_location(expected: String) -> bool:
	var end := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < end:
		if monitor.snapshot().get("location") == expected: return true
		await process_frame
	return false

func check(ok: bool, name: String) -> bool:
	if not ok:
		push_error("FAIL " + name)
		quit(1)
	return ok
