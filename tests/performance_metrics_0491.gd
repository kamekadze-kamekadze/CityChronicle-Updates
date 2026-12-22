extends SceneTree
func _initialize():
	var ex = load("res://perf/performance_export.gd")
	var data: Dictionary = ex.safe_report({"series":[{"t":0.5,"shadow_primitives":123,"shadow_draw_calls":4,"adaptive_enabled":true,"adaptive_scale":0.9,"adaptive_reason":"gpu_limited","adaptive_changes":1,"npc_outside":12,"npc_sleep":142,"npc_home":154,"npc_work":4,"npc_in_transport":null,"npc_simplified":3,"npc_pooled":5,"npc_pending_visual":2,"npc_prewarm_failed":1,"npc_nearby":8,"npc_named_visible":1,"npc_batched_visible":3,"password":"MUST_NOT_LEAK"}]})
	var row:Dictionary = data.series[0]
	if row.get("shadow_primitives") != 123 or row.get("shadow_draw_calls") != 4 or not row.get("adaptive_enabled") or row.get("adaptive_scale") != 0.9 or row.get("adaptive_reason") != "gpu_limited" or row.get("adaptive_changes")!=1 or row.has("password") or row.get("npc_outside") != 12 or row.get("npc_sleep") != 142 or row.get("npc_simplified") != 3 or not row.has("npc_in_transport") or row.npc_in_transport != null or row.get("npc_prewarm_failed") != 1:
		print("FAIL report metrics or privacy ",row);quit(1);return
	print("PASS new shadow/adaptive telemetry exported with whitelist");quit()
