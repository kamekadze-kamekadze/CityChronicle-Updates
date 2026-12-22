extends SceneTree
const Export=preload("res://perf/performance_export.gd")
const Lighting=preload("res://visual_lighting_048.gd")
func _initialize():
	var raw={"version":"0.4.9","event_count":1,"dropped_events":0,"summary":{"game_minute_of_day":1350,"night_factor":1.0},
		"series":[{"t":1,"game_minute_of_day":720,"night_factor":0.0},{"t":2,"game_minute_of_day":1350,"night_factor":1.0}],
		"events":[{"event_id":1,"t":2,"peak_ms":51.0,"game_minute_of_day":1350,"night_factor":1.0,"metrics":{"game_minute_of_day":1350,"night_factor":1.0}}]}
	var decoded=Export.extract_payload(Export.html_text(raw))
	if decoded.series[1].get("game_minute_of_day",-1)!=1350 or decoded.series[1].get("night_factor",-1)!=1.0 or decoded.events[0].get("game_minute_of_day",-1)!=1350 or decoded.summary.get("night_factor",-1)!=1.0:
		printerr("FAIL report erased lighting context");quit(1);return
	if Lighting.sample(720,0).night>=0.1 or Lighting.sample(1350,0).night<=0.9:
		printerr("FAIL day/night source");quit(1);return
	print("PASS report preserves actual game lighting context")
	quit()
