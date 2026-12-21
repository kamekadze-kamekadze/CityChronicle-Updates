extends SceneTree
## Test the real in-game phone and its intent dispatch in an isolated profile.
const App = preload("res://business_app_0463.gd")
var failures := 0

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Business-Phone-0463" or FileAccess.file_exists("user://quarter.json"):
		push_error("Isolated business test profile required")
		quit(2)
	else: call_deferred("run")

func check(ok: bool, description: String):
	if not ok:
		failures += 1
		print("FAIL ", description)

func named_button(base: Node, title: String) -> Button:
	if base is Button and base.text.begins_with(title): return base
	for child in base.get_children():
		var answer := named_button(child, title)
		if answer != null: return answer
	return null

func text_exists(base: Node, needle: String) -> bool:
	if base is Label and base.text.contains(needle): return true
	for child in base.get_children():
		if text_exists(child, needle): return true
	return false

func fixture() -> Dictionary:
	return {"market":{"buy":true,"rent":true,"buy_price":13800,"buy_premises":9800,"buy_license":4000,"rent_price":1190,"premises":false,"revision":3,"status":"Городское предложение"}, "company":{}, "status":"Работает", "offers":[], "vacancies":[], "employment":[], "candidates":[],"players":[]}

func company() -> Dictionary:
	return {"balance":870,"available":620,"units":1,"tenure":"owned","opening":480,"closing":1080,"days":31,
		"periods":{"0":{"fund":800,"sales":900,"cogs":500,"wage":-250,"balance":870,"sales_count":1}},
		"history":[{"day":0,"kind":"wage","label":"Оплата сотруднику","amount":-250},{"day":0,"kind":"fund","label":"Пополнение владельцем","amount":800}],
		"staffing":{"contract":{},"vacancy":false,"applicants":{}}, "notifications":["Ингредиенты на складе"]}

func capture(filename: String):
	var out := OS.get_environment("CC0463_CAPTURE")
	if out.is_empty(): return
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(filename)) == OK, filename)

func run():
	check(App.sums([{"day":8,"kind":"fund","amount":1000},{"day":8,"kind":"sale","amount":900,"cost":500},{"day":8,"kind":"wage","amount":-250},{"day":0,"kind":"sale","amount":99}],8,7).profit == 150, "exclude owner funding and prior periods")
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	game.me.cash = 20000
	game.latest.company_0463 = fixture()
	game.open_mobile()
	var phone = game.mobile
	check(phone.shell.apps.back()[0] == "Бизнес", "app is on handset launcher")
	phone.shell.launch(phone.shell.apps.size() - 1)
	check(phone.page == "Бизнес", "real home launcher opens app")
	check(text_exists(phone.body, "У вас пока нет бизнеса"), "empty UI describes absence")
	var purchase := named_button(phone.body, "Купить бизнес")
	var rental := named_button(phone.body, "Арендовать")
	check(purchase != null and not purchase.disabled and rental != null and not rental.disabled, "real catalog allows actual quote")
	await capture("business-market.png")
	if purchase == null:
		quit(1)
		return
	purchase.pressed.emit()
	named_button(phone.body, "Выбрать помещение").pressed.emit()
	check(game.queue.is_empty() and phone.page == "Покупка предприятия", "nothing committed at quote")
	var confirm := named_button(phone.body, "Подтвердить")
	confirm.pressed.emit()
	confirm.pressed.emit()
	check(game.queue.count("business3:buy:3:13800") == 1, "double click commits one authoritative command with revision")
	game.queue.clear()
	game.latest.rejected_seq = phone.social_seq
	game.me.msg = "Не удалось сохранить мир. Операция отменена"
	phone._process(0.0)
	check(phone.social_seq == -1 and text_exists(phone.body, "Операция отменена"), "rejected persistence clears pending and shows rollback")
	game.latest.erase("rejected_seq")
	game.latest.company_0463 = fixture()
	game.latest.company_0463.company = company()
	game.latest.company_0463.candidates = [{"id":1,"name":"Мила Орлова","age":19,"qualification":"Начинающий","wage":219,"skills":{"craft":35,"speed":46,"quality":42,"social":60,"reliability":58,"learning":82},"experience":0,"start":480,"end":1080,"days":31}]
	phone.business_screen()
	check(text_exists(phone.body,"+150 ₽"), "overview shows profit excluding owner funding")
	await capture("business-overview.png")
	named_button(phone.body, "Финансы").pressed.emit()
	check(text_exists(phone.body,"Оборот / выручка · 900 ₽"), "financial screen uses recorded sale")
	check(text_exists(phone.body,"Динамика по игровому времени"), "charts mounted")
	await capture("business-finance.png")
	named_button(phone.body, "Деньги").pressed.emit()
	named_button(phone.body, "Вывести средства").pressed.emit()
	check(text_exists(phone.body,"620 ₽"), "withdrawal presents available balance rather than reserved portions")
	phone.back_in_app()
	named_button(phone.body, "Персонал").pressed.emit()
	check(text_exists(phone.body,"Мила Орлова"), "candidate rendered")
	check(text_exists(phone.body,"Профессионализм 35"), "actual skill value rendered")
	await capture("business-staff.png")
	var hire := named_button(phone.body, "Нанять •")
	check(hire != null and not hire.disabled, "candidate can be selected")
	if hire != null: hire.pressed.emit()
	check(phone.page == "Нанять бариста", "hire previews terms first")
	phone.back_in_app()
	named_button(phone.body, "Управление").pressed.emit()
	check(text_exists(phone.body, "Не активированы"), "taxes off")
	if failures == 0: print("PASS 0.4.6.3 actual Business phone launcher, quote, finance, personnel, and management")
	quit(failures)
