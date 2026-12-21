extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(yes: bool, what: String) -> void:
	if not yes:
		failures += 1
		print("FAIL ", what)

func run() -> void:
	var export_path := "res://perf/performance_export.gd"
	var journal_path := "res://perf/performance_journal.gd"
	check(ResourceLoader.exists(export_path), "export module exists")
	check(ResourceLoader.exists(journal_path), "journal module exists")
	if failures:
		quit(1)
		return
	var exporter = load(export_path)
	var storage = load(journal_path)
	var report := {
		"version": "0.4.8.4", "session_id": "fixture", "started_at": "2026-12-22T00:00:00",
		"summary": {"fps": 59.1, "pss_bytes": null}, "duration_seconds": 61.5,
		"device": {"model": "Test <Phone>", "serial": "PRIVATE-DEVICE-1234"},
		"token": "SECRET-TOKEN", "series": [{"t": 0, "fps": 60}, {"t": 1, "fps": 24, "frame_ms": 41.7}, {"t": 2, "fps": 60}],
		"events": [{"t": 1.0, "location": "=formula()", "phase": "play", "reason": "gpu", "confidence": "low", "peak_ms": 42.0,
			"chat": "PRIVATE-CHAT", "metrics": {"render_gpu_ms": 22, "scope_us": {"resource_load": 4000}},
			"stamps": [{"t": 0.5, "type": "load_resources", "chat": "PRIVATE-CHAT"}],
			"evidence": {"resource_load": 4000}, "window": [{"t": 0, "fps": 24}, {"t": 1, "fps": 60}],
			"window_complete": false}],
		"sources": {"scope_us": "monotonic CPU usec"}, "series_stride": 2,
		"thresholds_ms": [25, 33.3, 41.7, 50, 100], "threshold_counts": [1, 1, 0, 0, 0],
		"locations": [{"location": "Квартира", "phase": "play", "duration_seconds": 61.5, "mean_fps": 59.1, "stutters": 1}],
	}
	var json := str(exporter.json_text(report))
	var parsed = JSON.parse_string(json)
	check(parsed is Dictionary and parsed.summary.pss_bytes == null, "null stays unknown in valid JSON")
	check(parsed.events[0].metrics.scope_us.resource_load == 4000 and parsed.events[0].window.size() == 2 and parsed.events[0].window_complete == false,
		"event peak context and partial window survive allowlist")
	check(parsed.events[0].stamps[0].type == "load_resources" and parsed.sources.scope_us != null and parsed.threshold_counts[1] == 1,
		"markers, thresholds and measurement sources survive allowlist")
	for private_value in ["SECRET-TOKEN", "PRIVATE-DEVICE-1234", "PRIVATE-CHAT"]:
		check(not json.contains(private_value), "private field omitted")
	var html := str(exporter.html_text(report))
	check(html.contains("Test &lt;Phone&gt;") and not html.contains("Test <Phone>"), "HTML escapes all text")
	check(html.contains("<svg") and html.contains("Квартира") and html.contains("Просадки"), "offline charts, location, events")
	var csv := str(exporter.csv_text(report))
	check(csv.contains("'=formula()") and csv.contains("frame_ms") and csv.contains("41.7"), "CSV quoting, formulas escaped, samples serialized")
	var output := str(exporter.save_report(report, "json"))
	check(not output.is_empty() and FileAccess.file_exists(output), "explicit JSON export")
	check(str(exporter.save_report(report, "../bad")).is_empty(), "only safe export formats")
	if not output.is_empty():
		if OS.get_name() != "Android":
			check(exporter.share_report(output) == ERR_UNAVAILABLE, "non-Android share is explicitly unavailable")
		DirAccess.remove_absolute(output)
	check(exporter.share_report("user://world_save.json") == ERR_INVALID_PARAMETER, "share cannot expose game save or arbitrary local file")

	# Keep fixtures isolated from any real telemetry or world save.
	var fixture := "user://performance_test_484_" + str(Time.get_ticks_usec())
	var journal = storage.new()
	check(journal.setup(fixture.path_join("sessions"), 20, 51200) == OK, "journal setup")
	var sentinel := FileAccess.open(fixture.path_join("real_save.json"), FileAccess.WRITE)
	sentinel.store_string("world")
	sentinel.close()
	for i in range(23):
		journal.queue_snapshot({"session_id": "session_%02d" % i, "version": "0.4.8.4", "started_at": "2026-12-22T00:00:%02d" % i})
		journal.finish()
	var rows: Array = journal.history()
	check(rows.size() == 20 and rows[0].session_id == "session_22" and rows[-1].session_id == "session_03", "20-session rotation ordered by start")
	check(journal.load_session("session_22").session_id == "session_22", "recovered saved checkpoint")
	journal.queue_snapshot({"session_id": "session_22", "duration_seconds": 40})
	journal.queue_snapshot({"session_id": "session_22", "duration_seconds": 41})
	journal.finish()
	check(journal.load_session("session_22").duration_seconds == 41, "latest checkpoint replaces, no duplicate")
	journal.queue_snapshot({"session_id": "../real_save", "duration_seconds": 2})
	journal.finish()
	check(not FileAccess.file_exists(fixture.path_join("real_save.meta")), "invalid id cannot escape")
	check(journal.clear() == OK and journal.history().is_empty() and FileAccess.get_file_as_string(fixture.path_join("real_save.json")) == "world", "clear only removes diagnostic data")
	# Recover newest fully written data if a previous process died before its index update.
	var recovered_text := FileAccess.open(fixture.path_join("sessions/recovered.json"), FileAccess.WRITE)
	recovered_text.store_string('{"session_id":"recovered","started_at":"2026-12-22T10:00:00","version":"0.4.8.4"}')
	recovered_text.close()
	var stale := FileAccess.open(fixture.path_join("sessions/failed.json.tmp"), FileAccess.WRITE)
	stale.store_string('{"incomplete":')
	stale.close()
	var restart = storage.new()
	check(restart.setup(fixture.path_join("sessions"), 20, 8192) == OK and restart.history()[0].session_id == "recovered",
		"restart repairs missing metadata and lists completed session")
	check(not FileAccess.file_exists(fixture.path_join("sessions/failed.json.tmp")), "restart discards incomplete diagnostic writes")
	var samples := []
	for i in 60:
		samples.append({"t": i, "fps": 58.24, "frame_ms": 18.45, "profile": "Ультра", "location": "Квартал", "pss_bytes": 998765123})
	for i in range(7):
		restart.queue_snapshot({"session_id": "large_%02d" % i, "version": "0.4.8.4", "started_at": "2026-12-22T11:00:%02d" % i, "series": samples})
		restart.finish()
	var files := DirAccess.get_files_at(fixture.path_join("sessions"))
	var bytes := 0
	for name in files:
		var f := FileAccess.open(fixture.path_join("sessions").path_join(name), FileAccess.READ)
		bytes += f.get_length()
	check(bytes <= 8192 and restart.history().size() < 7 and restart.history()[0].session_id == "large_06",
		"byte rotation keeps newest session and counts indexes")
	restart.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture.path_join("sessions")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture.path_join("real_save.json")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture))
	print("Telemetry reports/journal: %d failures" % failures)
	quit(int(failures > 0))
