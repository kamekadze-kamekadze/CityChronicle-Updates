extends SceneTree
func _initialize():run.call_deferred()
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	game.set_process(false)
	var c=game.original_street_049
	print("CLEANUP_PROBE_START")
	for n in c.street_modules.duplicate():
		print("CLEANUP_BEGIN ",n.name)
		n.free()
		await process_frame
		await process_frame
		print("CLEANUP_END")
	c.street_modules.clear()
	print("CLEANUP_GAME")
	game.queue_free()
	await process_frame
	await process_frame
	print("CLEANUP_QUIT")
	quit()
