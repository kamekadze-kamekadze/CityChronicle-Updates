extends SceneTree
const E = preload("res://perf/performance_export.gd")
func _initialize():
	var d = {"event_count":7,"events":[{"event_id":7,"window_state":"partial","frame_id":78,"evidence":{"save_serialize":80}}],"steady_summary":{"mean_fps":59},"summary":{"autosave_diagnostics":{"save_backup":60,"active":1,"secret":"unused","errors":"/private/example"},"diagnostic_unavailable":{"thermal_status":"Android API is unavailable"},"resource_diagnostics":{"active":1,"loaded_bytes":20,"path":"/private/example"}}}
	var result := E.safe_report(d)
	var zip := ZIPReader.new()
	var path := E.save_report(d,"zip")
	var good: bool = result.events[0].window_state == "partial" and result.events[0].evidence.save_serialize == 80 and result.steady_summary.mean_fps == 59
	good = good and result.summary.autosave_diagnostics.save_backup == 60 and not result.summary.autosave_diagnostics.has("secret") and result.summary.diagnostic_unavailable.has("thermal_status")
	good = good and not result.summary.autosave_diagnostics.has("errors") and result.summary.resource_diagnostics.loaded_bytes == 20 and not result.summary.resource_diagnostics.has("path")
	good = good and zip.open(path) == OK and zip.get_files().size() == 4
	if good:
		good = JSON.parse_string(zip.read_file("CityChronicle-perf.json").get_string_from_utf8()).events[0].event_id == 7
		zip.close()
	print("PASS ZIP/TXT/export schema" if good else "FAIL export")
	quit(0 if good else 1)
