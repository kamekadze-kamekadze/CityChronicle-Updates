extends SceneTree

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Interior-041" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.capital.select(2)
	game.open_world(false)
	if not game.running: quit(3); return
	var host = game.host_server
	var key = host.owner
	game.show_world(host.request({"key": key, "seq": 1, "action": "test_cash_30"}))
	for i in range(12):
		var seq = host.world.players[key].seq + 1
		var enter = host.request({"key": key, "seq": seq, "action": "estate:rent:1"})
		if enter.get("me", {}).get("room", 0) != 1:
			print("FAIL fixture rent at round ", i)
			quit(4); return
		game.show_world(enter)
		await process_frame
		var overlay = game.home_view
		if not is_instance_valid(overlay):
			print("FAIL missing apartment view")
			quit(5); return
		overlay.catalog(0)
		if overlay.previews.is_empty():
			print("FAIL missing catalog previews")
			quit(6); return
		var leave = host.request({"key": key, "seq": seq + 1, "action": "estate:leave:1"})
		if leave.get("me", {}).get("room", 1) != 0:
			print("FAIL fixture leave at round ", i)
			quit(7); return
		game.show_world(leave)
		await process_frame
		await process_frame
		if is_instance_valid(overlay):
			print("FAIL old apartment retained after exit")
			quit(8); return
	print("PASS 12 apartment/catalog open and free cycles")
	quit()
