extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	change_scene_to_file("res://startup_0485.tscn")
	var until := Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<until:
		await process_frame
		if current_scene and current_scene.name=="Main" and "boot_ready" in current_scene and current_scene.boot_ready:
			print("PASS actual threaded startup 0.4.9")
			quit(0);return
		if current_scene and "boot_ready" in current_scene and current_scene.boot_ready:
			print("PASS actual threaded startup 0.4.9")
			quit(0);return
	printerr("FAIL boot readiness");quit(1)
