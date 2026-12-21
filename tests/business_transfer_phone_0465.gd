extends SceneTree

const PROFILE := "CityChronicle-QA-Business-Transfer-Phone-0465"
var failures := 0

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists("user://quarter.json"):
		push_error("Isolated transfer phone profile required")
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, text: String):
	if not ok:
		failures += 1
		print("FAIL ", text)

func find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix): return node
	for child in node.get_children():
		var match_ := find_button(child, prefix)
		if match_: return match_
	return null

func tap(phone, text: String) -> bool:
	var b := find_button(phone.body, text)
	check(b != null and not b.disabled, "button available: " + text)
	if not b or b.disabled: return false
	b.pressed.emit()
	return true

func has_text(node: Node, text: String) -> bool:
	if (node is Label or node is Button) and node.text.contains(text): return true
	for child in node.get_children():
		if has_text(child, text): return true
	return false

func amount_editor(node: Node) -> LineEdit:
	if node is LineEdit and node.placeholder_text == "Сумма в рублях": return node
	for child in node.get_children():
		var match_ := amount_editor(child)
		if match_: return match_
	return null

func dispatch(game, phone):
	game.delay = 0
	game._process(0.0)
	phone._process(0.0)

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	game.set_process(false)
	var host = game.host_server
	var key: String = host.owner
	var request := func(action: String) -> Dictionary:
		return host.request({"key": key, "seq": int(host.world.players[key].seq) + 1, "action": action, "company_0463": true})
	var state: Dictionary = request.call("test_cash_30")
	state = request.call("business3:buy:%d" % int(state.company_0463.market.revision))
	game.show_world(state)
	game.open_mobile()
	var phone = game.mobile
	phone.set_process(false)
	phone.business_screen()
	phone.company_app.select(6)
	if not tap(phone, "Внести личные наличные") or not tap(phone, "Проверить перевод") or not tap(phone, "Подтвердить"):
		quit(1); return
	dispatch(game, phone)
	check(int(game.latest.company_0463.company.balance) == 500 and phone.social_seq == -1, "first deposit succeeds and unlocks")
	if not tap(phone, "Внести личные наличные") or not tap(phone, "Проверить перевод") or not tap(phone, "Подтвердить"):
		quit(1); return
	# Cancel the queued operation using the actual game queue button, before network or local dispatch.
	var cancel := find_button(game.upcoming, "")
	check(cancel != null and not cancel.disabled and game.queue.size() == 1, "unsent transfer reaches cancellable queue")
	if cancel: cancel.pressed.emit()
	phone._process(0.0)
	check(game.queue.is_empty() and phone.social_seq == -1 and has_text(phone.body, "не отправлен"), "cancelled transfer clears the guard and gives an explicit result")
	phone.bank_business_accounts()
	if tap(phone, "Вывести средства на личный счёт") and tap(phone, "Проверить перевод") and tap(phone, "Подтвердить"):
		dispatch(game, phone)
	check(int(host.world.players[key].get("savings",0)) == 500 and int(game.latest.company_0463.company.balance) == 0, "withdraws through Bank after cancelled deposit")
	# Two equal transfers, one different, through the real Bank flow; no restart.
	for amount in [200, 200, 100]:
		phone.bank_business_accounts()
		if not tap(phone, "Перевести с личного счёта"): quit(1); return
		var editor := amount_editor(phone.body)
		check(editor != null, "typed amount input")
		if not editor: quit(1); return
		editor.text = "0"
		tap(phone, "Проверить перевод")
		check(has_text(phone.body, "Некорректная сумма") and game.queue.is_empty(), "zero is rejected without a queued action")
		editor.text = str(amount)
		if not tap(phone, "Проверить перевод") or not tap(phone, "Подтвердить"): quit(1); return
		var submit := find_button(phone.body, "Подтвердить")
		check(submit != null and submit.disabled and has_text(phone.body,"обрабатывается") and game.queue.size() == 1, "clear pending state and single queue entry")
		check(phone.back_button.disabled and phone.close_phone_button.disabled,"pending transfer pins phone navigation")
		phone.back_in_app()
		check(phone.page == "Подтверждение перевода бизнеса","back gesture cannot hide unacknowledged transfer")
		if submit: submit.pressed.emit()
		check(game.queue.size() == 1 and has_text(phone.body,"Операция уже выполняется"), "rapid repeat cannot insert another transfer")
		dispatch(game, phone)
		check(phone.social_seq == -1 and phone.page == "Счета бизнеса" and has_text(phone.body,"Перевод выполнен"), "host receipt reopens Bank account and restores controls")
	check(int(host.world.players[key].get("savings",0)) == 0 and int(game.latest.company_0463.company.balance) == 500, "first and repeated deposits reconcile across apps")
	var history: Array = game.latest.company_0463.company.history
	check(history.size() >= 3 and history[0].transaction_id != history[1].transaction_id and history[1].transaction_id != history[2].transaction_id, "equal amounts still have unique ids")
	state = request.call("business3:transfer:account_to_personal_bank:400")
	host.world.seconds = 300.0
	state = request.call("business3:hire_npc:1")
	check(int(state.company_0463.company.get("reserved",0)) == 100, "wage fully reserves a 100 ruble balance")
	game.show_world(state)
	phone.bank_business_accounts()
	if tap(phone, "Вывести средства на личный счёт"):
		check(has_text(phone.body,"Зарезервировано 100 ₽") and has_text(phone.body,"Средства зарезервированы"), "reservation explains why withdrawal is unavailable")
	if failures == 0: print("PASS real phone deposits, cancelled queue recovery and reserved withdrawal UI")
	quit(failures)
