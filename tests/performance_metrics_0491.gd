extends SceneTree
func _initialize():
	var ex = load("res://perf/performance_export.gd")
	var data: Dictionary = ex.safe_report({"series":[{"t":0.5,"shadow_primitives":123,"shadow_draw_calls":4,"adaptive_enabled":true,"adaptive_scale":0.9,"adaptive_reason":"gpu_limited","adaptive_changes":1,"password":"MUST_NOT_LEAK"}]})
	var row:Dictionary = data.series[0]
	if row.get("shadow_primitives") != 123 or row.get("shadow_draw_calls") != 4 or not row.get("adaptive_enabled") or row.get("adaptive_scale") != 0.9 or row.get("adaptive_reason") != "gpu_limited" or row.get("adaptive_changes")!=1 or row.has("password"):
		print("FAIL report metrics or privacy ",row);quit(1);return
	print("PASS new shadow/adaptive telemetry exported with whitelist");quit()
