extends SceneTree
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Home-ACK-0451" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()
func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var g = current_scene
	g.tutorial = false
	g.capital.select(2)
	g.open_world(false)
	var h = g.host_server
	var owner = h.owner
	g.show_world(h.request({"key":owner,"seq":1,"action":"estate:rent:1"}))
	await process_frame
	await process_frame
	var apt = g.home_view
	var original = [apt.flat.view.get_instance_id(),apt.flat.camera.get_instance_id(),apt.flat.actor.get_instance_id()]
	var clean = g.me.clean
	apt.sequence = int(g.me.seq) + 1
	g.show_world(h.request({"key":owner,"seq":apt.sequence,"action":"flat:1:0:do:wash"}))
	await process_frame
	await process_frame
	var current = [apt.flat.view.get_instance_id(),apt.flat.camera.get_instance_id(),apt.flat.actor.get_instance_id()]
	if current != original or g.me.clean <= clean:
		print("FAIL routine wash ACK ", original, " -> ", current, " clean ", clean, "->", g.me.clean)
		quit(1)
		return
	print("PASS stable apartment wash acknowledgement")
	quit()
