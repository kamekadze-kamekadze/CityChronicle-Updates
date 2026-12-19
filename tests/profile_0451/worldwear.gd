extends SceneTree
const GuestKey = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
func _initialize():
	run.call_deferred()
func seen():
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
func run():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var g = current_scene
	g.tutorial = false
	g.open_world(false)
	var h = g.host_server
	h.world.seconds = 225.0
	h.request({"key":GuestKey,"name":"Гость","start":500,"look":1},true)
	var guest = h.world.players[GuestKey]
	guest.place = "cafe"
	h.request({"key":GuestKey,"seq":1,"action":"career:hire:barista"},true)
	h.request({"key":GuestKey,"seq":2,"action":"career:start"},true)
	var res = h.request({"key":h.owner})
	g.show_world(res)
	if str(h.request({"key":GuestKey},true).me.get("work_uniform", "")) != "barista":
		quit(3)
		return
	var actor = g.people[guest.id]
	g.tracking = false
	g.focus = actor.position + Vector3(0,.7,0)
	g.camera.size = 4.2
	g.yaw = 0.24
	g.pitch = 0.2
	await seen()
	root.get_texture().get_image().save_png("user://guest.png")
	var nina = g.boulevard.walkers[6]
	if nina.get_meta("work_uniform", "") != "barista":
		print("FAIL work schedule")
		quit(4)
		return
	g.focus = nina.position + Vector3(0,.7,0)
	await seen()
	root.get_texture().get_image().save_png("user://npc.png")
	print("WORLDWEAR guest + scheduled resident")
	quit()
