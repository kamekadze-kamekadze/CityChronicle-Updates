extends SceneTree
func _initialize():run.call_deferred()
func run():
	var monitor=root.get_node("PerformanceMonitor")
	monitor.set_process(false)
	var cases=[
		[{"peak_ms":1000.0,"metrics":{},"phase":"startup","sustained":false,"evidence":{"save":30000,"scene_attach":870000}},"scene_attach"],
		[{"peak_ms":190.0,"metrics":{},"phase":"play","sustained":false,"evidence":{"npc_ai":185000,"pathfinding":145000,"save":22000}},"pathfinding"],
		[{"peak_ms":90.0,"metrics":{},"phase":"play","sustained":false,"evidence":{"autosave":65000,"save_snapshot":50000}},"save_snapshot"],
		[{"peak_ms":100.0,"metrics":{},"phase":"play","sustained":false,"evidence":{}},""]
	]
	for item in cases:
		var event:Dictionary=item[0]
		monitor._classify(event)
		assert(event.get("scope_id","")==item[1])
		assert(event.cause_status==("unknown" if item[1]=="" else "probable"))
	print("PASS 0494 dominant peak scope, nested and unknown evidence (not proof)")
	quit()
