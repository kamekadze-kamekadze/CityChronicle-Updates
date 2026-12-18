extends SceneTree

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Interior-041" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func viewport_count(node: Node) -> int:
	var count := int(node is SubViewport)
	for child in node.get_children():
		count += viewport_count(child)
	return count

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
	var stable_viewports := -1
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
		# New catalog opens immediately and builds cold previews in later frames.
		for frame in range(5):
			if not overlay.previews.is_empty(): break
			await process_frame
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
		var now := viewport_count(game)
		if i == 0: stable_viewports = now
		if now != stable_viewports:
			print("FAIL retained viewport at round ", i)
			quit(9); return
		print("LIFECYCLE ", i, " static_bytes=", OS.get_static_memory_usage(), " resources=", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), " viewports=", now)
	print("PASS 12 apartment/catalog open and free cycles")
	quit()
