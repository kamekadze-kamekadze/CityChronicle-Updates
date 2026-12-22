extends SceneTree
## The exact same boot path is launched with or without --legacy-boot-0491.
## Report monotonic CPU wall time, frame gaps, and boot stage diagnostics.
func _initialize(): run.call_deferred()
func run():
	var start := Time.get_ticks_usec()
	var previous := start
	var samples: Array[float] = []
	var until := Time.get_ticks_msec()+90000
	var viewport_before := root.disable_3d
	var saw_hidden_world := false
	change_scene_to_file("res://startup_0485.tscn")
	while Time.get_ticks_msec()<until:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now-previous)/1000.0)
		previous=now
		if current_scene and "boot_ready" in current_scene and not current_scene.boot_ready and root.disable_3d:
			saw_hidden_world = true
		if current_scene and "boot_ready" in current_scene and current_scene.boot_ready:
			if root.disable_3d != viewport_before or not current_scene.original_street_049.active or current_scene.original_street_049.skyline_count != 65 or current_scene.boulevard.cars.size()!=10 or current_scene.boulevard.walkers.size()!=8 or not current_scene.boot_prewarm.is_empty():
				printerr("FAIL incomplete world or leaked startup PackedScene cache")
				quit(2);return
			if not "--legacy-boot-0491" in OS.get_cmdline_user_args() and not saw_hidden_world:
				printerr("FAIL 3D rendered during opaque loading overlay")
				quit(3);return
			if current_scene.boot_resource_job.errors != 0 or current_scene.boot_resource_job.active != 0 or current_scene.boot_resource_job.queued != 0:
				printerr("FAIL world readiness, 3D restore or professional activation")
				quit(2);return
			samples.sort()
			var diagnostics: Dictionary = current_scene.boot_resource_job
			print("BOOT_BENCH ",JSON.stringify({"duration_ms":(now-start)/1000.0,"frames":samples.size(),"max_frame_ms":samples.back(),"p95_frame_ms":samples[mini(samples.size()-1,int(samples.size()*.95))],"resource_diagnostics":diagnostics,"stage_usec":current_scene.boot_stage_usec}))
			quit(0);return
	printerr("FAIL boot timeout");quit(1)
