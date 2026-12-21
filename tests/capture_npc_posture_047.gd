extends SceneTree
const PROFILE := "CityChronicle-QA-PostureCapture047"
func _initialize():
	if DisplayServer.get_name()=="headless" or ProjectSettings.get_setting("application/config/name")!=PROFILE or FileAccess.file_exists("user://quarter.json"):
		quit(2); return
	run.call_deferred()

func set_pose(h, actor_id: int, task: String, place: String):
	var a: Dictionary = h.world.npc_047.agents[str(actor_id)]
	a.task = task
	a.place = place
	a.from = place
	a.target = place
	a.phase = "active"
	a.is_inside = false
	a.until = 855

func camera_at(game, focus: Vector3):
	game.tracking=false
	game.yaw=0.17
	game.pitch=0.45
	game.camera.size=6.3
	game.focus=focus

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var owner: Dictionary = host.world.players[host.owner]
	host.world.seconds = 400.0
	host.world.npc_047.minute = 800
	game.pending["npc_view_047"]=true
	var output := OS.get_environment("CC047_CAPTURE")
	if output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	for place in ["park","cafe"]:
		if place == "park":
			set_pose(host,0,"rest","park")
			set_pose(host,8,"social","park")
			host.world.npc_047.agents["8"].phase="active"
			owner.place="park"
			owner.tx=-11; owner.tz=62
			camera_at(game,Vector3(-4.6,1.0,15.9))
		else:
			set_pose(host,0,"eat_cafe","cafe")
			set_pose(host,1,"work","cafe")
			owner.place="cafe"
			owner.tx=-19; owner.tz=3
			camera_at(game,Vector3(-6.0,1.0,0.3))
		game.show_world(host.request(game.pending))
		for i in 8: await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame==null or frame.save_png(output.path_join("posture_"+place+".png"))!=OK:
			quit(1); return
		print("PASS actual scene with synthetic ",place," pose task ",game.latest.get("npc_047",{}).get("0",[]))
	var row: Array = game.latest.get("npc_047",{}).get("0",[])
	if row.size() < 5:
		print("FAIL nearby observation unavailable"); quit(1); return
	owner.tx = roundi(float(row[4][0])*4)
	owner.tz = roundi(float(row[4][1])*4)+2
	var contact: Dictionary = host.request({"key":host.owner,"seq":int(owner.seq)+1,"action":"npc47:0:meet",
		"npc_view_047":true,"npc_contacts_047":true})
	var authored: Array = contact.get("npc_contacts_047",{}).get("contacts",[])
	if not authored.any(func(item): return int(item.get("id",-1))==0):
		print("FAIL host did not create card ",contact.get("me",{}).get("msg","")); quit(1); return
	game.show_world(contact)
	game.open_mobile()
	game.mobile.profile(0)
	for i in 8: await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join("npc_contact_card.png"))!=OK: quit(1); return
	game.mobile.contacts()
	for i in 8: await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join("npc_contacts.png"))!=OK: quit(1); return
	print("PASS actual phone contacts produced by host encounter")
	quit()
