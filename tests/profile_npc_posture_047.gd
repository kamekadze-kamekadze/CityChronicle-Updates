extends SceneTree
const Posture = preload("res://npc_posture_047.gd")
const Character = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")

func _initialize():
	run.call_deferred()

func run() -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0,2,4)
	cam.current = true
	var models := []
	for i in 8:
		var actor := Node3D.new()
		actor.position.x = i*0.3
		root.add_child(actor)
		var visual := Character.new()
		visual.setup(Appearance.decode(i%3,[0,i%3,0,0,0,0,0,0],Appearance.DEFAULT_PALETTE,28),null)
		actor.add_child(visual)
		visual.override_level = 0
		visual.refresh_now()
		visual.set_process(false)
		if not visual.has_modern_model():
			print("FAIL imported model missing"); quit(1); return
		models.append([actor,visual,visual.model])
	var modes := ["talk","sit","food","work"]
	var results := []
	var samples := [[],[]]
	var baseline_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	for iteration in 400:
		for pass_ in 2:
			var group := (pass_ + iteration)%2
			var start := Time.get_ticks_usec()
			for i in models.size():
				var item: Array = models[i]
				var posture: String = modes[i%4] if group == 1 else "idle"
				Posture.apply(item[0],item[1],posture,0.0,float(iteration)/30.0+i*0.37,false)
				item[1]._process(1.0/30.0)
			if iteration >= 30: samples[group].append(Time.get_ticks_usec()-start)
	for i in 2:
		var timings: Array = samples[i]
		timings.sort()
		results.append({"mode":"existing idle" if i == 0 else "mixed supported NPC activity",
			"samples":timings.size(),"actors":8,"median_us":timings[timings.size()/2],"p95_us":timings[ceili(timings.size()*0.95)-1]})
	for item in models:
		if not is_same(item[1].model,item[2]):
			print("FAIL replaced actor resources"); quit(1); return
	print("PASS 8 real LOD0 NPC skeletons ",JSON.stringify({"results":results,
		"node_count_before":baseline_nodes,"node_count_after":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"static_bytes_before":baseline_memory,"static_bytes_after":int(Performance.get_monitor(Performance.MEMORY_STATIC))}))
	quit()
