extends SceneTree
## Native phone -> revised quote -> real authority in an isolated save profile.
const Host = preload("res://host.gd")
const Market = preload("res://business_market_0464.gd")
var failures := 0

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Business-Market-0464" or FileAccess.file_exists(Host.PATH):
		quit(2)
	else:
		run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", why)

func find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix):
		return node
	for child in node.get_children():
		var result := find_button(child, prefix)
		if result != null: return result
	return null

func has_line(node: Node, part: String) -> bool:
	if node is Label and node.text.contains(part):
		return true
	for child in node.get_children():
		if has_line(child, part): return true
	return false

func click(node: Node, prefix: String) -> bool:
	var b := find_button(node, prefix)
	check(b != null and not b.disabled, "button " + prefix)
	if b == null or b.disabled: return false
	b.pressed.emit()
	return true

func capture(tag: String) -> void:
	var output := OS.get_environment("CC0464_MARKET_CAPTURE")
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	for _i in 3: await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join("market_" + tag + ".png")) == OK, "capture " + tag)

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var key: String = host.owner
	host.world.players[key].cash = 20000
	var start: Dictionary = host.world.duplicate(true)
	game.show_world(host.request({"key":key, "company_0463":true}))
	game.open_mobile()
	var phone = game.mobile
	for op in ["rent", "buy"]:
		host.world = start.duplicate(true)
		var state: Dictionary = host.request({"key":key, "company_0463":true})
		var offer: Dictionary = state.company_0463.market
		game.show_world(state)
		phone.business_screen()
		check(has_line(phone.body, "У вас пока нет бизнеса"), "native landing")
		check(find_button(phone.body, "Открыть недвижимость") == null, "does not redirect to external property window")
		var renting: bool = op == "rent"
		if not click(phone.body, "Арендовать бизнес" if renting else "Купить бизнес"): quit(1); return
		check(phone.page == "Бизнес" and phone.body.find_child("CafeMarketRoomPreview", true, false) != null, "catalog uses in-app 3D view")
		check(has_line(phone.body, "Центральная, 5") and has_line(phone.body, "1 рабочее место") and has_line(phone.body, "Ингредиенты"), "terms, location, expense and staffing")
		await capture(op + "_catalog")
		if not click(phone.body, "Выбрать помещение"): quit(1); return
		var total := 1190 if renting else 13800
		check(phone.page == ("Аренда предприятия" if renting else "Покупка предприятия"), "explicit quote page")
		check(has_line(phone.body, "Итого из личных наличных: %d ₽" % total), "correct authoritative total")
		check(has_line(phone.body, "Лицензия: %d ₽" % (0 if renting else 4000)), "clear license amount")
		check(game.queue.is_empty() and host.world.players[key].cash == 20000, "no command or deduction before consent")
		await capture(op + "_quote")
		if not click(phone.body, "Отмена"): quit(1); return
		check(phone.page == "Бизнес" and game.queue.is_empty(), "cancel stays in catalog and spends nothing")
		if not click(phone.body, "Выбрать помещение"): quit(1); return
		var confirm := find_button(phone.body, "Подтвердить")
		if confirm == null or confirm.disabled: quit(1); return
		confirm.pressed.emit()
		confirm.pressed.emit()
		var cmd := "business3:%s:%d:%d" % [op, int(offer.revision), total]
		check(game.queue.count(cmd) == 1, "double tap produces one revision-and-price-bound command")
		game.queue.clear()
		var reply: Dictionary = host.request({"key":key,"seq":phone.social_seq, "action":cmd, "company_0463":true})
		game.show_world(reply)
		phone._process(0.0)
		check(not reply.company_0463.company.is_empty() and int(reply.me.cash) == 20000 - total, "real host acquires business once")
		check(phone.page == "Бизнес" and phone.company_app.tab == 0 and has_line(phone.body, "Расчётный счёт предприятия"), "successful ACK opens overview")
		var again: Dictionary = host.request({"key":key,"seq":int(reply.me.seq) + 1, "action":cmd, "company_0463":true})
		check(int(again.me.cash) == 20000 - total, "stale repeated offer does not repay either premises or license")
	# Refreshing with a quote whose amount is no longer valid cannot charge the updated total.
	host.world = start.duplicate(true)
	var rejected: Dictionary = host.request({"key":key,"seq":int(start.players[key].seq) + 1, "action":"business3:rent:0:0", "company_0463":true})
	check(int(rejected.me.cash) == 20000 and rejected.company_0463.company.is_empty(), "mismatched confirmed amount rejected before mutation")
	check(rejected.me.msg == "Стоимость изменилась. Обновите карточку", "stale price explanation")
	# Already-owned unit and existing license are not paid twice even when they were obtained separately.
	host.world = start.duplicate(true)
	var prior: Dictionary = host.request({"key":key,"seq":int(start.players[key].seq) + 1,"action":"commercial:buy:41:0","company_0463":true})
	check(int(prior.me.cash) == 10200 and int(prior.company_0463.market.buy_premises) == 0, "existing commercial ownership recognized")
	var acquired: Dictionary = host.request({"key":key,"seq":int(prior.me.seq) + 1,"action":"business3:buy:%d:4000" % int(prior.company_0463.market.revision),"company_0463":true})
	check(int(acquired.me.cash) == 6200, "only license charged for existing premises")
	host.world = start.duplicate(true)
	var legacy_player: Dictionary = host.world.players[key]
	legacy_player.business_045 = {"stock":false, "staff":0, "sale_day":-1, "income":0, "expenses":4000, "history":[]}
	var legacy_offer: Dictionary = host.request({"key":key,"company_0463":true})
	check(int(legacy_offer.company_0463.market.buy_license) == 0, "legacy license is recognized")
	var linked: Dictionary = host.request({"key":key,"seq":int(legacy_player.seq) + 1,"action":"business3:buy:0:9800","company_0463":true})
	check(int(linked.me.cash) == 10200, "legacy owner only pays for the new premises")
	if failures == 0: print("PASS 0.4.6.4 in-app acquisition, real purchase and rent, quote binding, cancel, replay, existing property, ACK")
	quit(failures)
