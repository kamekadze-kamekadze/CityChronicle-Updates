extends SceneTree
## Screenshots of live Godot phone controls with authoritative finances in a synthetic test world.
const Host = preload("res://host.gd")
const Company = preload("res://business_company_0463.gd")
var destination := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless" or ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Business-Money-Capture-0464" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	destination = args[0]
	run.call_deferred()

func capture(tag: String) -> bool:
	for _i in 3: await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(destination.path_join("money_" + tag + ".png")) == OK

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var key: String = host.owner
	var apply_action := func(action: String) -> Dictionary:
		return host.request({"key":key, "seq":int(host.world.players[key].seq) + 1, "action":action, "company_0463":true})
	var state: Dictionary = apply_action.call("test_cash_30")
	state = apply_action.call("business3:buy:%d" % int(state.company_0463.market.revision))
	if state.company_0463.company.is_empty(): quit(3); return
	apply_action.call("business3:transfer:personal_cash_to_account:2200")
	apply_action.call("business3:transfer:account_to_personal_bank:300")
	# Position and time only are seeded: finance commands go through actual host validation and save.
	host.world.players[key].place = "cafe"
	var now := 540
	while now < 1050 and Company.customers(now) < 1:
		now += 15
	host.world.seconds = float(now - 480) / 0.8
	apply_action.call("business3:stock")
	apply_action.call("business3:sale_destination:cashbox")
	state = apply_action.call("business3:run")
	var initial_cash := int(state.company_0463.company.get("cashbox", 0))
	for extra_day in [2, 4]:
		host.world.seconds = float(now - 480 + extra_day * 1440) / 0.8
		state = apply_action.call("business3:transfer:cashbox_to_account:150")
	var c: Dictionary = state.company_0463.company
	if int(c.get("balance", 0)) != 1700 or int(c.get("cashbox", 0)) != initial_cash - 300 or int(state.company_0463.personal_bank) != 300:
		push_error("Capture fixture did not get a valid account and cash sale: %s" % str(state.me.msg))
		quit(4)
		return
	game.show_world(state)
	game.open_mobile()
	var phone = game.mobile
	phone.business_screen()
	phone.company_app.select(6)
	if not await capture("account_cash"): quit(5); return
	phone.bank_business_accounts()
	if not await capture("bank"): quit(6); return
	phone.business_screen()
	phone.company_app.money_view.period = 7
	phone.company_app.money_view.metric = 6
	phone.company_app.select(1)
	if not await capture("chart"): quit(7); return
	print("PASS Godot phone captures (account %s; cash %d; graphical period 7 days)" % [c.account_id, int(c.cashbox)])
	quit()
