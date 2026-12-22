extends SceneTree
var monitor: Node
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		printerr("FAIL ",message)
func wait_report():
	var deadline := Time.get_ticks_msec()+20000
	while monitor.report_status().get("busy",false) and Time.get_ticks_msec()<deadline:
		await process_frame
func decode(path: String) -> Dictionary:
	var content := FileAccess.get_file_as_string(path)
	var marker := "<script type='application/json' id='citychronicle-session'>"
	var first := content.find(marker)+marker.length()
	var last := content.find("</script>",first)
	var raw = JSON.parse_string(content.substr(first,last-first)) if last>first else null
	return raw if raw is Dictionary else {}
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc486-workflow"): quit(2); return
	monitor = root.get_node("PerformanceMonitor")
	check(change_scene_to_file("res://main.tscn")==OK,"scene load")
	await scene_changed
	var game = current_scene
	var boot_deadline := Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<boot_deadline: await process_frame
	if not game.boot_ready: quit(3); return
	game.tutorial = false
	game.open_world(false)
	var deadline := Time.get_ticks_msec()+15000
	while monitor.snapshot().get("phase")!="play" and Time.get_ticks_msec()<deadline: await process_frame
	check(monitor.snapshot().get("npc_registry")==176,"176 NPCs")
	await create_timer(1.0).timeout
	monitor.marker(&"autosave")
	OS.delay_msec(65)
	await process_frame
	var start := Time.get_ticks_usec()
	check(monitor.request_html_report(),"async current export")
	var enqueue_us := Time.get_ticks_usec()-start
	var frames_before: int = monitor.frame.frames
	check(not monitor.request_html_report(),"reject duplicate")
	await wait_report()
	var result: Dictionary = monitor.report_status()
	check(result.get("error",-1)==OK and FileAccess.file_exists(result.get("path","")),"file written and verified "+str(result))
	check(monitor.frame.frames>frames_before,"frames continue during generation")
	if not FileAccess.file_exists(result.get("path","")): quit(1);return
	var data := decode(result.path)
	check(data.get("version_code")==79 and data.get("event_count")==data.events.size()+data.get("dropped_events",0),"embedded current data counts")
	check(data.get("summary",{}).get("samples")==result.frames,"embedded frame count")
	check(not result.saved,"private path not presented as Downloads")
	check(monitor.report_history().size()==1,"history contains report")
	DirAccess.copy_absolute(result.path,"/tmp/cc0491-session.html")
	print("WORKFLOW_METRICS enqueue_us=",enqueue_us," snapshot_ms=",data.get("export_snapshot_ms")," worker_ms=",result.get("generation_ms")," bytes=",result.bytes," frames_during_generation=",monitor.frame.frames-frames_before)
	# Linux boundary reports a failure (does not pretend to save to Android).
	check(monitor.request_save_report(),"public copy request accepted by worker")
	await wait_report()
	check(not monitor.report_status().saved and monitor.report_status().error!=OK,"unsupported public storage is explicit")
	# A prior journal can be selected without reading it on main thread.
	var old := data.duplicate(true)
	old.version = "0.4.8.5"
	old.version_code = 76
	old.session_id = "prior-0485-fixture"
	old.finalized = true
	monitor._journal.finish(old)
	check(monitor.request_html_report("prior-0485-fixture"),"historical journal export")
	await wait_report()
	var historical: Dictionary = monitor.report_status()
	check(historical.get("version")=="0.4.8.5" and decode(historical.path).get("version_code")==76,"historical version remains honest")
	var save_hash := FileAccess.get_sha256("user://quarter.json")
	check(not save_hash.is_empty(),"world exists")
	check(monitor.clear_history(),"clear stats succeeded")
	check(FileAccess.get_sha256("user://quarter.json")==save_hash,"clear left real synthetic save bytes unchanged")
	print("PASS real Godot scene report workflow" if failures==0 else "FAIL workflow")
	quit(0 if failures==0 else 1)
