extends SceneTree
var failed := 0
func _initialize(): run.call_deferred()
func check(result: bool, detail: String):
	if not result:
		failed += 1
		printerr("FAIL: ", detail)
func wait_idle(service: RefCounted):
	var until := Time.get_ticks_msec()+30000
	while service.status().get("busy",false) and Time.get_ticks_msec()<until:
		service.pump()
		await process_frame
func run():
	var script = load("res://perf/report_service_0486.gd")
	if script == null:
		check(false,"HTML report service not installed")
		quit(1)
		return
	var service = script.new()
	service.setup("user://report486-test")
	service.clear()
	var data := {"schema":1,"session_id":"test486","version":"0.4.8.6","version_code":77,"started_at":"2026-12-22T00:00:00Z","duration_seconds":10.0,"summary":{"samples":600,"mean_fps":60.0},"event_count":1,"events":[{"event_id":1,"window_state":"pending","peak_ms":55.0}],"series":[]}
	check(service.request(data), "starts generation")
	check(not service.request(data), "reject simultaneous request")
	await wait_idle(service)
	var first: Dictionary = service.status()
	check(not first.get("busy",true) and first.get("error",-1)==OK, "completed status: "+str(first))
	check(FileAccess.file_exists(first.get("path","")), "actual file exists")
	check(first.get("frames")==600 and first.get("events")==1, "metadata reflects snapshot")
	check(not first.get("saved",true), "private generation not marked public")
	check(service.request(data), "repeat generation")
	await wait_idle(service)
	var second: Dictionary = service.status()
	check(first.get("path")!=second.get("path"),"never overwrite")
	check(service.history().size()==2,"history of formed files")
	check(service.select(str(first.path)), "history select")
	check(service.status().path==first.path, "selected exact file")
	check(not service.select("user://quarter.json"), "reject unrelated path")
	var restored = script.new()
	restored.setup("user://report486-test")
	check(restored.history().size()==2, "history survives restart")
	check(restored.clear()==OK,"clear internal reports")
	check(not FileAccess.file_exists(str(first.path)), "private file removed")
	# Full every-event windows can exceed mobile upload limit before lossless
	# compression. Test the actual async service, not just its HTML builder.
	var dense := data.duplicate(true)
	var point := {"t":0.0,"fps":60.0,"frame_ms":17.2,"render_cpu_ms":8.2,"render_gpu_ms":12.3,
		"process_ms":11.0,"physics_ms":3.0,"pss_bytes":734003200,"gpu_bytes":314572800,
		"available_memory_bytes":2147483648,"draw_calls":200,"primitives":300000,"objects":268,
		"npc_active":176,"npc_visible":11,"thermal_status":1,"scope_us":{"npc_ai":1200,"npc_visual":800,
		"transport":921,"resource_load":3245,"save":5300,"save_main_thread_wait":1200},
		"metric_source":"Godot last published counters; engine frame ID unavailable","diagnostic_unavailable":{"rss_bytes":"API недоступен"}}
	dense.events = []
	for i in range(128):
		var window := []
		for j in range(42):
			var row := point.duplicate(true)
			row.t = i*20+j*0.5
			window.append(row)
		dense.events.append({"event_id":i+1,"t":i*20.0,"peak_ms":55.0,"window_state":"pending","window":window,
			"metrics":point.duplicate(true),"evidence":{"save_main_thread_wait":1200}})
	dense.event_count = 128
	dense.pending_event_windows = 128
	dense.duration_seconds = 3600
	dense.series = []
	for i in range(1800):
		var row := point.duplicate(true)
		row.t = i*2.0
		dense.series.append(row)
	var start := Time.get_ticks_usec()
	check(restored.request(dense),"dense request")
	var enqueue := Time.get_ticks_usec()-start
	await wait_idle(restored)
	var result: Dictionary = restored.status()
	check(result.get("error",-1)==OK, "dense verified worker: "+str(result))
	if FileAccess.file_exists(result.get("path","")):
		var html := FileAccess.get_file_as_string(result.path)
		var decoded: Dictionary = load("res://perf/performance_export.gd").extract_payload(html)
		check(decoded.get("events",[]).size()==128 and decoded.events[-1].window.size()==42,"lossless dense event windows")
		check(decoded.series.size()==1800,"lossless dense timeline")
		check(result.bytes < 5*1024*1024, "dense mobile attachment fits limit")
		print("DENSE_WORKER enqueue_us=",enqueue," worker_ms=",result.generation_ms," bytes=",result.bytes)
		DirAccess.copy_absolute(result.path,"/tmp/cc486-evidence/dense-worker.html")
	restored.clear()
	service.finish()
	restored.finish()
	print("PASS report service" if failed==0 else "FAIL report service")
	quit(0 if failed==0 else 1)
