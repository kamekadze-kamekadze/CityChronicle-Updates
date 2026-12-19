extends SceneTree
var g
var host
var owner: String
var apt
var shot_index := 0
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Rendering-0451" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()
func shot():
	root.get_texture().get_image().save_png("user://room_%04d.png" % shot_index)
	shot_index += 1
func slept():
	await process_frame
	await RenderingServer.frame_post_draw
func count_viewports(node: Node) -> int:
	var count := int(node is SubViewport and node.render_target_update_mode != SubViewport.UPDATE_DISABLED)
	for child in node.get_children(): count += count_viewports(child)
	return count
func action(a: String) -> Dictionary:
	return host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":a})
func step_task():
	apt.flat._process(0.18)
	if apt.flat.doing.is_empty() and apt.task_ready:
		apt.flush_task()
	if apt.sequence >= 0 and not g.queue.is_empty():
		var op: String = g.queue.pop_front()
		g.show_world(action(op))
		apt._process(0.0)

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	g = current_scene
	g.tutorial = false
	g.capital.select(2)
	g.open_world(false)
	host = g.host_server
	owner = host.owner
	action("test_cash_30")
	g.show_world(action("estate:rent:1"))
	for i in range(4): await slept()
	apt = g.home_view
	if not is_instance_valid(apt): quit(3); return
	g.set_process(false)
	if g.people.has(g.me.id): g.people[g.me.id].set_meta("path", [])
	apt.flat.set_process(false)
	for preset in ["low", "medium", "high", "custom"]:
		g.graphics_settings.choose(preset)
		g.apply_graphics()
		apt.angle = 0.42
		apt.camera_update()
		for i in range(3): await slept()
		var view_id := int(apt.flat.view.get_instance_id())
		var swaps := 0
		var t1 := Time.get_ticks_usec()
		apt.perform(0,"wash","")
		if apt.flat.doing != "wash": quit(4); return
		var ds: Array[float] = []
		var draw := 0.0
		var last := t1
		var terminal := false
		var elapsed := 0.0
		for i in range(56):
			step_task()
			apt.flat.set_process(false)
			await slept()
			var now := Time.get_ticks_usec()
			ds.append((now-last) / 1000.0)
			last = now
			draw += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var current_id := int(apt.flat.view.get_instance_id())
			if view_id != current_id:
				swaps += 1
				view_id = current_id
			if not terminal and apt.flat.doing.is_empty() and apt.sequence < 0:
				terminal = true
				elapsed = (now - t1)/1000.0
		var sum := 0.0
		for d in ds: sum += d
		ds.sort()
		var animations := 0
		for a in apt.flat.stage.find_children("*","AnimationPlayer",true,false):
			if a.is_playing(): animations += 1
		print("ROOM " + JSON.stringify({"preset":preset,"samples":ds.size(),"fps":1000.0*ds.size()/sum,"p95":ds[ceili(ds.size()*0.95)-1],"p99":ds[ceili(ds.size()*0.99)-1],"mean":sum/ds.size(),"max":ds[-1],"draw":draw/ds.size(),"nodes":g.get_tree().get_node_count(),"viewports":count_viewports(apt),"animations":animations,"static_bytes":OS.get_static_memory_usage(),"action_ms":elapsed,"swaps":swaps,"completed":terminal}))
		if not terminal or apt.busy():
			print("FAIL profile not complete: ", apt.flat.doing, " path ", apt.flat.path.size(), " timer ", apt.flat.timer, " pending ", apt.pending, " task ", apt.task_ready, " seq ", apt.sequence, " queue ", g.queue, " moving ", g.moving())
			quit(5)
			return
	# Capture continuous real frames around activity and wall rotation,
	# separately from the timing loop.
	g.graphics_settings.choose("low")
	g.apply_graphics()
	apt.turn(-1)
	for j in range(3): await slept()
	for verb in ["rest","toilet","wash"]:
		apt.perform(0,verb,"")
		for i in range(70):
			step_task()
			apt.flat.set_process(false)
			await slept()
			if i % 2 == 0: shot()
			if i > 7 and not apt.busy() and apt.flat.doing.is_empty(): break
	print("CAPTURE ", shot_index)
	quit()
