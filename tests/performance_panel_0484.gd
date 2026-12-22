extends SceneTree

class Fixture extends Node:
	var cleared := false
	var requested := ""
	var status := {}
	var saved := false
	var opened := false
	var run_minutes := 0
	var shared_path := ""
	func graph_points(_seconds: int) -> Array:
		return [{"t":1.0,"fps":60.0}, {"t":2.0,"fps":24.0,"stutter":true}]
	func snapshot() -> Dictionary:
		return {"fps":24, "target_fps":60, "p99":null, "location":"Город", "stutters":1}
	func report_sessions() -> Array:
		return [{"session_id":"current"},{"session_id":"previous","started_at":"2026-12-22T09:00:00","version":"0.4.8.5"},{"session_id":"older","started_at":"2026-12-21T09:00:00","version":"0.4.8.5"}]
	func request_html_report(id: String) -> bool:
		requested = id
		status = {"busy":true}
		return true
	func report_status() -> Dictionary:
		return status
	func report_history() -> Array:
		return [status] if status.has("path") else []
	func select_html_report(path: String) -> bool:
		return path == status.get("path")
	func request_save_report() -> bool:
		saved = true
		return true
	func open_html_report() -> bool:
		opened = true
		return true
	func share_html_report() -> bool:
		shared_path = str(status.path)
		return true
	func clear_history() -> bool:
		cleared = true
		return true
	func start_duration(minutes: int) -> bool:
		run_minutes = minutes
		return true
	func duration_state() -> Dictionary:
		return {"running":run_minutes > 0,"seconds_left":run_minutes * 60,"result":"Остановлен" if run_minutes == 0 else ""}
	func stop_duration():
		run_minutes = 0

var failed := 0
func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failed += 1
		printerr(message)

func run():
	if not ResourceLoader.exists("res://perf/performance_panel.gd"):
		check(false, "Performance panel must exist")
		quit(1)
		return
	var script = load("res://perf/performance_panel.gd")
	if script == null or not script.can_instantiate():
		quit(1)
		return
	var fixture := Fixture.new()
	root.add_child(fixture)
	var panel = script.new()
	panel.config_path = "user://perf-panel-test.cfg"
	DirAccess.remove_absolute(panel.config_path)
	root.add_child(panel)
	panel.setup(fixture)
	await process_frame
	check(panel.mode == "compact" and panel.badge.visible and not panel.details.visible, "compact by default")
	check(panel.badge.mouse_filter == Control.MOUSE_FILTER_IGNORE and panel.badge.focus_mode == Control.FOCUS_NONE, "compact badge cannot block input")
	panel.render(fixture.snapshot())
	check("24" in panel.badge.text and "1% low" in panel.badge.text and "фризы 1" in panel.badge.text, "compact summary indicators")
	check(panel.fps_color(29, 60) == panel.RED and panel.fps_color(29, 30) == panel.GREEN, "FPS threshold uses actual target")
	panel.set_mode("expanded")
	check(panel.details.visible and panel.plot.points.size() == 2, "expanded uses collected plot points")
	check("Недостаточно данных" in panel.summary.text, "missing percentile is explicit")
	panel.set_mode("full")
	check(panel.details.visible and "NPC" in panel.summary.text, "full mode displays additional diagnostics")
	panel.set_corner(2)
	panel.set_opacity(0.6)
	panel.set_mode("hidden")
	check(not panel.badge.visible and not panel.details.visible, "hidden mode removes all overlay")
	panel.open_settings()
	await process_frame
	check(panel.settings_open(), "settings reachable even in hidden mode")
	panel._start_duration(30)
	check(panel.stop_button.visible and fixture.run_minutes == 30 and "30:00" in panel.timing_label.text, "timed Android run controls are connected")
	panel._stop_duration()
	check(not panel.stop_button.visible and fixture.run_minutes == 0, "stop finishes explicitly")
	var rows := []
	for index in range(320):
		rows.append({"t":float(index),"fps":14 if index == 123 else 60,"stutters":2 if index >= 123 else 1})
	var reduced: Array = panel._limited_points(rows,"fps")
	check(reduced.size() == 160 and bool(reduced[61].get("stutter",false)) and reduced[61].fps == 14, "sample cap preserves slow-frame extrema and marker")
	panel._clear()
	check(not fixture.cleared, "clear requires deliberate second tap")
	panel._clear()
	check(fixture.cleared, "clear invokes dedicated statistics service")
	panel.close_settings()
	panel.queue_free()
	await process_frame
	var restored = script.new()
	restored.config_path = "user://perf-panel-test.cfg"
	root.add_child(restored)
	restored.setup(fixture)
	check(restored.mode == "hidden" and restored.corner == 2 and is_equal_approx(restored.opacity, 0.6), "configuration persisted")
	restored.open_settings()
	check(restored.session_picker.item_count == 3, "current, most recent complete and selected history are accessible")
	restored.session_picker.select(2)
	restored._generate_html()
	check(fixture.requested == "older", "generate delegates selected session ID")
	check(restored.generate_button.disabled and restored.report_save_button.disabled, "busy disables repeat generation and invalid save")
	fixture.status = {"path":"user://fixture.html","name":"fixture.html","bytes":2048,"frames":387,"events":7,"created_at":"2026-12-22","duration_seconds":9.34,"version":"0.4.8.6","mean_fps":41.43,"saved":false}
	restored._refresh_run()
	check("fixture.html" in restored.report_meta.text and "387" in restored.report_meta.text and "7" in restored.report_meta.text, "filename, frames and events presented")
	check(not restored.report_open_button.disabled and not restored.report_save_button.disabled, "ready HTML can be opened and saved")
	check("не сохранён" in restored.report_meta.text, "private HTML isn't claimed as publicly saved")
	restored._save_html()
	check(fixture.saved, "public save is explicitly dispatched")
	fixture.status.saved = true
	fixture.status.location = "Загрузки → CityChronicle → Reports"
	restored._refresh_run()
	check("Reports" in restored.report_meta.text, "only confirmed public location shown")
	restored._open_html()
	restored._share_html()
	check(fixture.opened and fixture.shared_path == "user://fixture.html", "opens and shares exact selected HTML")
	restored._toggle_report_history()
	check(restored.history_box.visible and restored.history_box.get_child_count() > 0, "history shows available report")
	for node in restored.find_children("*","Button",true,false):
		check(not ("JSON" in node.text or "ZIP" in node.text or "CSV" in node.text or "TXT" in node.text), "no old format action: " + node.text)
	restored.set_photo_suppressed(true)
	restored.set_mode("expanded")
	check(not restored.details.visible, "clean photo hides all telemetry")
	restored.set_photo_suppressed(false)
	check(restored.details.visible, "exiting photo restores overlay")
	DirAccess.remove_absolute(restored.config_path)
	restored.queue_free()
	fixture.queue_free()
	await process_frame
	if failed == 0:
		print("PASS 484 compact/expanded/hidden, safe input, graphics, persistence and export")
	quit(1 if failed else 0)
