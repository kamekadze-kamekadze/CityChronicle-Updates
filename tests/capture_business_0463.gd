extends SceneTree
## Real Compatibility screenshots of host-confirmed business state in an isolated test world.
const Host = preload("res://host.gd")
const Company = preload("res://business_company_0463.gd")
var destination := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless" or ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Business-Capture-0463" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	destination = args[0]
	run.call_deferred()

func capture(tag: String) -> bool:
	for _i in 3: await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(destination.path_join("business_" + tag + ".png")) == OK

func run() -> void:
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
	game.show_world(state)
	game.open_mobile()
	var phone = game.mobile
	if not await capture("launcher"):
		quit(3)
		return
	if game.latest.get("company_0463", {}).is_empty():
		game.show_world(host.request({"key":key, "company_0463":true}))
	phone.business_screen()
	if not await capture("market"):
		quit(4)
		return
	var revision := int(state.company_0463.market.revision)
	state = apply_action.call("business3:buy:%d" % revision)
	if state.company_0463.company.is_empty():
		push_error("Business acquisition failed: %s" % str(state.get("me", {}).get("msg", "")))
		quit(5)
		return
	apply_action.call("business3:fund:1600")
	# Place the synthetic test character in the café and choose a valid customer window.
	# The host still validates and commits actual stock and the sale.
	host.world.players[key].place = "cafe"
	var now := 540
	while now < 1050 and Company.customers(now) < 1:
		now += 15
	host.world.seconds = float(now - 480) / 0.8
	apply_action.call("business3:stock")
	state = apply_action.call("business3:run")
	if int(state.company_0463.company.periods.get("0", {}).get("sales", 0)) <= 0:
		push_error("No actual business sale in fixture: %s" % str(state.get("me", {}).get("msg", "")))
		quit(6)
		return
	game.show_world(state)
	phone.business_screen()
	if not await capture("overview"):
		quit(7)
		return
	phone.company_app.select(1)
	if not await capture("finances"):
		quit(8)
		return
	phone.company_app.select(2)
	var sc := phone.body.get_child(1) as ScrollContainer
	await process_frame
	sc.scroll_vertical = 195
	if not await capture("personnel"):
		quit(9)
		return
	print("PASS Compatibility rendered real Business UI with authoritative market, sale and candidates")
	quit()
