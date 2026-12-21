extends SceneTree
const Money = preload("res://business_money_view_0464.gd")
var failures := 0

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Business-Money-0464" or FileAccess.file_exists("user://quarter.json"):
		push_error("Isolated business money test profile required")
		quit(2)
	else:
		call_deferred("run")

func check(expectation: bool, description: String) -> void:
	if expectation: return
	failures += 1
	print("FAIL ", description)

func button(base: Node, prefix: String) -> Button:
	if base is Button and base.text.begins_with(prefix): return base
	for child in base.get_children():
		var result := button(child, prefix)
		if result: return result
	return null

func tap(phone, prefix: String) -> bool:
	var found := button(phone.body, prefix)
	check(found != null and not found.disabled, "available button: " + prefix)
	if found and not found.disabled:
		found.pressed.emit()
		return true
	return false

func has_label(base: Node, query: String) -> bool:
	if base is Label and base.text.contains(query): return true
	for child in base.get_children():
		if has_label(child, query): return true
	return false

func get_plot(base: Node):
	if base is Money.SeriesPlot: return base
	for child in base.get_children():
		var result = get_plot(child)
		if result: return result
	return null

func fixture() -> Dictionary:
	return {"market":{}, "company":{"balance":870,"cashbox":125,"available":620,"reserved":250,
		"account_id":"C-104","opened_minute":null,"tenure":"owned","units":1,"sale_destination":"account",
		"staffing":{},"history":[{"id":3,"kind":"wage","label":"Зарплата бариста","minute":679,"day":0,
			"source":"account","target":"employee","status":"ok","amount":-250},
			{"id":2,"kind":"sales","label":"Ранняя продажа","minute":null,"day":0,"amount":100}],
		"serial":3,"periods":{"0":{"balance":870,"cashbox":125,"sales":100,"cogs":500,"wage":-250,"sales_count":1}}},
		"personal_bank":600,"status":"На смене"}

func run():
	check(Money.series({"periods":{"0":{"balance":100}}}, 14, 7).is_empty(), "no phantom operations in selected period")
	var points := Money.series({"periods":{"0":{"balance":100},"3":{"sales":100,"cogs":300,"cashbox":50}}}, 4, 3)
	check(points.size() == 3 and points[0].balance == 100 and points[0].cashbox == null, "past balances carry forward without inventing unknown cash")
	check(points[1].profit == -200 and points[2].cashbox == 50, "negative result and both balances survive rollup")
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	game.latest.company_0463 = fixture()
	game.open_mobile()
	var phone = game.mobile
	phone.business_screen()
	if not tap(phone, "Деньги"): quit(1); return
	check(has_label(phone.body, "870 ₽") and has_label(phone.body, "125 ₽") and has_label(phone.body, "250 ₽"), "separate account, cash and reserve")
	check(has_label(phone.body, "11:19") and has_label(phone.body, "Счёт бизнеса → Работник"), "timed history shows source and recipient")
	check(has_label(phone.body, "Ранняя продажа"), "legacy entry with no opening time or time of day is still displayed")
	phone.bank()
	if not tap(phone, "Счета бизнеса") or not tap(phone, "Перевести с личного счёта"):
		quit(1)
		return
	check(phone.page == "Перевод бизнеса" and has_label(phone.body, "600 ₽"), "bank shows the same account and authoritative personal balance")
	if not tap(phone, "Проверить перевод"): quit(1); return
	check(game.queue.is_empty() and has_label(phone.body, "Личный счёт — 100 ₽") and has_label(phone.body, "1370 ₽"), "confirmation previews balances before dispatch")
	tap(phone, "Подтвердить")
	var submit := button(phone.body, "Подтвердить")
	check(submit != null and submit.disabled and has_label(phone.body, "обрабатывается"), "pending state is visible and double tap disabled")
	if submit: submit.pressed.emit()
	check(game.queue.count("business3:transfer:personal_bank_to_account:500") == 1, "one pending command despite double tap")
	game.queue.clear()
	game.latest.company_0463.company.balance = 1370
	game.latest.company_0463.company.serial = 4
	game.me.seq = phone.social_seq
	game.me.msg = "Средства переведены"
	phone.note_company_transfer_result("business3:transfer:personal_bank_to_account:500",int(game.me.seq),"success","Средства переведены")
	phone._process(0.0)
	check(phone.page == "Счета бизнеса" and has_label(phone.body, "1370 ₽") and has_label(phone.body, "Средства переведены"), "ACK refreshes same Bank page and result")
	phone.business_screen()
	if not tap(phone, "Финансы"): quit(1); return
	phone.company_app.money_view.metric = 2
	phone.company_app.show()
	var plot = get_plot(phone.body)
	check(plot != null, "chart with transaction data renders")
	if plot:
		plot.select_at(20.0)
		check(has_label(phone.body, "-650 ₽"), "touch reveals the actual negative value")
	game.latest.minutes = 1440
	phone.company_app.sync(0.8)
	check(get_plot(phone.body) == null and has_label(phone.body, "За выбранный период пока нет операций"), "new day with no new ledger events refreshes active chart")
	var unchanged: int = phone.screen_revision
	game.latest.minutes = 1490
	phone.company_app.sync(0.8)
	check(phone.screen_revision == unchanged, "no rebuild on an ordinary minute tick")
	if failures == 0: print("PASS Business money, Bank shared account, transfer confirmation/ACK, signed chart values and empty periods")
	quit(failures)
