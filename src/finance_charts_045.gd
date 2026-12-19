extends RefCounted
## Read-only snapshots; no processing or drawing until the phone opens the page.
const BankLedger = preload("res://bank_045.gd")
const Career = preload("res://career_045.gd")
const Business = preload("res://business_045.gd")
const INK := Color("#9ae1ca")
const DEBIT := Color("#f6a591")

class Chart extends Control:
	var values := PackedFloat64Array()
	var connect_points := false
	func _ready() -> void:
		custom_minimum_size = Vector2(0, 74)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: queue_redraw()
	func _draw() -> void:
		if values.is_empty(): return
		var low := 0.0
		var high := 0.0
		for value in values:
			low = minf(low, value)
			high = maxf(high, value)
		var span := maxf(1.0, high - low)
		var origin := 5.0 + (size.y - 10.0) * high / span
		var slot := maxf(1.0, (size.x - 10.0) / values.size())
		draw_line(Vector2(5, origin), Vector2(size.x - 5, origin), Color("#607883"))
		var last := Vector2.ZERO
		for i in range(values.size()):
			var value := values[i]
			var x := 5.0 + slot * (i + 0.5)
			var y := origin - value * (size.y - 10.0) / span
			var now := Vector2(x, y)
			var tint := INK if value >= 0 else DEBIT
			if connect_points:
				if i > 0: draw_line(last, now, tint, 2.0, true)
				draw_circle(now, 2.0, tint)
			else:
				draw_rect(Rect2(x - slot * 0.3, minf(y, origin), slot * 0.6, maxf(1.0, absf(origin - y))), tint)
			last = now

static func label(parent: Container, content: String) -> void:
	var node := Label.new()
	node.text = content
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_font_size_override("font_size", 14)
	parent.add_child(node)

static func chart(parent: Container, title: String, values: PackedFloat64Array, connect_points := false) -> void:
	label(parent, title)
	if values.is_empty():
		label(parent, "Пока нет записей.")
		return
	var node := Chart.new()
	node.values = values
	node.connect_points = connect_points
	parent.add_child(node)

static func summarize(p: Dictionary, day: int) -> Dictionary:
	var out := {"trail": PackedFloat64Array(), "salary": PackedFloat64Array(), "expenses": {}, "income": [0, 0, 0], "outgo": [0, 0, 0]}
	var periods := [1, 7, 30]
	var finance = p.get("finance_045", {})
	var rows = finance.get("history", []) if finance is Dictionary else []
	var total := 0
	if rows is Array:
		for row in rows.slice(maxi(0, rows.size() - BankLedger.HISTORY_LIMIT)):
			if not row is Dictionary or row.get("result") != "ok": continue
			var raw = row.get("amount", 0)
			var date = row.get("date", -1)
			if not Career.whole(raw, 1, 9007199254740000) or not Career.whole(date, 0, day): continue
			var amount := int(raw)
			var kind := str(row.get("type", ""))
			var delta := amount if row.get("target") == "cash" else (-amount if row.get("source") == "cash" else 0)
			if kind == "transfer_in": delta = amount
			elif kind == "transfer_out": delta = -amount
			if delta != 0:
				if out.trail.is_empty(): out.trail.append(0.0)
				total += delta
				out.trail.append(float(total))
			var income := kind.begins_with("income:") or kind == "deposit_interest"
			var expense := kind.begins_with("expense:")
			for i in range(periods.size()):
				if day - int(date) >= periods[i]: continue
				if income: out.income[i] += amount
				elif expense: out.outgo[i] += amount
			if expense and day - int(date) < 30:
				var category := kind.trim_prefix("expense:")
				out.expenses[category] = int(out.expenses.get(category, 0)) + amount
	var daily = finance.get("daily_0451", {}) if finance is Dictionary else {}
	if daily is Dictionary:
		for offset in range(BankLedger.ROLLUP_DAYS):
			var bucket = daily.get(str(day - offset), {})
			if not bucket is Dictionary: continue
			var archived_income = bucket.get("income", 0)
			if not BankLedger.whole(archived_income, 0, BankLedger.CASH_LIMIT): archived_income = 0
			var archived_expense := 0
			for category in BankLedger.EXPENSE_CATEGORIES:
				var amount = bucket.get(category, 0)
				if not BankLedger.whole(amount, 1, BankLedger.CASH_LIMIT): continue
				var value := int(amount)
				archived_expense += value
				out.expenses[category] = int(out.expenses.get(category, 0)) + value
			for i in range(periods.size()):
				if offset < periods[i]:
					out.income[i] += int(archived_income)
					out.outgo[i] += archived_expense
	var payroll: Array = Career.profile(p).history
	for i in range(payroll.size() - 1, -1, -1):
		var row: Dictionary = payroll[i]
		if row.event == "Зарплата" and int(row.amount) > 0:
			out.salary.append(float(row.amount))
	return out

static func attach(parent: Container, p: Dictionary, day: int) -> void:
	var data := summarize(p, day)
	label(parent, "Учтённые доходы / расходы / разница. Переводы между своими счетами и основной долг не считаются расходом или доходом.")
	for i in range(3):
		label(parent, "%s: +%d / −%d / %+d ₽" % [["День", "7 дней", "30 дней"][i], data.income[i], data.outgo[i], int(data.income[i]) - int(data.outgo[i])])
	chart(parent, "Отмеченные в журнале движения наличных, ₽ • накопительно", data.trail, true)
	chart(parent, "Зарплата за последние карьерные смены, ₽", data.salary, true)
	var names: Array = data.expenses.keys()
	names.sort_custom(func(a, b): return data.expenses[a] > data.expenses[b])
	var spending := PackedFloat64Array()
	var captions := PackedStringArray()
	var translated := {"retail":"Покупки", "housing":"Жильё", "family":"Семья", "work":"Работа", "business":"Бизнес", "services":"Услуги", "other":"Прочее"}
	for key in names:
		spending.append(-float(data.expenses[key]))
		captions.append("%s: %d ₽" % [translated.get(key, key), data.expenses[key]])
	chart(parent, "Расходы по категориям · 30 дней", spending)
	if not captions.is_empty(): label(parent, "  •  ".join(captions))
	var family = p.get("household", {})
	if family is Dictionary and not family.is_empty():
		var fund := int(family.get("fund", 0))
		var due := int(family.get("due", 0))
		chart(parent, "Семейная касса и текущий счёт: %d и %d ₽" % [fund, due], PackedFloat64Array([fund, -due]))
	var business := Business.book(p)
	if not business.is_empty():
		var amounts := PackedFloat64Array()
		var entries: Array = business.history
		var bucket := {}
		for row in entries.slice(0, Business.HISTORY_CAP):
			if row is Dictionary and Career.whole(row.get("day"), 0, day) and Career.whole(row.get("amount"), -Business.CASH_CAP, Business.CASH_CAP):
				bucket[int(row.day)] = int(bucket.get(int(row.day), 0)) + int(row.amount)
		var days := bucket.keys()
		days.sort()
		for date in days: amounts.append(float(bucket[date]))
		chart(parent, "Чистый поток стойки по записанным дням, ₽", amounts)
		label(parent, "Итог стойки: %+d ₽" % (int(business.income) - int(business.expenses)))

static func attach_career(parent: Container, p: Dictionary, id: String) -> void:
	var xp := int(Career.profile(p).xp.get(id, 0))
	var meter := ProgressBar.new()
	meter.max_value = 100
	meter.value = xp
	meter.show_percentage = false
	meter.custom_minimum_size.y = 8
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(meter)
	label(parent, "Опыт профессии: %d из 100" % xp)
