extends SceneTree
## Render the shipped café after actual host-side acquisition and hiring,
## in a clean synthetic world. Baseline uses the same commands and camera.
const Host = preload("res://host.gd")
const Company = preload("res://business_company_0463.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[1] not in ["before","after"] or DisplayServer.get_name() == "headless" or ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Cafe-Workplace" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	run.call_deferred(args[0], args[1])

func snap(game: Node, path: String) -> bool:
	game.tracking = false
	game.focus = Vector3(-6.15, 1.16, -3.5)
	game.yaw = 0.0
	game.pitch = 0.54
	game.camera.size = 6.7
	for _i in 5: await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path) == OK

func run(dir: String, build: String) -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var key: String = host.owner
	var apply := func(action: String) -> Dictionary:
		return host.request({"key":key, "seq":int(host.world.players[key].seq) + 1, "action":action, "company_0463":true})
	var state: Dictionary = apply.call("test_cash_30")
	var market: Dictionary = state.company_0463.market
	state = apply.call("business3:buy:%d" % int(market.revision))
	if state.company_0463.company.is_empty():
		push_error("FAIL purchase: " + str(state.me.msg))
		quit(3)
		return
	apply.call("business3:fund:1600")
	host.world.seconds = (780.0 - 480.0) / 0.8
	apply.call("cafe")
	# Station approach stays out of the name tags and existing café walls.
	apply.call("go:-25:3")
	apply.call("business3:stock")
	var ids := [2] if build == "before" else [2, 3]
	for id in ids:
		if id == 3: apply.call("business3:fire")
		state = apply.call("business3:hire_npc:%d" % id)
		if int(state.company_0463.company.staffing.contract.get("id", 0)) != id:
			push_error("FAIL real candidate was not hired: " + str(state.me.msg))
			quit(4)
			return
		# Hold the test clock below any automatic sale; both camera views
		# therefore show the same phase, with a real owned stock order.
		host.world.seconds = (790.0 - 480.0) / 0.8
		state = host.request({"key":key,"company_0463":true})
		game.show_world(state)
		if build == "after" and (game.get("cafe_public_anna").visible or game.coffee_employee.employee != id):
			push_error("FAIL current scene has wrong employee or extra Anna")
			quit(5)
			return
		if not await snap(game, dir.path_join("cafe_workplace_%s_%d.png" % [build, id])):
			quit(6)
			return
	print("PASS real café scene rendered with independently hired profiles: ", build)
	quit()
