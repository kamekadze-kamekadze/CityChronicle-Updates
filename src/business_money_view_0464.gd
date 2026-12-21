extends RefCounted
## Phone presentation only. Financial state always arrives in the verified host projection.
const Mint := Color("a0ecd6")
const Warm := Color("ffe0a2")
const Red := Color("ff9e9e")
const PERIODS := [1, 7, 30, 365]
const LIMIT := 1000000000
const ROUTES := {
	"personal_cash_to_account":["Личные наличные", "Расчётный счёт", "Внести личные наличные"],
	"personal_bank_to_account":["Личный счёт", "Расчётный счёт", "Перевести с личного счёта"],
	"account_to_personal_bank":["Расчётный счёт", "Личный счёт", "Вывести средства на личный счёт"],
	"account_to_cashbox":["Расчётный счёт", "Касса предприятия", "Перевести в кассу"],
	"cashbox_to_account":["Касса предприятия", "Расчётный счёт", "Внести кассу на счёт"],
}
const FILTERS := ["Все", "Выручка", "Зарплаты", "Закупки", "Аренда", "Пополнения", "Вывод", "Переводы"]
const FILTER_KINDS := ["", "sales", "wage", "supplies", "rent", "fund", "withdraw", "transfer"]
const METRICS := ["Выручка", "Расходы", "Прибыль", "Оборот", "Зарплаты", "Закупки", "Счёт", "Касса"]
const KEYS := ["sales", "expenses", "profit", "turnover", "wage", "supplies", "balance", "cashbox"]
const WAGE_AND_RENT := ["wage", "rent", "license", "tax"]

var period := 1
var metric := 0
var filter := 0
var offset := 0

func render(parent: VBoxContainer, app, data: Dictionary, in_bank: bool, refresh: Callable) -> void:
	var company: Dictionary = data.get("company", {})
	if company.is_empty():
		app.label(parent, "Данные ещё не получены." if data.is_empty() else "У вас пока нет счета предприятия.", 15, Warm)
		return
	var summary: VBoxContainer = app.card(parent)
	var balance := int(company.get("balance", 0))
	var cashbox := int(company.get("cashbox", 0))
	var available := int(company.get("available", balance))
	app.label(summary, "Кофейная точка «Липа»", 18, Mint)
	app.label(summary, "Расчётный счёт № %s" % str(company.get("account_id", "ожидает операции")), 14)
	app.label(summary, "Расчётный счёт • %d ₽" % balance, 18, Mint)
	if not in_bank:
		app.label(summary, "Касса предприятия • %d ₽" % cashbox, 18, Mint)
		app.label(summary, "Всего %d ₽ • доступно %d ₽" % [balance + cashbox, available + cashbox])
	app.label(summary, "На счёте доступно %d ₽ · резерв %d ₽" % [available, int(company.get("reserved", balance - available))], 13)
	app.label(summary, "Статус: %s" % ("предприятие приостановлено" if company.get("closed", false) else "действующий"), 13)
	var opened = company.get("opened_minute")
	if opened != null: app.label(summary, "Открыт: %s" % stamp(int(opened)), 12)
	var due := int(data.get("market", {}).get("lease_until", 0))
	if due > 0:
		app.label(summary, "Окончание аренды: %s. Продление вручную." % stamp(due), 13, Warm)
	else:
		app.label(summary, "Автоматических обязательных списаний нет.", 13)
	var funds: VBoxContainer = app.card(parent)
	app.label(funds, "Переводы", 17, Mint)
	for route in ROUTES:
		if in_bank and route not in ["personal_bank_to_account", "account_to_personal_bank"]: continue
		app.button(funds, ROUTES[route][2], picker.bind(app, route, in_bank, refresh), route == "personal_bank_to_account")
	if not in_bank:
		var sale: VBoxContainer = app.card(parent)
		var destination := str(company.get("sale_destination", "account"))
		app.label(sale, "Оплата за проданную партию", 17, Mint)
		app.label(sale, "Выручка поступает %s. Каждая продажа пополняет только один баланс." %
			("в кассу предприятия" if destination == "cashbox" else "на расчётный счёт"), 13)
		var row := HBoxContainer.new()
		sale.add_child(row)
		for target in ["account", "cashbox"]:
			var selector: Button = app.button(row, "На счёт" if target == "account" else "В кассу",
				choose_sale.bind(app, target, refresh), destination == target)
			selector.disabled = target == destination
	transactions(parent, app, company)

static func stamp(minute: int) -> String:
	return "День %d, %02d:%02d" % [int(minute / 1440) + 1, int(minute / 60) % 24, minute % 60]

func choose_sale(app, target: String, refresh: Callable) -> void:
	app.phone.company_send("sale_destination:" + target, refresh)

func snapshots(app) -> Dictionary:
	var data: Dictionary = app.view()
	var c: Dictionary = data.get("company", {})
	return {"Личные наличные":int(app.phone.game.me.get("cash", 0)),
		"Личный счёт":int(data.get("personal_bank", app.phone.game.me.get("savings", 0))),
		"Расчётный счёт":int(c.get("balance", 0)), "Касса предприятия":int(c.get("cashbox", 0))}

func picker(app, route: String, in_bank: bool, refresh: Callable) -> void:
	var terms: Array = ROUTES[route]
	app.phone.screen("Перевод бизнеса")
	app.phone.back_to(refresh)
	var col: VBoxContainer = app.phone.mail_scroll()
	var head: VBoxContainer = app.card(col)
	app.label(head, "%s → %s" % [terms[0], terms[1]], 17, Mint)
	var data: Dictionary = app.view()
	var company: Dictionary = data.get("company", {})
	if company.is_empty():
		app.label(head, "Нет свежих данных счёта. Обновите и повторите.", 14, Warm)
		app.button(col, "Обновить", picker.bind(app, route, in_bank, refresh), true)
		return
	var funds := snapshots(app)
	var from_account := route.begins_with("account_to")
	var balance := int(company.get("balance", 0))
	var reserved := int(company.get("reserved", 0))
	var max_amount := clampi(int(company.get("available", balance)) if from_account else int(funds[terms[0]]), 0, LIMIT)
	if from_account:
		app.label(head, "Расчётный счёт: %d ₽ · Зарезервировано %d ₽" % [balance, reserved], 14)
	if route == "account_to_personal_bank":
		app.label(head, "Получатель: личный счёт № %06d" % int(app.phone.game.me.id), 14)
	app.label(head, "Доступно: %d ₽" % max_amount, 14)
	if max_amount <= 0:
		app.label(head, "Средства зарезервированы для зарплаты." if from_account and reserved > 0 else "Недостаточно средств на счёте-источнике.", 14, Warm)
		app.button(col, "Назад", refresh)
		return
	var amount := LineEdit.new()
	amount.placeholder_text = "Сумма в рублях"
	amount.text = str(mini(500, max_amount))
	amount.max_length = 12
	amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	amount.custom_minimum_size.y = 44
	col.add_child(amount)
	var feedback: Label = app.label(col, "", 14, Warm)
	app.button(col, "Проверить перевод", func():
		var raw := amount.text.strip_edges()
		if not raw.is_valid_int() or int(raw) <= 0:
			feedback.text = "Некорректная сумма. Введите целое число больше нуля."
			return
		var current := snapshots(app)
		var c: Dictionary = app.view().get("company", {})
		var value := int(raw)
		var limit := mini(LIMIT, int(c.get("available",0)) if from_account else int(current[terms[0]]))
		if c.is_empty() or value > limit:
			feedback.text = "Недостаточно доступных средств. Часть денег зарезервирована." if from_account and int(c.get("reserved",0)) > 0 else "Недостаточно доступных средств или превышен лимит."
			return
		app.phone.screen("Подтверждение перевода бизнеса")
		app.phone.back_to(picker.bind(app, route, in_bank, refresh))
		var confirm: VBoxContainer = app.phone.mail_scroll()
		var box: VBoxContainer = app.card(confirm)
		app.label(box, "%s → %s" % [terms[0], terms[1]], 16, Mint)
		app.label(box, "Сумма: %d ₽" % value)
		if route == "account_to_personal_bank":
			app.label(box, "Получатель: личный счёт № %06d" % int(app.phone.game.me.id), 14)
		if from_account:
			app.label(box, "Баланс %d ₽ · резерв %d ₽ · доступно %d ₽" %
				[int(c.get("balance",0)), int(c.get("reserved",0)), int(c.get("available",0))], 14)
		app.label(box, "После перевода:\n%s — %d ₽\n%s — %d ₽" %
			[terms[0], int(current[terms[0]]) - value, terms[1], int(current[terms[1]]) + value])
		var status: Label = app.label(confirm, "", 14, Warm)
		var submit: Button = app.button(confirm, "Подтвердить", func(): pass, true)
		var cancel: Button = app.button(confirm, "Отмена", refresh)
		submit.pressed.connect(func(): app.phone.send_company_transfer("transfer:%s:%d" % [route, value], refresh, status, submit, cancel)), true)

func transactions(parent: VBoxContainer, app, company: Dictionary) -> void:
	var log: VBoxContainer = app.card(parent)
	app.label(log, "История операций", 17, Mint)
	var selector := OptionButton.new()
	selector.custom_minimum_size.y = 43
	for name_ in FILTERS: selector.add_item(name_)
	selector.select(filter)
	log.add_child(selector)
	var list := VBoxContainer.new()
	log.add_child(list)
	selector.item_selected.connect(func(i: int):
		filter = i
		offset = 0
		history_rows(list, app, company))
	history_rows(list, app, company)

func history_rows(list: VBoxContainer, app, company: Dictionary) -> void:
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	var rows: Array = company.get("history", []).filter(func(event): return event is Dictionary and (filter == 0 or event.get("kind") == FILTER_KINDS[filter]))
	offset = clampi(offset, 0, maxi(0, (rows.size() - 1) / 8))
	if rows.is_empty(): app.label(list, "Нет операций по этому фильтру.", 13)
	for item in rows.slice(offset * 8, offset * 8 + 8):
		var timestamp = item.get("minute")
		var when := stamp(int(timestamp)) if timestamp != null else "День %d" % (int(item.get("day", 0)) + 1)
		var counterparty := ""
		var source := str(item.get("source", ""))
		var target := str(item.get("target", ""))
		if not source.is_empty() and not target.is_empty(): counterparty = "\n%s → %s" % [channel_label(source), channel_label(target)]
		app.label(list, "%s · №%s\n%s · %+d ₽%s\n%s" %
			[when, str(item.get("transaction_id", item.get("id", "—"))), str(item.get("label", "")), int(item.get("amount", 0)),
			counterparty, "Проведено" if item.get("status", "ok") in ["ok", "posted"] else str(item.status)], 13)
	if offset > 0: app.button(list, "Более новые", func(): offset -= 1; history_rows(list, app, company))
	if (offset + 1) * 8 < rows.size(): app.button(list, "Более ранние", func(): offset += 1; history_rows(list, app, company))

static func channel_label(id: String) -> String:
	return {"personal_cash":"Личные наличные", "personal_bank":"Личный счёт", "account":"Счёт бизнеса",
		"cashbox":"Касса бизнеса", "customers":"Покупатели", "supplier":"Поставщик", "employee":"Работник",
		"landlord":"Арендодатель", "city":"Город"}.get(id, id)

## Stable length at every period; an untouched day is a real zero for activity but
## not a fabricated previous balance. Prior balance snapshots are carried forward.
static func series(company: Dictionary, day: int, span: int) -> Array:
	var periods: Dictionary = company.get("periods", {})
	var start := maxi(0, day - span + 1)
	var width := day - start + 1
	var count := mini(width, 12)
	if count <= 0: return []
	var previous := Vector2i(-1, -1)
	var last_a := -1
	var last_c := -1
	for key in periods:
		var index := int(key)
		if index >= start or not periods[key] is Dictionary: continue
		if index >= last_a and periods[key].has("balance"):
			last_a = index
			previous.x = int(periods[key].balance)
		if index >= last_c and periods[key].has("cashbox"):
			last_c = index
			previous.y = int(periods[key].cashbox)
	var points: Array = []
	var has_operations := false
	for i in count:
		var first := start + width * i / count
		var last := start + width * (i + 1) / count - 1
		var point := {"first":first,"last":last,"sales":0,"expenses":0,"profit":0,"turnover":0,
			"wage":0,"supplies":0,"balance":null,"cashbox":null}
		for d in range(first, last + 1):
			var row: Dictionary = periods.get(str(d), {})
			if row.is_empty(): continue
			has_operations = true
			var income := int(row.get("sales", 0))
			var costs := absi(int(row.get("cogs", 0)))
			for key in WAGE_AND_RENT: costs += absi(int(row.get(key, 0)))
			point.sales += income
			point.expenses += costs
			point.wage += absi(int(row.get("wage", 0)))
			point.supplies += absi(int(row.get("supplies", 0)))
			if row.has("balance"): previous.x = int(row.balance)
			if row.has("cashbox"): previous.y = int(row.cashbox)
		point.profit = point.sales - point.expenses
		point.turnover = point.sales
		point.balance = previous.x if previous.x >= 0 else null
		point.cashbox = previous.y if previous.y >= 0 else null
		points.append(point)
	return points if has_operations else []

func chart(parent: VBoxContainer, app, company: Dictionary, day: int, refresh: Callable) -> void:
	var box: VBoxContainer = app.card(parent)
	app.label(box, "Динамика по игровому времени", 16, Mint)
	var toggles := HBoxContainer.new()
	box.add_child(toggles)
	var labels := ["День", "Неделя", "Месяц", "Год"]
	for i in PERIODS.size():
		app.button(toggles, labels[i], func(): period = PERIODS[i]; refresh.call(), period == PERIODS[i])
	var points := series(company, day, period)
	if points.is_empty():
		app.label(box, "За выбранный период пока нет операций", 13)
		return
	var picker_btn := OptionButton.new()
	picker_btn.custom_minimum_size.y = 43
	for name_ in METRICS: picker_btn.add_item(name_)
	picker_btn.select(metric)
	picker_btn.item_selected.connect(func(i: int): metric = i; refresh.call())
	box.add_child(picker_btn)
	if not points.any(func(p): return p[KEYS[metric]] != null):
		app.label(box, "Для этого показателя нет сохранённых остатков.", 13)
		return
	var detail := app.label(box, "Нажмите на точку графика", 13, Warm) as Label
	var plot := SeriesPlot.new()
	plot.values = points
	plot.key = KEYS[metric]
	plot.detail = detail
	plot.custom_minimum_size.y = 126
	plot.resized.connect(plot.queue_redraw)
	plot.tooltip_text = "Коснитесь графика, чтобы увидеть сумму"
	box.add_child(plot)
	app.label(box, "Дни %d–%d · ₽" % [int(points.front().first) + 1, int(points.back().last) + 1], 12)

class SeriesPlot extends Control:
	var values: Array
	var key: String
	var detail: Label
	var active := -1
	func x_at(i: int) -> float:
		return lerpf(10.0, size.x - 10.0, (float(i) + 0.5) / values.size())

	func _draw() -> void:
		var low := 0.0
		var high := 0.0
		for item in values:
			if item[key] == null: continue
			low = minf(low, float(item[key]))
			high = maxf(high, float(item[key]))
		var height := size.y - 16.0
		var span := maxf(1, high - low)
		var baseline := 8.0 + (high / span) * height
		draw_line(Vector2(0, baseline), Vector2(size.x, baseline), Color("52707e"), 1)
		var before := Vector2.INF
		for i in values.size():
			if values[i][key] == null:
				before = Vector2.INF
				continue
			var value := float(values[i][key])
			var node := Vector2(x_at(i), 8.0 + (high - value) / span * height)
			var color := Color("ff9e9e") if value < 0 else Color("a0ecd6")
			if before != Vector2.INF: draw_line(before, node, color, 2, true)
			draw_circle(node, 5 if i == active else 3, color, true, -1, true)
			before = node

	func select_at(x: float) -> void:
		active = clampi(floori((x - 10.0) / maxf(1.0, size.x - 20.0) * values.size()), 0, values.size() - 1)
		var row: Dictionary = values[active]
		var dates := "День %d" % (int(row.first) + 1) if row.first == row.last else "Дни %d–%d" % [int(row.first) + 1, int(row.last) + 1]
		detail.text = "%s · %s" % [dates, "%d ₽" % int(row[key]) if row[key] != null else "нет данных"]
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch and not event.pressed:
			select_at(event.position.x)
			accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			select_at(event.position.x)
			accept_event()
