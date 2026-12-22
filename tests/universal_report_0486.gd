extends SceneTree

var Export = load("res://perf/performance_export.gd")
var failures := 0
const OPEN := "<script type='application/json' id='citychronicle-session'>"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hostile := "Квартира </sCrIpT><img src=x> & 🏠"
	var baseline := {
		"schema":1, "session_id":"fixture", "version":"0.4.8.6", "version_code":77,
		"started_at":"2026-12-22T01:00:00Z", "ended_at":"2026-12-22T01:00:10Z",
		"device":{"model":"Test <Phone>","serial":"PRIVATE-SERIAL"},
		"summary":{"mean_fps":58.6,"samples":586,"min_fps":38, "max_fps":61, "low_1":49.2,"p95":17.5,"p99":20.2,"pss_peak_bytes":734003200},
		"steady_summary":{"mean_fps":59.9,"samples":550},
		"event_count":3,"dropped_events":1,"pending_event_windows":1,
		"thresholds_ms":[25,33.3,41.7,50],"threshold_counts":[2,1,1,0],
		"observer_mean_us":82.3, "observer_max_us":200, "export_snapshot_ms":0.6,
		"benchmark":{"duration_seconds":1.5,"state":"finished","summary":{"mean_fps":44.0},"series":[{"t":1,"fps":44.0}],"device":{"serial":"PRIVATE-LAB"}},
		"locations":[{"location":hostile,"phase":"play","mean_fps":59.1,"p99":20.3,"subsystems":{"save_main_thread_wait":{"calls":3,"max_usec":1800,"usec":4000}}}],
		"sources":{"scope_us":"µs","render_cpu_ms":"bench (ms)"},
		"series_stride":1,"series_resolution_sec":0.5,
		"token":"PRIVATE-TOKEN",
		"events":[{"event_id":3,"location":hostile,"t":4.0,"end_t":4.1,"duration_ms":100,"peak_ms":48,"window_state":"pending","evidence":{"autosave":3037},"metrics":{"render_cpu_ms":11.2,"diagnostic_unavailable":{"rss_bytes":"API недоступен"}},"window":[{"t":3.2,"scope_us":{"transport":872},"markers":["autosave"]}]},{"event_id":1,"t":1,"peak_ms":26,"window_state":"complete","chat":"PRIVATE-CHAT"}],
	}
	for seconds in [10,60,300,900,1800,3600]:
		var r := baseline.duplicate()
		r.duration_seconds = seconds
		r.series_stride = 4 if seconds >= 1800 else 1
		r.series_resolution_sec = float(r.series_stride) / 2.0
		var points := []
		for i in range(ceili(float(seconds) / r.series_resolution_sec)):
			points.append({"t":float(i)*r.series_resolution_sec,"fps":59.52,"frame_ms":17.1 if i%33 else 27.0,"render_cpu_ms":8.2,"render_gpu_ms":12.3,"process_ms":11.0,"physics_ms":3.0,"pss_bytes":734003200,"gpu_bytes":314572800,"available_memory_bytes":2147483648,"draw_calls":200,"primitives":300000,"objects":268,"npc_active":176,"npc_visible":11,"thermal_status":1,"scope_us":{"npc_ai":1200,"npc_visual":800,"transport":921,"resource_load":3245,"save":5300,"save_main_thread_wait":1200},"markers":["autosave"] if i%30==0 else []})
		r.series = points
		var name := "/tmp/CityChronicle-0486-synthetic-%d.html" % seconds
		var started := Time.get_ticks_usec()
		var html: String = Export.html_text(r)
		var from := html.find(OPEN)
		if from < 0:
			push_error("Universal HTML missing embedded structured data")
			quit(1)
			return
		from += OPEN.length()
		var until := html.find("</script>", from)
		assert(until > from)
		var decoded: Variant = JSON.parse_string(html.substr(from, until-from))
		assert(decoded is Dictionary and decoded.events[0].event_id == 3)
		assert(decoded.events[0].location == hostile and decoded.events[0].window_state == "pending")
		assert(decoded.events[0].evidence.autosave == 3037 and decoded.events[0].window[0].scope_us.transport == 872)
		assert(decoded.events[0].window[0].markers == ["autosave"] and decoded.series.size() == points.size())
		assert(decoded.duration_seconds == seconds and decoded.ended_at == baseline.ended_at)
		assert(decoded.export_snapshot_ms == 0.6 and decoded.benchmark.summary.mean_fps == 44.0)
		assert(html.contains("Отдельный тест экспериментальной площадки") and html.contains("Создание снимка при экспорте"))
		assert(not html.contains("<img src=x>") and not html.contains("PRIVATE-"))
		assert(html.contains("Квартира &lt;/sCrIpT&gt;") and html.count("<h2>") == 15)
		assert(html.contains("API недоступен") and html.contains("Просадки") and html.contains("<svg"))
		var build_us := Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		assert(Export.write_html(r, name) == OK)
		var write_us := Time.get_ticks_usec() - started
		assert(FileAccess.get_file_as_string(name) == html)
		print("Universal synthetic seconds=%d points=%d bytes=%d build_us=%d write_us=%d" % [seconds, points.size(),html.to_utf8_buffer().size(), build_us, write_us])
	var example := baseline.duplicate(true)
	example.device = {"platform":"Синтетический пример — не физический Android","model":"Тестовые данные","cpu":"Условный CPU","gpu":"Условный GPU"}
	example.locations[0].location = "Квартира"
	example.events[0].location = "Квартира"
	example.events[0].reason = "Возможна нагрузка при сохранении"
	example.events[0].confidence = "низкая"
	example.events[0].cause_status = "possible"
	example.benchmark = {}
	example.duration_seconds = 60
	var demo := []
	for i in 120:
		demo.append({"t":i*0.5,"fps":58.0+sin(float(i)*0.13)*1.7 if i%24!=0 else 43.0,
			"frame_ms":17.3+sin(float(i)*0.4)*1.1 if i%24!=0 else 29.1,"render_cpu_ms":5.0,"render_gpu_ms":11.2,
			"pss_bytes":630000000+i*100000,"draw_calls":185+i%9,"npc_active":176,"npc_visible":19+i%5})
	example.series = demo
	assert(Export.write_html(example,"/tmp/CityChronicle-0.4.8.6-Performance-Example.html") == OK)
	assert(Export.write_html(baseline, "/tmp/directory_that_does_not_exist_0486/report.html") != OK)
	_actual_monitor_roundtrip()
	_dense_events(baseline)
	quit(int(failures > 0))

func _extract(html: String) -> Dictionary:
	var from := html.find(OPEN) + OPEN.length()
	var finish := html.find("</script>",from)
	return JSON.parse_string(html.substr(from,finish-from))

func _check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		printerr("FAIL ",message)
	return condition

func _assert_subtree(expected: Variant, got: Variant, path: String) -> void:
	if expected is Dictionary:
		if not _check(got is Dictionary,path+" should be dictionary"): return
		for key in expected:
			if _check(got.has(key),path+" missing "+str(key)):
				_assert_subtree(expected[key],got[key],path+"."+str(key))
	elif expected is Array:
		if not _check(got is Array and got.size()==expected.size(),path+" array mismatch"): return
		for i in expected.size(): _assert_subtree(expected[i],got[i],path+".%d"%i)
	elif expected is float and (got is float or got is int):
		# Godot JSON numeric conversion can differ by an IEEE-754 rounding unit.
		_check(absf(expected-float(got)) <= maxf(1.0,absf(expected))*1e-15,path+" numeric drift")
	else:
		_check(expected == got,path+": "+str(expected)+" != "+str(got))

func _actual_monitor_roundtrip() -> void:
	var m := root.get_node("PerformanceMonitor")
	m.set_process(false)
	var old: Dictionary = JSON.parse_string('{"schema":1,"version":"0.4.8.5","summary":{"resolution":[1440,648]},"device":{"screen_px":[2712,1220]}}')
	var old_decoded := _extract(Export.html_text(old))
	_assert_subtree(old,old_decoded,"history")
	var context := {"phase":"play","location":"Синтетическая проверка","scene":"main","profile":"ultra","action":""}
	m._apply_context(context)
	m._poll(Time.get_ticks_usec())
	m._apply_context(context)
	for i in range(6):
		m._mark(&"autosave")
		m._sample_frame(70.0)
		for j in range(22): m._sample_frame(16.67)
	m._sample_frame(105.0)
	var actual: Dictionary = m.report()
	_check(actual.event_count == 7 and actual.pending_event_windows == 7,"exactly seven incomplete events")
	var decoded := _extract(Export.html_text(actual))
	_assert_subtree(actual,decoded,"monitor")
	_check(decoded.events.size()+decoded.dropped_events == decoded.event_count,"event totals reconcile")
	if failures == 0: print("PASS actual monitor and archived JSON resolution round trip; 7/7 windows retained")

func _dense_events(baseline: Dictionary) -> void:
	var dense := baseline.duplicate(true)
	dense.duration_seconds = 3600
	dense.event_count = 128
	dense.dropped_events = 0
	dense.pending_event_windows = 1
	dense.events = []
	for i in 128:
		var e: Dictionary = baseline.events[0].duplicate(true)
		e.event_id = i+1
		e.t = i*27.0
		e.end_t = e.t+0.1
		e.window = []
		e.window_state = "complete" if i<127 else "pending"
		for j in 42:
			e.window.append({"t":e.t+float(j-20)*0.5,"location":"Тестовая улица","phase":"play","scene":"main","action":"run","profile":"ultra",
				"fps":60.0,"frame_ms":17.812345678,"instant_frame_ms":16.63456789,"aggregate_id":i*42+j,"sample_usec":2000000+i*11000000+j*500000,
				"draw_calls":180,"objects":267,"primitives":300000,"render_cpu_ms":2.63,"render_gpu_ms":13.1,"process_ms":11.52,"physics_ms":1.7,
				"refresh_hz":120.0,"fps_cap":60,"vsync":1,"resolution":[1440,648],"renderer":"mobile","viewport":"root","target_fps":60,
				"gpu_bytes":312222111,"pss_bytes":710222333,"rss_bytes":900333222,"total_memory_bytes":12300000000,"available_memory_bytes":5011144444,
				"thermal_status":2,"npc_registry":176,"npc_active":176,"npc_visible":19,"npc_navigation":57,"npc_animated":19,"npc_simplified":157,
				"gpu_memory_source":"RenderingServer shared memory accounting","pss_source":"android.os.Debug.getPss","rss_source":"proc/self/status:VmRSS",
				"scope_us":{"npc_ai":2700,"npc_visual":683984,"transport":1500,"save":9500,"save_main_thread_wait":1651},
				"autosave_diagnostics":{"active":0,"queued":0,"completed":37,"save_snapshot":3100,"save_main_thread_wait":1651,"save_serialize":2100,"save_write":1400,"save_validation":1200,"save_total":9375},
				"diagnostic_unavailable":{"godot_static_bytes":"Godot export template does not expose the static memory counter"}})
		dense.events.append(e)
	var file_name := "/tmp/CityChronicle-0486-dense-test.html"
	var t := Time.get_ticks_usec()
	assert(Export.write_html(dense,file_name)==OK)
	var msec := float(Time.get_ticks_usec()-t)/1000.0
	var f := FileAccess.open(file_name,FileAccess.READ)
	var size := f.get_length()
	var encoded := f.get_as_text()
	var decoded: Dictionary = Export.extract_payload(encoded)
	_check(_extract(encoded).get("encoding") == "gzip+base64", "large session chooses lossless transport")
	_check(size < 5*1048576, "dense packed report fits native Android attachment limit")
	_check(not decoded.is_empty() and decoded.events.size()==128 and decoded.events[127].window.size()==42,"dense events/windows preserved")
	_assert_subtree(dense.events,decoded.events,"dense.events")
	print("PASS dense windows 128*42 bytes=%d write_ms=%.1f mobile_5mib=%s" % [size,msec,"yes" if size<5*1048576 else "no"])
