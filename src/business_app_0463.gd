extends RefCounted
## Present only authoritative view data. All mutations use the phone's command path.
const Mint := Color("a0ecd6")
const Warm := Color("ffe0a2")
const Red := Color("ff9e9e")
const Text := Color("d7e4ed")
const Portrait = preload("res://portrait.gd")
const SKILLS := {"craft":"Профессионализм", "speed":"Скорость", "quality":"Качество", "social":"Общительность", "reliability":"Ответственность", "learning":"Обучаемость"}
const PERIODS := [1, 7, 30, 365]

var phone
var tab := 0
var period := 1
var history_page := 0
var dialog := false
var shown_signature: Array = []
var sync_seconds := 0.0

func view() -> Dictionary:
	return phone.game.latest.get("company_0463", {})

func open(p, reset := true):
	phone = p
	if reset:
		tab = 0
		history_page = 0
	show()

func show():
	dialog = false
	phone.screen("Бизнес")
	var data := view()
	shown_signature = view_signature(data)
	var company: Dictionary = data.get("company", {})
	var col: VBoxContainer = phone.mail_scroll()
	if phone.social_result != "":
		label(card(col), str(phone.social_result), 14, Mint)
		phone.social_result = ""
	if data.is_empty():
		label(col, "Данные предприятия ещё не получены.", 15, Warm)
		button(col, "Обновить", show)
		return
	if tab == 5:
		phone.back_to(phone.hub.bind(7))
		label(col, "Работа у игроков", 18, Mint)
		if data.get("offers", []).is_empty() and data.get("vacancies", []).is_empty() and data.get("employment", []).is_empty():
			label(card(col), "Вакансий и предложений пока нет.")
		employee_updates(col, data)
		button(col, "Открыть приложение «Бизнес»", select.bind(0))
		return
	if company.is_empty():
		market(col, data.get("market", {}))
		employee_updates(col, data)
		return
	var day := int(phone.game.latest.get("minutes", 480)) / 1440
	match tab:
		0: overview(col, data, company, day)
		1: finances(col, company, day)
		2: staff(col, data, company)
		3: inventory(col, company)
		4: manage(col, company, data)
	navigation(phone.body)

func view_signature(data: Dictionary) -> Array:
	var c: Dictionary = data.get("company", {})
	var m: Dictionary = data.get("market", {})
	var contract: Dictionary = c.get("staffing", {}).get("contract", {})
	var offers: Array = data.get("offers", [])
	var vacancies: Array = data.get("vacancies", [])
	return [data.is_empty(), data.get("status", ""), c.get("serial", -1), c.get("units", -1),
		contract.get("id", -1), contract.get("tasks", -1), m.get("revision", -1),
		offers.size(), offers.front().get("id", -1) if not offers.is_empty() else -1, vacancies.size(),
		data.get("employment", []).size()]

func sync(dt: float):
	# Keep reading on slower snapshots, never rebuild graphs, dialogs or inputs per frame.
	if dialog or phone.page != "Бизнес" or phone.social_seq >= 0: return
	sync_seconds += dt
	if sync_seconds < 0.75: return
	sync_seconds = 0.0
	if tab in [0, 5] and shown_signature != view_signature(view()): show()

func navigation(parent):
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation", 4)
	parent.add_child(nav)
	var first := HBoxContainer.new()
	var second := HBoxContainer.new()
	nav.add_child(first)
	nav.add_child(second)
	var labels := ["Обзор", "Финансы", "Персонал", "Запасы", "Управление"]
	for i in labels.size():
		button(first if i < 3 else second, labels[i], select.bind(i), i == tab)

func select(i: int):
	tab = i
	show()

func card(parent) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1d3741")
	style.border_color = Color("31515d")
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)
	return col

func label(parent, title: String, size := 14, color := Text) -> Label:
	var out := Label.new()
	out.text = title
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", color)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(out)
	return out

func button(parent, title: String, action: Callable, focus := false) -> Button:
	var out: Button = phone.key(parent, title, action, "136557" if focus else "244553")
	out.add_theme_font_size_override("font_size", 13)
	out.custom_minimum_size = Vector2(44, 43)
	out.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return out

func cafe_icon(parent):
	var v := Control.new()
	v.custom_minimum_size = Vector2(0, 55)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	v.draw.connect(func():
		var center := Vector2(v.size.x / 2, 27)
		v.draw_circle(center, 24, Color("2d5556"), true, -1, true)
		v.draw_arc(center + Vector2(8, -1), 6, -PI / 2, PI / 2, 12, Warm, 2, true)
		v.draw_style_box(cup_style(), Rect2(center + Vector2(-10, -8), Vector2(21, 16)))
		v.draw_line(center + Vector2(-13, 12), center + Vector2(15, 12), Mint, 2, true)
		v.draw_arc(center + Vector2(-2, -14), 4, -0.8, 2.4, 10, Warm, 1.2, true))

func cup_style() -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = Mint
	skin.set_corner_radius_all(5)
	return skin

func market(col, offer: Dictionary):
	var intro := card(col)
	label(intro, "У вас пока нет бизнеса", 18, Mint)
	label(intro, "Откройте кофейную точку и управляйте её счётом, запасами и сотрудниками.", 13)
	var biz := card(col)
	label(biz, "Кофейная точка «Липа»", 18, Mint)
	label(biz, "Центральная, 5 • Кофейня", 13)
	var revision := int(offer.get("revision", 0))
	var buy := int(offer.get("buy_price", 0))
	var rent := int(offer.get("rent_price", 0))
	var b := button(biz, "Купить бизнес · %d ₽" % buy if buy > 0 else "Купить бизнес", confirm.bind("Покупка предприятия", "Стоимость по предложению: %d ₽. Подтвердить покупку кофейной точки?" % buy, "buy:%d" % revision), true)
	var r := button(biz, "Арендовать бизнес · %d ₽" % rent if rent > 0 else "Арендовать бизнес", confirm.bind("Аренда предприятия", "К оплате по предложению: %d ₽ за 7 игровых дней. После окончания аренды продажи остановятся." % rent, "rent:%d" % revision))
	b.disabled = not offer.get("buy", false)
	r.disabled = not offer.get("rent", false)
	cafe_icon(biz)
	label(biz, "18 м² • 1 рабочее место бариста", 13)
	label(biz, str(offer.get("status", "")), 13, Warm)
	if not offer.get("premises", false):
		label(biz, "Нужно помещение. Предложение включает право работы в помещении, если оно ещё не оформлено.", 12)
	else:
		label(biz, "Право пользования помещением уже оформлено.", 12)
	label(biz, "Необходимы 500 ₽ на первую партию. Доход зависит от спроса и расходов.", 12)
	button(biz, "Открыть недвижимость", phone.business_property)

func overview(col, data: Dictionary, company: Dictionary, day: int):
	var hero := card(col)
	cafe_icon(hero)
	label(hero, "Кофейная точка «Липа»", 20, Mint)
	label(hero, "Центральная, 5 • %s" % tenure_label(str(company.get("tenure", ""))))
	label(hero, str(data.get("status", "")), 14, Warm)
	label(hero, "%d ₽" % int(company.get("balance", 0)), 29, Mint)
	label(hero, "Расчётный счёт предприятия", 13)
	var today := totals(company, day, 1)
	label(hero, "Сегодня: выручка %d ₽" % today.revenue)
	label(hero, "Чистая прибыль %s" % delta(today.profit), 15, result_color(today.profit))
	var contract: Dictionary = company.get("staffing", {}).get("contract", {})
	label(hero, "Сотрудники: %d / 1 • Запасы: %d партий" % [0 if contract.is_empty() else 1, int(company.get("units", 0))])
	for item in company.get("notifications", []).slice(0, 4):
		var note := str(item.get("label", item.get("text", ""))) if item is Dictionary else str(item)
		if not note.is_empty(): label(col, note, 13, Warm)
	employee_updates(col, data)
	button(col, "Обновить данные", show)

func tenure_label(value: String) -> String:
	return {"owned":"Собственное предприятие", "rented":"Арендованное предприятие", "legacy":"Ранее оформленная лицензия"}.get(value, "Лицензия")

func result_color(amount: int) -> Color:
	return Red if amount < 0 else Mint

func delta(amount: int) -> String:
	return "%+d ₽" % amount

static func sums(rows: Array, day: int, span: int) -> Dictionary:
	var out := {"revenue":0,"cogs":0,"wages":0,"rent":0,"taxes":0,"other":0,"buy":0,"sales_count":0,"profit":0,"expenses":0}
	for row in rows:
		if not row is Dictionary or int(row.get("day", -1)) < day - span + 1 or int(row.get("day", -1)) > day: continue
		var amount := int(row.get("amount", 0))
		match row.get("kind", ""):
			"sales", "sale":
				out.revenue += amount
				out.cogs += absi(int(row.get("cost", 0)))
				out.sales_count += 1
			"wage": out.wages -= amount
			"rent": out.rent -= amount
			"tax": out.taxes -= amount
			"license": out.other -= amount
			"supplies": out.buy -= amount
	out.expenses = out.cogs + out.wages + out.rent + out.taxes + out.other
	out.profit = out.revenue - out.expenses
	return out

static func totals(company: Dictionary, day: int, span: int) -> Dictionary:
	var ledger: Dictionary = company.get("periods", {})
	if ledger.is_empty(): return sums(company.get("history", []), day, span)
	var out := sums([], day, span)
	for key in ledger:
		var d := int(key)
		if d < day - span + 1 or d > day or not ledger[key] is Dictionary: continue
		var row: Dictionary = ledger[key]
		out.revenue += int(row.get("sales", 0))
		out.cogs += absi(int(row.get("cogs", 0)))
		out.wages += absi(int(row.get("wage", 0)))
		out.rent += absi(int(row.get("rent", 0)))
		out.taxes += absi(int(row.get("tax", 0)))
		out.other += absi(int(row.get("license", 0)))
		out.buy += absi(int(row.get("supplies", 0)))
		out.sales_count += int(row.get("sales_count", 0))
	out.expenses = out.cogs + out.wages + out.rent + out.taxes + out.other
	out.profit = out.revenue - out.expenses
	return out

func finances(col, company: Dictionary, day: int):
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	col.add_child(row)
	var names := ["День", "7 д.", "30 д.", "Год"]
	for i in PERIODS.size(): button(row, names[i], use_period.bind(PERIODS[i]), period == PERIODS[i])
	var stats := card(col)
	var report := totals(company, day, period)
	label(stats, "Оборот / выручка · %d ₽" % report.revenue, 17, Mint)
	label(stats, "Продажи: %d • Себестоимость: %d ₽" % [report.sales_count, report.cogs])
	label(stats, "Валовая прибыль: %s" % delta(report.revenue - report.cogs))
	label(stats, "Расходы: %d ₽ • Закупки: %d ₽" % [report.expenses, report.buy])
	label(stats, "Оплата труда %d ₽ • Аренда %d ₽" % [report.wages, report.rent])
	label(stats, "Налоги %d ₽ • Прочие %d ₽" % [report.taxes, report.other])
	label(stats, "Чистая прибыль: %s" % delta(report.profit), 16, result_color(report.profit))
	label(stats, "Рентабельность по выручке: %.1f%%" % (100.0 * report.profit / report.revenue) if report.revenue > 0 else "Рентабельность: нет продаж")
	label(stats, "Личные пополнения и выводы не входят в выручку и расходы.", 12)
	charts(col, company, day)
	var money := card(col)
	label(money, "Расчётный счёт • %d ₽" % int(company.get("balance", 0)), 17, Mint)
	button(money, "Пополнить счёт", money_picker.bind("fund", int(phone.game.me.get("cash", 0))), true)
	button(money, "Вывести средства", money_picker.bind("withdraw", maxi(0, int(company.get("available", company.get("balance", 0))))))
	var log := card(col)
	label(log, "История операций", 17, Mint)
	var history: Array = company.get("history", [])
	var max_page := maxi(0, (history.size() - 1) / 8)
	history_page = clampi(history_page, 0, max_page)
	for event in history.slice(history_page * 8, history_page * 8 + 8):
		if event is Dictionary:
			label(log, "День %d · %s · %s" % [int(event.get("day", 0)) + 1, str(event.get("label", "")), delta(int(event.get("amount", 0)))], 13)
	if history.is_empty(): label(log, "Операций ещё нет.")
	if history_page > 0:
		button(log, "Новые операции ↑", use_history.bind(history_page - 1))
	if history_page < max_page:
		button(log, "Ранние операции ↓", use_history.bind(history_page + 1))

func use_period(span: int):
	period = span
	show()

func use_history(index: int):
	history_page = index
	show()

func charts(col, company: Dictionary, day: int):
	var periods: Dictionary = company.get("periods", {})
	var graph := card(col)
	label(graph, "Динамика по игровому времени", 16, Mint)
	if periods.is_empty():
		label(graph, "Нет данных для графиков.")
		return
	var buckets := mini(period, 12)
	var points := []
	var counts := []
	var balance_points := PackedFloat32Array()
	var start := day - period + 1
	var latest_balance := 0
	var has_balance := false
	for key in periods:
		if int(key) < start and periods[key] is Dictionary and periods[key].has("balance"):
			if not has_balance or int(key) > latest_balance:
				latest_balance = int(key)
				has_balance = true
	var balance := float(periods.get(str(latest_balance), {}).get("balance", 0)) if has_balance else NAN
	for i in buckets:
		var from := start + period * i / buckets
		var until := start + period * (i + 1) / buckets
		var sample := totals(company, until - 1, until - from)
		points.append(Vector4(sample.revenue, sample.expenses, sample.wages, sample.taxes))
		counts.append(Vector2(sample.sales_count, sample.profit))
		for d in range(from, until):
			if periods.has(str(d)) and periods[str(d)].has("balance"): balance = float(periods[str(d)].balance)
		balance_points.append(balance)
	graph_bars(graph, "Выручка / расходы / зарплата / налоги", points, [Mint, Warm, Color("9eb7ff"), Red])
	var sales_bars := []
	for point in counts: sales_bars.append(Vector4(point.x, 0, 0, 0))
	graph_bars(graph, "Продажи · число партий", sales_bars, [Mint])
	var profit_bars := []
	for point in counts: profit_bars.append(Vector4(point.y, 0, 0, 0))
	graph_bars(graph, "Прибыль / убыток, ₽", profit_bars, [Mint])
	label(graph, "Остаток счёта, ₽", 12)
	var plot := make_plot(graph, 54)
	plot.draw.connect(func():
		var peak := 1.0
		for v in balance_points:
			if is_finite(v): peak = maxf(peak, v)
		var line := PackedVector2Array()
		for i in balance_points.size():
			if is_finite(balance_points[i]):
				line.append(Vector2((plot.size.x - 10) * i / max(1, balance_points.size() - 1) + 5, 47 - 40 * balance_points[i] / peak))
		if line.size() >= 2: plot.draw_polyline(line, Mint, 2, true)
		elif line.size() == 1: plot.draw_circle(line[0], 3, Mint, true, -1, true))
	var all_stats := totals(company, day, period)
	var structure := [Vector4(all_stats.cogs, all_stats.wages, all_stats.rent, all_stats.taxes)]
	graph_bars(graph, "Себестоимость / зарплата / аренда / налоги", structure, [Mint, Warm, Color("9eb7ff"), Red])

func make_plot(parent, height: int) -> Control:
	var plot := Control.new()
	plot.custom_minimum_size = Vector2(0, height)
	plot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(plot)
	return plot

func graph_bars(parent, title: String, points: Array, colors: Array):
	label(parent, title, 12)
	var plot := make_plot(parent, 54)
	plot.draw.connect(func():
		var peak := 1.0
		var has_negative := false
		for point in points:
			for j in colors.size():
				peak = maxf(peak, absf(point[j]))
				if point[j] < 0: has_negative = true
		var dx := plot.size.x / maxi(1, points.size())
		var base := 27.0 if has_negative else 49.0
		var height := 22.0 if has_negative else 44.0
		plot.draw_line(Vector2(0, base), Vector2(plot.size.x, base), Color("52707e"))
		for i in points.size():
			var width := minf(20.0, dx * 0.8 / colors.size())
			for j in colors.size():
				var value := float(points[i][j])
				var h := height * absf(value) / peak
				if h > 0:
					plot.draw_rect(Rect2(i * dx + 2.0 + j * width, base - h if value > 0 else base, width - 0.5, h), colors[j] if value > 0 else Red))

func inventory(col, company: Dictionary):
	var box := card(col)
	label(box, "Запасы кофейной точки", 18, Mint)
	label(box, "Ингредиенты для кофе • %d партий" % int(company.get("units", 0)))
	label(box, "Единица: партия ингредиентов • Закупка: 500 ₽")
	var spent := totals(company, int(phone.game.latest.get("minutes", 480)) / 1440, 7)
	label(box, "За 7 дней использовано: %d партий" % spent.sales_count)
	if int(company.get("units", 0)) <= 1: label(box, "Пора пополнить запас.", 13, Warm)
	if phone.game.me.get("place", "") == "cafe":
		button(box, "Закупить партию • 500 ₽", confirm.bind("Закупка", "Списать 500 ₽ со счёта бизнеса за партию ингредиентов?", "stock"), true)
		button(box, "Обслужить партию", confirm.bind("Продажа партии", "Обслужить посетителей и списать одну партию ингредиентов?", "run"))
	else:
		label(box, "Закупку и ручную продажу можно сделать только в кафе «Липа».")
		button(box, "Отправиться в кафе", phone.send.bind("cafe"), true)

func manage(col, company: Dictionary, data: Dictionary):
	var box := card(col)
	label(box, "График предприятия", 17, Mint)
	label(box, "%s — %s • %s" % [clock(int(company.get("opening", 480))), clock(int(company.get("closing", 1080))), days_string(int(company.get("days", 31)))])
	button(box, "Изменить расписание", schedule.bind(company), true)
	label(box, str(data.get("status", "")), 14, Warm)
	if company.get("closed", false):
		button(box, "Возобновить работу", confirm.bind("Открытие стойки", "Возобновить работу с действующей лицензией?", "resume"), true)
	else:
		button(box, "Приостановить работу", confirm.bind("Приостановка", "Закрыть стойку? Лицензия и запасы сохранятся.", "close"))
	var offer: Dictionary = data.get("market", {})
	if not offer.get("premises", false) and offer.get("rent", false) and company.get("tenure") in ["owned", "rented"]:
		var price := int(offer.get("rent_price", 0))
		button(box, "Продлить аренду · %d ₽" % price, confirm.bind("Продление аренды", "Оплатить 7 игровых дней со счёта бизнеса за %d ₽?" % price, "renew:%d" % int(offer.get("revision", 0))), true)
	if (not offer.get("premises",false) or not offer.get("bound",false)) and offer.get("buy", false):
		var price := int(offer.get("buy_price", 0))
		button(box, "Купить предприятие · %d ₽" % price, confirm.bind("Покупка предприятия", "Стоимость по предложению: %d ₽. Оплатить из личных денег?" % price, "buy:%d" % int(offer.get("revision", 0))))
	if not offer.get("bound",false) and offer.get("rent",false):
		var price := int(offer.get("rent_price",0))
		button(box,"Привязать аренду «Липы» · %d ₽" % price,confirm.bind("Аренда помещения","Оплатить из личных средств: %d ₽. Лицензия и запасы сохранятся." % price,"rent:%d" % int(offer.revision)))
	button(box, "Права на помещение", phone.business_property)
	var tax_box := card(col)
	label(tax_box, "Налоги", 16, Mint)
	label(tax_box, "Не активированы. Начислений и автоматических списаний нет.")

func time_picker(parent, caption: String, value: int, maximum: int) -> SpinBox:
	label(parent, caption)
	var input := SpinBox.new()
	input.min_value = 0
	input.max_value = maximum
	input.value = value
	parent.add_child(input)
	return input

func schedule(company: Dictionary, individual := false):
	var col := dialog_column("График сотрудника" if individual else "График предприятия")
	label(col, "Время задаётся в минутах от полуночи: 08:00 = 480, 18:00 = 1080.", 13)
	var opening := time_picker(col, "Начало", int(company.get("start" if individual else "opening", 480)), 1410 if individual else 1439)
	var closing := time_picker(col, "Конец", int(company.get("end" if individual else "closing", 1080)), 1440)
	var switches: Array[CheckButton] = []
	var labels := ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
	for i in labels.size():
		var item := CheckButton.new()
		item.text = labels[i]
		item.button_pressed = (int(company.get("days", 31)) & (1 << i)) != 0
		col.add_child(item)
		switches.append(item)
	var warning := label(col, "", 14, Warm)
	button(col, "Сохранить график", func():
		var mask := 0
		for i in switches.size():
			if switches[i].button_pressed: mask |= 1 << i
		if mask == 0 or closing.value - opening.value < (30 if individual else 1):
			warning.text = "Выберите рабочие дни и укажите закрытие позже открытия."
			return
		phone.company_send("%s:%d:%d:%d" % ["staff_schedule" if individual else "schedule", int(opening.value), int(closing.value), mask]), true)

func clock(minute: int) -> String:
	if minute == 1440: return "24:00"
	return "%02d:%02d" % [minute / 60, minute % 60]

func days_string(mask: int) -> String:
	var names := PackedStringArray()
	var all := ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
	for i in all.size():
		if mask & (1 << i): names.append(all[i])
	return " ".join(names)

func dialog_column(title: String) -> VBoxContainer:
	dialog = true
	phone.screen(title)
	phone.back_to(show)
	return phone.mail_scroll()

func money_picker(op: String, bound: int):
	var col := dialog_column("Пополнение" if op == "fund" else "Вывод средств")
	var limit := mini(1000000, bound)
	label(col, "Можно перевести до %d ₽. Это операция между вашим кошельком и предприятием." % limit)
	if limit <= 0: return
	var amount := SpinBox.new()
	amount.min_value = 1
	amount.max_value = limit
	amount.value = mini(500, limit)
	col.add_child(amount)
	button(col, "Проверить перевод", func(): confirm("Подтверждение перевода", "Перевести %d ₽?" % int(amount.value), "%s:%d" % [op, int(amount.value)]), true)

func confirm(title: String, copy: String, action: String):
	var col := dialog_column(title)
	label(card(col), copy, 16)
	button(col, "Подтвердить", phone.company_send.bind(action), true)
	button(col, "Отмена", show)

func staff(col, data: Dictionary, company: Dictionary):
	var s: Dictionary = company.get("staffing", {})
	var employee: Dictionary = s.get("contract", {})
	var box := card(col)
	label(box, "Сотрудник", 17, Mint)
	if employee.is_empty():
		label(box, "Рабочее место свободно.")
	else:
		label(box, "%s • Бариста · %d ₽ за смену" % [str(employee.get("name", "")), int(employee.get("wage", 0))], 16)
		label(box, "%s – %s • %s" % [clock(int(employee.get("start", 480))), clock(int(employee.get("end", 1080))), days_string(int(employee.get("days", 31)))])
		label(box, "%s • Задач %d • Рабочих минут %d • Опыт %d" % [staff_status(employee), int(employee.get("tasks", 0)), int(employee.get("minutes", 0)), int(employee.get("xp", 0))])
		label(box, "Всего начислено %d ₽" % int(employee.get("paid", 0)))
		for payment in employee.get("payment_history", []).slice(0, 4):
			if payment is Dictionary:
				label(box, "День %d · %d ₽" % [int(payment.get("day", 0)) + 1, int(payment.get("amount", payment.get("wage", 0)))], 12)
		if employee.get("kind") == "npc": button(box, "Изменить смену сотрудника", schedule.bind(employee, true), true)
		button(box, "Завершить договор", confirm.bind("Увольнение", "Завершить трудовой договор с сотрудником?", "fire"))
	for former in s.get("former", []).slice(0, 3):
		if not former is Dictionary: continue
		var archived := card(col)
		label(archived, "Завершённый договор • %s" % str(former.get("name", "")), 14, Mint)
		label(archived, "Задач %d • выплачено %d ₽" % [int(former.get("tasks", 0)), int(former.get("paid", 0))], 13)
	var recruit := card(col)
	label(recruit, "Найм: кандидаты на должность бариста", 17, Mint)
	label(recruit, "Сравните стоимость смены, опыт и навыки. Сотрудник может быть занят другим предприятием.", 13)
	button(recruit, "Сравнить кандидатов", compare_candidates.bind(data.get("candidates", [])), true)
	for candidate in data.get("candidates", []):
		if candidate is Dictionary: candidate_card(col, candidate, not employee.is_empty(), int(candidate.get("id", 0)) not in data.get("busy_npcs", []))
	var jobs := card(col)
	label(jobs, "Вакансия для игрока", 17, Mint)
	var listed := bool(s.get("vacancy", false))
	button(jobs, "Снять вакансию" if listed else "Опубликовать вакансию", phone.company_send.bind("vacancy:0" if listed else "vacancy:1"), not listed)
	for player in data.get("players", []):
		if player is Dictionary and int(player.get("id", 0)) != int(phone.game.me.id):
			button(jobs, "Предложить: %s" % str(player.get("name", "")), offer_player.bind(player))
	var applicants = s.get("applicants", {})
	for key in applicants:
		var person = applicants[key] if applicants is Dictionary else key
		if person is Dictionary: applicant(jobs, int(person.get("id", int(key) if applicants is Dictionary else 0)), str(person.get("name", "Игрок")))
		elif applicants is Dictionary: applicant(jobs, int(key), "Игрок №%s" % str(key))
	employee_updates(col, data)

func applicant(parent, player_id: int, who: String):
	if player_id <= 0: return
	label(parent, "Отклик: %s" % who)
	button(parent, "Принять отклик", confirm.bind("Нанять сотрудника", "Подтвердить договор с игроком %s?" % who, "accept_applicant:%d" % player_id), true)
	button(parent, "Отклонить отклик", phone.company_send.bind("reject_applicant:%d" % player_id))

func staff_status(employee: Dictionary) -> String:
	var now := int(phone.game.latest.get("minutes", 480))
	var tod := now % 1440
	if (int(employee.get("days", 0)) & (1 << ((now / 1440) % 7))) == 0: return "Выходной"
	if tod < int(employee.get("start", 480)): return "Ожидает смену"
	if tod >= int(employee.get("end", 1080)): return "Отдыхает"
	return "По графику на смене"

func candidate_card(col, candidate: Dictionary, filled: bool, free: bool):
	var box := card(col)
	var headline := HBoxContainer.new()
	box.add_child(headline)
	var id := int(candidate.get("id", 0))
	if id > 0:
		var face := Portrait.new()
		face.custom_minimum_size = Vector2(58, 57)
		headline.add_child(face)
		face.configure(candidate, phone.game.palette, int(phone.game.latest.get("minutes", 0)))
	label(headline, "%s\nБариста • %s лет" % [str(candidate.get("name", "")), str(candidate.get("age", "—"))], 16, Mint)
	label(box, "%s • Опыт %s • %d ₽ за смену" % [str(candidate.get("qualification", "")), str(candidate.get("experience", 0)), int(candidate.get("wage", 0))])
	label(box, "%s – %s • %s" % [clock(int(candidate.get("start", 480))), clock(int(candidate.get("end", 1080))), days_string(int(candidate.get("days", 31)))], 13)
	var skills: Dictionary = candidate.get("skills", {})
	for k in SKILLS:
		if not skills.has(k): continue
		var line_box := HBoxContainer.new()
		box.add_child(line_box)
		label(line_box, "%s %d" % [SKILLS[k], int(skills[k])], 12)
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.value = int(skills[k])
		meter.custom_minimum_size = Vector2(60, 9)
		meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line_box.add_child(meter)
	var available := free and bool(candidate.get("available", true))
	var hire := button(box, "Нанять • %d ₽ за смену" % int(candidate.get("wage", 0)) if available else "Кандидат сейчас занят", confirm.bind("Нанять бариста", "%s • %d ₽ за смену. Зарплата оплачивается со счёта предприятия." % [str(candidate.get("name", "")), int(candidate.get("wage", 0))], "hire_npc:%d" % id), true)
	hire.disabled = filled or not available

func compare_candidates(candidates: Array):
	var col := dialog_column("Сравнение кандидатов")
	if candidates.is_empty(): label(col, "Нет доступных кандидатов.")
	for c in candidates:
		if not c is Dictionary: continue
		var box := card(col)
		var top := PackedStringArray()
		var low := PackedStringArray()
		var skills: Dictionary = c.get("skills", {})
		for skill in SKILLS:
			if int(skills.get(skill, -1)) >= 70: top.append(SKILLS[skill])
			elif skill in skills and int(skills[skill]) <= 44: low.append(SKILLS[skill])
		label(box, "%s · %d ₽" % [str(c.get("name", "")), int(c.get("wage", 0))], 16, Mint)
		label(box, "Опыт: %s • %s" % [str(c.get("experience", 0)), str(c.get("qualification", ""))])
		if not top.is_empty(): label(box, "Сильные: " + ", ".join(top), 13)
		if not low.is_empty(): label(box, "Слабые: " + ", ".join(low), 13, Warm)

func offer_player(player: Dictionary):
	var col := dialog_column("Предложение работы")
	label(col, "Кофейная точка «Липа» • Бариста")
	label(col, "Кандидат: %s" % str(player.get("name", "")))
	var company: Dictionary = view().get("company", {})
	label(col, "Укажите оплату и время рабочего дня. Игрок сможет изучить и принять договор.")
	var wage := SpinBox.new()
	wage.min_value = 180
	wage.max_value = 340
	wage.value = 250
	label(col, "Оплата за смену, ₽")
	col.add_child(wage)
	label(col, "08:00 = 480 минут, 18:00 = 1080 минут.", 13)
	var start := time_picker(col, "Начало смены", mini(1410, int(company.get("opening", 480))), 1410)
	var finish := time_picker(col, "Конец смены", maxi(int(start.value) + 30, int(company.get("closing", 1080))), 1440)
	var days := int(company.get("days", 31))
	label(col, "Рабочие дни по графику предприятия: " + days_string(days), 13)
	var warning := label(col, "", 14, Warm)
	button(col, "Отправить предложение", func():
		if finish.value - start.value < 30:
			warning.text = "Смена должна длиться не менее 30 игровых минут."
			return
		phone.company_send("offer:%d:%d:%d:%d:%d" % [int(player.get("id", 0)), int(wage.value), int(start.value), int(finish.value), days]), true)

func employee_updates(col, data: Dictionary):
	for job in data.get("employment", []):
		if not job is Dictionary: continue
		var employer := int(job.get("employer", 0))
		var contract: Dictionary = job.get("contract", {})
		var box := card(col)
		label(box, "Моя работа • Бариста", 16, Mint)
		label(box, "%s • %d ₽ за смену" % [str(job.get("name", "Кофейная точка «Липа»")), int(contract.get("wage", 0))])
		label(box, "%s – %s • %s" % [clock(int(contract.get("start", 480))), clock(int(contract.get("end", 1080))), days_string(int(contract.get("days", 31)))], 13)
		label(box, "%s · выплачено %d ₽" % [staff_status(contract), int(contract.get("paid", 0))], 13)
		button(box,"Расторгнуть договор",confirm.bind("Завершение работы","Договор и право на новые смены у этого работодателя будут прекращены.","resign:%d" % employer))
		if phone.game.me.get("place", "") == "cafe":
			var run_btn := button(box, "Обслужить партию по договору", phone.company_shift.bind(employer), true)
			run_btn.disabled = not job.get("available", false)
		else: button(box, "Отправиться в кафе", phone.send.bind("cafe"))
	for offer in data.get("offers", []):
		if not offer is Dictionary: continue
		var box := card(col)
		var employer := int(offer.get("employer", offer.get("owner", 0)))
		var token := int(offer.get("id", offer.get("offer_id", 0)))
		label(box, "Предложение работы • Бариста", 16, Mint)
		label(box, "%s · %d ₽ за смену" % [str(offer.get("name", offer.get("employer_name", "Кофейная точка «Липа»"))), int(offer.get("wage", 0))])
		label(box, "%s — %s • %s" % [clock(int(offer.get("start", 480))), clock(int(offer.get("end", 1080))), days_string(int(offer.get("days", 31)))], 13)
		button(box, "Принять предложение", phone.company_send.bind("accept:%d:%d" % [employer, token]), true)
		button(box, "Отклонить", phone.company_send.bind("reject:%d:%d" % [employer, token]))
	for job in data.get("vacancies", []):
		if not job is Dictionary: continue
		var employer := int(job.get("employer", job.get("owner", 0)))
		if employer == int(phone.game.me.id): continue
		var box := card(col)
		label(box, "Вакансия • Бариста · Липа", 16, Mint)
		label(box, "%s • %d ₽ за смену • %s – %s" % [str(job.get("name", job.get("employer_name", ""))), int(job.get("wage", 0)), clock(int(job.get("start", 480))), clock(int(job.get("end", 1080)))])
		var applied := bool(job.get("applied", false))
		var apply_btn := button(box, "Отклик отправлен" if applied else "Откликнуться", phone.company_send.bind("apply:%d" % employer), true)
		apply_btn.disabled = applied
