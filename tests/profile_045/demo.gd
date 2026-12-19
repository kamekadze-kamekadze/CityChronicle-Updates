extends SceneTree
var g
var frame := 0
var owner: String
func _initialize():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func shot(n: int):
	for i in range(n):
		await process_frame
		await RenderingServer.frame_post_draw
		if i % 2 == 0:
			var img := root.get_texture().get_image()
			img.resize(720, 404, Image.INTERPOLATE_BILINEAR)
			img.save_png("user://demo%04d.png" % frame)
			frame += 1

func command(op: String):
	var res: Dictionary = g.host_server.request({"key":owner,"seq":g.host_server.world.players[owner].seq + 1,"action":op})
	g.show_world(res)

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	g = current_scene
	g.tutorial = false
	g.open_world(false)
	owner = g.host_server.owner
	command("cafe")
	var actor: Node3D = g.people[g.me.id]
	actor.position = g.roads.point(g.roads.target(g.me))
	actor.set_meta("path", [])
	g.focus = actor.position
	g.open_mobile()
	g.mobile.career_screen("")
	await shot(10)
	g.mobile.career_screen("barista")
	await shot(8)
	command("career:hire:barista")
	g.mobile.career_screen("barista")
	await shot(8)
	command("career:start")
	g.mobile.career_screen("barista")
	await shot(8)
	g.mobile.hide()
	g.career_coffee(0)
	for i in range(14):
		if g.queue.is_empty(): break
		await shot(6)
	if int(g.me.career_045.active.step) != 1:
		print("FAIL barista setup")
		quit(2)
		return
	g.host_server.world.seconds += 22
	g.career_coffee(1)
	for i in range(14):
		if g.queue.is_empty(): break
		await shot(6)
	if g.me.career_045.active.size() != 0:
		print("FAIL barista payout")
		quit(3)
		return
	await shot(10)
	g.open_mobile()
	g.mobile.bank_products()
	await shot(12)
	g.mobile.bank_history()
	await shot(12)
	g.mobile.business_screen()
	await shot(12)
	print("DEMO ", frame, " frames; one confirmed wage, ", g.me.cash, " cash")
	quit()
