extends Window
const Telemetry = preload("res://perf/performance_monitor.gd")
const Fashion = preload("res://fashion.gd")
var shell = preload("res://phone_shell.gd").new()
const City = preload("res://city.gd")
const DIRECTORY = {"700": "Банк", "555": "Кафе «Липа»", "777": "Такси"}
var game
var body = VBoxContainer.new()
var digits = ""
var display
var page = ""
var screen_revision := 0
const PHONE_SIZE := Vector2i(304, 602)
const UI_INK := Color("101d26")
const UI_PANEL := Color("192c38")
const UI_MINT := Color("8fe0ca")
var back_action: Callable
var back_button: Button
var close_phone_button: Button

func fit_phone(available: Vector2i):
	var room := Vector2i(maxi(1, available.x - 16), maxi(1, available.y - 16))
	var factor := minf(1.0, minf(float(room.x) / PHONE_SIZE.x, float(room.y) / PHONE_SIZE.y))
	size = Vector2i(Vector2(PHONE_SIZE) * factor)
	if visible and get_parent() and get_parent().get_viewport().gui_embed_subwindows:
		position = (available - size) / 2

func fit_to_host():
	fit_phone(Vector2i(game.get_viewport().get_visible_rect().size))


func launch(g):
	game = g
	g.ui.add_child(self)
	borderless = true
	content_scale_size = PHONE_SIZE
	content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	transparent = true
	transparent_bg = true
	exclusive = true
	close_requested.connect(hide)
	add_child(shell)
	shell.size = Vector2(304, 602)
	body.position = Vector2(16, 39)
	body.size = Vector2(272, 506)
	shell.add_child(body)
	shell.setup(self)
	body.theme = g.menu.theme
	body.add_theme_constant_override("separation", 8)
	visibility_changed.connect( func():
		if not visible: queue_free())
	home()
	fit_to_host()
	popup_centered(size)
	game.get_viewport().size_changed.connect(fit_to_host)

func key(parent, txt, fn, tint = "244553"):
	var b = game.button(parent, txt, fn)
	b.custom_minimum_size = Vector2(48, 46)
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skin = StyleBoxFlat.new()
	skin.bg_color = Color(tint)
	skin.set_corner_radius_all(15)
	skin.content_margin_left = 2
	skin.content_margin_right = 2
	b.add_theme_stylebox_override("normal", skin)
	var hover := skin.duplicate() as StyleBoxFlat
	hover.bg_color = skin.bg_color.lightened(0.14)
	b.add_theme_stylebox_override("hover", hover)
	var pressed := skin.duplicate() as StyleBoxFlat
	pressed.bg_color = skin.bg_color.darkened(0.18)
	b.add_theme_stylebox_override("pressed", pressed)
	b.tooltip_text = txt
	b.add_theme_font_size_override("font_size", 16)
	return b

func line(txt, font_size = 17, parent: Control = body):
	var label = Label.new()
	label.text = txt
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func screen(title_text):
	Telemetry.marker(&"app_screen")
	var perf_started := Telemetry.span_start()
	_screen_profiled(title_text)
	Telemetry.span_end(&"ui", perf_started)

func _screen_profiled(title_text):
	screen_revision += 1
	chat_id = ""
	if mic and title_text != "Запись…": stop_voice()
	page = title_text
	back_action = home
	back_button = null
	shell.reset_view()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var m = int(game.latest.minutes)
	shell.clock = "%02d:%02d" % [m / 60 % 24, m % 60]
	shell.queue_redraw()
	var top = HBoxContainer.new()
	body.add_child(top)
	if page != "Телефон":
		back_button = key(top, "‹", back_in_app, "263e49")
		back_button.tooltip_text = "Назад"
		back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var title_label = Label.new()
		title_label.text = page
		title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title_label.tooltip_text = page
		title_label.add_theme_color_override("font_color", UI_MINT)
		title_label.add_theme_font_size_override("font_size", 16)
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(title_label)
	else: top.add_spacer(true)
	close_phone_button = key(top, "×", hide, "263e49")
	close_phone_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_phone_button.tooltip_text = "Закрыть телефон"
	if page in ["Бизнес", "Счета бизнеса", "Перевод бизнеса", "Подтверждение перевода бизнеса"] and not game.company_transfer_notice.is_empty():
		line(game.company_transfer_notice,13)
		game.company_transfer_notice = ""
	if page != "Телефон": shell.animate_content(body)

func back_in_app():
	if not company_transfer_action.is_empty(): return
	if back_action.is_valid(): back_action.call()

func home():
	company_app.dialog = false
	screen("Телефон")
	shell.desktop()

func scroll_content():
	var content: Array[Node] = body.get_children().slice(1)
	var column = mail_scroll()
	for node in content:
		node.reparent(column, false)

func bank():
	screen("Банк")
	# Parenting directly to the final container avoids a second theme
	# propagation and minimum-size calculation when opening the page.
	var column: VBoxContainer = mail_scroll()
	if social_result:
		line(social_result, 14, column)
		social_result = ""
	line("Личный счёт  •  № %06d" % int(game.me.id), 17, column)
	line("%d ₽" % game.me.get("savings", 0), 38, column)
	line("Наличные   %d ₽" % game.me.cash, 17, column)
	for a in ["deposit", "withdraw"]:
		var amount = game.latest.prices[a]
		var title_text = "Внести" if a == "deposit" else "Снять"
		var b = key(column, "%s %d ₽" % [title_text, amount], send.bind("mobile:" + a), "137263")
		b.disabled = (game.me.cash if a == "deposit" else game.me.get("savings", 0)) < amount
	key(column, "Счета бизнеса", bank_business_accounts, "116c63")
	key(column, "Вклад и заём", bank_products, "116c63")
	key(column, "Операции и статистика", bank_history)
	key(column, "Перевести игроку", transfer_picker)
	key(column, "Жильё • выбрать дом", housing, "315e97")
	if game.host_server and not game.me.get("test_cash_30", false):
		key(column, "Тест квартиры\n+1 000 000 ₽ наличными", send.bind("test_cash_30"), "974928")
		line("Один раз в этом мире", 14, column)

var business_bank_signature: Array = []
var business_bank_snapshot_revision: int = -1

func wants_company_snapshot() -> bool:
	return page in ["Бизнес", "Счета бизнеса", "Перевод бизнеса", "Подтверждение перевода бизнеса"] or (social_seq >= 0 and social_target == -11)

func bank_business_accounts():
	company_app.phone = self
	company_app.dialog = false
	screen("Счета бизнеса")
	back_to(bank)
	var column: VBoxContainer = mail_scroll()
	if social_result != "":
		company_app.label(company_app.card(column), social_result, 14, UI_MINT)
		social_result = ""
	var data: Dictionary = company_app.view()
	business_bank_signature = company_app.view_signature(data)
	business_bank_snapshot_revision = int(game.get("world_snapshot_revision")) if "world_snapshot_revision" in game else -1
	company_app.money_view.render(column, company_app, data, true, bank_business_accounts)

func bank_products():
	screen("Вклад и заём")
	back_to(bank)
	if social_result:
		line(social_result, 14)
		social_result = ""
	var finance = game.me.get("finance_045", {})
	if not Bank.usable(finance):
		line("Банковские данные недоступны")
		return
	var day := int(game.latest.minutes / 1440)
	var deposit: Dictionary = finance.get("deposit", {})
	var loan: Dictionary = finance.get("loan", {})
	line("Срочный вклад", 20)
	line("2% за 7 игровых дней. При досрочном закрытии возвращается внесённая сумма; пополнение заново запускает срок.", 14)
	if deposit.is_empty():
		key(body, "Открыть вклад", bank_amount.bind("deposit_open", "Открыть вклад", 100, 5000), "116c63")
	else:
		line("%d ₽ • до дня %d" % [deposit.principal, int(deposit.due) + 1])
		key(body, "Пополнить", bank_amount.bind("deposit_add", "Пополнить вклад", 100, 5000 - int(deposit.principal)))
		key(body, "Закрыть вклад", bank_amount.bind("deposit_close", "Закрыть вклад", 0, 0))
	line("Заём", 20)
	line("Разовая комиссия 5%. Срок • 7 игровых дней. Без автосписаний и пени.", 14)
	if loan.is_empty():
		key(body, "Оформить заём", bank_amount.bind("loan_open", "Оформить заём", 1000, 3000))
	else:
		line("Остаток • %d ₽ · %s" % [loan.balance, "срок истёк" if day > int(loan.due) else "до дня %d" % (int(loan.due) + 1)])
		key(body, "Погасить", bank_amount.bind("loan_pay", "Погасить заём", 1, int(loan.balance)))
	scroll_content()

func bank_amount(op: String, heading: String, minimum: int, maximum: int):
	screen(heading)
	back_to(bank_products)
	if op == "deposit_close":
		line("Подтвердите возврат денег со вклада.")
		key(body, "Подтвердить", bank_send.bind(op, ""), "116c63")
		return
	if maximum < minimum:
		line("Лимит достигнут")
		return
	line("Сумма от %d до %d ₽" % [minimum, maximum])
	var amount := SpinBox.new()
	amount.min_value = minimum
	amount.max_value = maximum
	amount.step = 1
	amount.value = minimum
	body.add_child(amount)
	var total = line("", 14)
	if op == "loan_open":
		var explain := func(value: float): total.text = "К возврату %d ₽" % (int(value) + ceili(value * 0.05))
		amount.value_changed.connect(explain)
		explain.call(amount.value)
	key(body, "Подтвердить", func(): bank_send(op, ":" + str(int(amount.value))), "116c63")

func bank_send(op: String, amount: String):
	if social_seq >= 0 or game.moving() or not game.queue.is_empty(): return
	social_target = -6
	social_seq = int(game.me.seq) + 1
	game.command("finance:" + op + amount)

func transfer_picker():
	screen("Перевод игроку")
	back_to(bank)
	line("Лимит • 3 000 ₽ за игровой день", 14)
	var others := 0
	for player in game.latest.get("players", []):
		if player.id == game.me.id: continue
		others += 1
		key(body, "%s · № %06d" % [player.name, player.id], transfer_amount.bind(int(player.id), str(player.name)))
	if others == 0: line("Сейчас в мире нет других игроков.")
	scroll_content()

func transfer_amount(id: int, name_text: String):
	screen("Сумма перевода")
	back_to(transfer_picker)
	line("Получатель: %s · № %06d" % [name_text, id])
	var picker := SpinBox.new()
	picker.min_value = 1
	picker.max_value = Bank.TRANSFER_DAILY
	picker.step = 1
	picker.value = 100
	body.add_child(picker)
	key(body, "Проверить перевод", func(): transfer_confirm(id, name_text, int(picker.value)), "116c63")

func transfer_confirm(id: int, name_text: String, rubles: int):
	screen("Подтверждение перевода")
	back_to(transfer_amount.bind(id, name_text))
	line("Перевести %d ₽ игроку %s · № %06d?" % [rubles, name_text, id])
	key(body, "Подтвердить", func():
		if social_seq >= 0 or game.moving() or not game.queue.is_empty(): return
		social_target = -8
		social_seq = int(game.me.seq) + 1
		game.command("finance:transfer:%d:%d" % [id, rubles]), "116c63")

const BANK_PAGE_SIZE := 10
func bank_history(offset: int = 0):
	screen("Операции")
	back_to(bank)
	var finance = game.me.get("finance_045", {})
	if not Bank.usable(finance):
		line("Банковские данные недоступны")
		return
	var history: Array = finance.get("history", [])
	var column: VBoxContainer = mail_scroll()
	line("Наличные %d ₽ · счёт %d ₽" % [game.me.cash, game.me.get("savings", 0)], 17, column)
	line("Вклад %d ₽ · долг %d ₽" % [finance.get("deposit", {}).get("principal", 0), finance.get("loan", {}).get("balance", 0)], 14, column)
	key(column, "Графики за 1, 7 и 30 дней", bank_graphs.bind(offset), "116c63")
	if history.is_empty():
		line("История начнётся с первой операции в этой версии", 14, column)
		return
	var page_start := clampi(offset, 0, history.size() - 1)
	var page_end := mini(page_start + BANK_PAGE_SIZE, history.size())
	line("Записи %d–%d из %d" % [page_start + 1, page_end, history.size()], 14, column)
	var cut := history.size() - page_end
	var recent: Array = history.slice(cut, history.size() - page_start)
	recent.reverse()
	for row in recent:
		if row is Dictionary:
			line("День %d • %s • %d ₽" % [int(row.get("date", 0)) + 1, row.get("memo", ""), row.get("amount", 0)], 14, column)
	if page_end < history.size(): key(column, "Предыдущие операции", bank_history.bind(page_end))
	if page_start > 0: key(column, "Более новые операции", bank_history.bind(maxi(0, page_start - BANK_PAGE_SIZE)))

func bank_graphs(offset: int = 0):
	screen("Финансовые графики")
	back_to(bank_history.bind(offset))
	var stats: VBoxContainer = mail_scroll()
	FinanceCharts.attach(stats, game.me, int(game.latest.minutes / 1440))

func housing():
	hide()
	game.listings()

func send(a):
	if not visible: return
	hide()
	game.command(a)

var npc_phone = preload("res://npc_phone_047.gd").new()

func contacts():
	npc_phone.phone = self
	if npc_phone.enabled():
		npc_phone.open_contacts()
	else: contact_dialer()

func contact_dialer():
	screen("Справочник" if npc_phone.phone and npc_phone.enabled() else "Контакты")
	if npc_phone.phone and npc_phone.enabled(): back_to(contacts)
	key(body, "Мои знакомства", neighbours)
	digits = ""
	display = line("Наберите номер", 23)
	var row = HBoxContainer.new()
	body.add_child(row)
	for number in DIRECTORY:
		key(row, ("Кафе" if number == "555" else DIRECTORY[number]) + "\n" + number, dial.bind(number), "315e97")
	var pad = GridContainer.new()
	pad.columns = 3
	body.add_child(pad)
	for symbol in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Стереть", "0", "←"]:
		key(pad, symbol, type_digit.bind(symbol))
	key(body, "Позвонить", call_number, "137263")

func type_digit(symbol):
	if symbol == "Стереть": digits = ""
	elif symbol == "←": digits = digits.left(maxi(0, digits.length() - 1))
	elif digits.length() < 6: digits += symbol
	display.text = digits if digits else "Наберите номер"

func call_number():
	dial(digits)

func dial(number):
	if number.is_valid_int() and int(number) in range(8101, 8101 + R.COUNT) and game.me.get("friends", {}).get(str(int(number) - 8101), {}).get("phone", false):
		social(int(number) - 8101, "call")
		return
	if not DIRECTORY.has(number):
		display.text = "Номер не найден"
		digits = ""
		return
	screen(DIRECTORY[number])
	line("Соединение  •  " + number)
	match number:
		"700":
			line("Баланс счёта   %d ₽" % game.me.get("savings", 0), 22)
			key(body, "Открыть банк", bank, "137263")
		"555":
			line("Анна  •  Кафе «Липа»" if game.latest.get("cafe_public_anna_0464", true) else "Кафе «Липа»")
			line("За смену платим %d ₽. Заходите!" % game.latest.prices.pay)
			key(body, "Проложить путь", send.bind("cafe"), "315e97")
		"777":
			line("Диспетчер  •  Куда поедем?")
			key(body, "Выбрать адрес", taxi, "965021")
	key(body, "Завершить звонок", contacts, "923f47")

func taxi():
	screen("Такси")
	line("Поездки по городу  •  бесплатно")
	if game.moving() or not game.queue.is_empty():
		line("Дождитесь завершения маршрута")
		return
	line("До машины и от неё — пешком")
	var grid = GridContainer.new()
	grid.columns = 2
	body.add_child(grid)
	for id in City.TAXI:
		var b = key(grid, City.PLACES[id][0], order.bind(id), "965021")
		b.disabled = game.me.place == id

func order(id):
	hide()
	game.order_taxi(id)

const Supply = preload("res://supplies.gd")
const Art = preload("res://material_art.gd")
var product_id = ""
var quantity = 1
var order_seq = -1
var stock_label
var total_label
var quantity_label
var order_button
var minus
var plus
var result_text = ""
var catalog_rows = {}

const Furn = preload("res://interior.gd")
const MORE = {"Гостиная": ["sofa", "low", "rug"], "Спальня": ["bed", "desk", "mat"], "Кухня": ["stove", "sink", "fridge", "table"], "Ванная": ["shower", "wc"]}
var furniture_sort = 0
const SORTS = ["Сортировка", "Название А–Я", "Цена ↑", "Цена ↓"]
var query = ""
var ceiling = 0
var family = 0
const FAMILIES = ["Все товары", "Техника", "Декор", "Мебель", "Сантехника"]
func category(k):
	if k in ["pc", "tv", "washer", "coffee", "stove", "fridge", "oven", "micro", "hood", "kettle", "vacuum", "switcher", "pendant", "lamp"]: return 1
	if k in ["rug", "mat", "runner", "vase", "plant", "art", "mirror"]: return 2
	if k in ["bath", "basin", "wc", "shower", "sink"]: return 4
	return 3

func sorted_goods(room):
	var list = Furn.ROOMS[room].duplicate()
	if Furn.owns_plot(game.me): list.append_array(MORE[room])
	list.append_array(Furn.ADDITIONS[room])
	if query != "":
		list = []
		for r in Furn.ROOMS:
			list.append_array(Furn.ROOMS[r] + Furn.ADDITIONS[r])
			if Furn.owns_plot(game.me): list.append_array(MORE[r])
	list = list.filter( func(k): return (family == 0 or category(k) == family) and (ceiling == 0 or Furn.price(Furn.variant(k, 1)) <= ceiling) and (query == "" or Furn.name_of(k).to_lower().contains(query)))
	if furniture_sort == 1: list.sort_custom( func(a, b): return Furn.name_of(a) < Furn.name_of(b))
	if furniture_sort in [2, 3]:
		list.sort_custom( func(a, b):
			if Furn.price(a) == Furn.price(b): return Furn.name_of(a) < Furn.name_of(b)
			return Furn.price(a) < Furn.price(b) if furniture_sort == 2 else Furn.price(a) > Furn.price(b))
	return list

func cycle_sort(room):
	furniture_sort = (furniture_sort + 1) % SORTS.size()
	decor_shop(room)

func decor_shop(room = "Гостиная", extra = false):
	screen("Мебель")
	var tabs = GridContainer.new()
	tabs.columns = 2
	body.add_child(tabs)
	for r in Furn.ROOMS:
		key(tabs, r, decor_shop.bind(r), "127563" if room == r else "244553")
	var list = sorted_goods(room)
	var page_id = int(extra)
	var filters = HBoxContainer.new()
	body.add_child(filters)
	key(filters, "Поиск" if query == "" else query, search_goods.bind(room), "315e97")
	key(filters, FAMILIES[family], switch_family.bind(room), "127563" if family else "244553").add_theme_font_size_override("font_size", 14)
	key(filters, "Цена" if not ceiling else "≤%d" % ceiling, search_goods.bind(room), "315e97")
	var controls = HBoxContainer.new()
	body.add_child(controls)
	key(controls, SORTS[furniture_sort], cycle_sort.bind(room), "315e97").add_theme_font_size_override("font_size", 14)
	var pages = []
	if furniture_sort == 0 and not ceiling and not family and query == "":
		pages.append(Furn.ROOMS[room])
		if Furn.owns_plot(game.me): pages.append(MORE[room])
		list = Furn.ADDITIONS[room]
	for start in range(0, list.size(), 4): pages.append(list.slice(start, start + 4))
	if pages.is_empty():
		line("Нет совпадений")
		key(body, "Сбросить", reset_goods.bind(room))
		return
	page_id = page_id % pages.size()
	key(controls, "%d / %d  ›" % [page_id + 1, pages.size()], decor_shop.bind(room, (page_id + 1) % pages.size()), "315e97").size_flags_stretch_ratio = 0.6
	list = pages[page_id]
	for k in list:
		var b = key(body, Furn.name_of(k) + "\nот %d ₽ • 5 видов" % Furn.price(Furn.variant(k, 1)), decor_detail.bind(room, extra, k, 0))
		decor_icon(b, k, extra, 50)

func switch_family(room):
	family = (family + 1) % FAMILIES.size()
	decor_shop(room)

func reset_goods(room):
	family = 0
	query = ""
	ceiling = 0
	decor_shop(room)

func search_goods(room):
	screen("Фильтры")
	line("Название во всех комнатах")
	var term = LineEdit.new()
	body.add_child(term)
	term.custom_minimum_size.y = 54
	term.placeholder_text = "Например, кресло"
	term.text = query
	term.max_length = 32
	line("Цена от самого дешёвого варианта, до ₽", 16)
	var limit = LineEdit.new()
	body.add_child(limit)
	limit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	limit.custom_minimum_size.y = 54
	limit.max_length = 6
	limit.placeholder_text = "Без ограничения"
	if ceiling: limit.text = str(ceiling)
	key(body, "Показать", func():
		query = term.text.strip_edges().to_lower()
		ceiling = maxi(0, int(limit.text))
		decor_shop(room), "127563")
	key(body, "Сбросить", reset_goods.bind(room))
	key(body, "Назад", decor_shop.bind(room))

func decor_icon(b, k, extra, pixels):
	var vp = SubViewport.new()
	b.add_child(vp)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(pixels, pixels)
	var cam = Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = Furn.preview_size(k)
	cam.position = Vector3(2, 2.4, 4)
	cam.look_at(Vector3(0, 0.36 if Furn.base(k) in ["mat", "rug", "runner"] else 0.91, 0))
	var sun = DirectionalLight3D.new()
	vp.add_child(sun)
	sun.rotation_degrees = Vector3(-40, 30, 0)
	var f = preload("res://flat_view.gd").new()
	f.game = game
	vp.add_child(f.stage)
	Furn.model(f, k, 0, 0, false)
	for node in [f.rear, f.west, f.east, f.solid_walls, f.cut_walls]: node.free()
	f.view.free()
	f.camera.free()
	f.free()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	b.icon = vp.get_texture()

var decor_confirm
func decor_detail(room, extra, k, index):
	screen("Покупка")
	back_to(decor_shop.bind(room, extra))
	var sku = Furn.variant(k, index)
	var id = Furn.sku_for(game.me, k, index)
	var owned = id == "" or game.me.get("furniture", {}).has(id)
	line(Furn.name_of(k), 18)
	var art = Button.new()
	art.flat = true
	art.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(art)
	decor_icon(art, sku, extra, 132)
	var choices = HBoxContainer.new()
	body.add_child(choices)
	for i in range(5):
		key(choices, str(i + 1), decor_detail.bind(room, extra, k, i), "127563" if index == i else "315e97")
	var cost = Furn.price(sku)
	line("%s  •  %d ₽" % [Furn.Styles.NAMES[index], cost], 18)
	line("Наличные   %d ₽" % game.me.cash, 16)
	var balance = game.me.cash - cost
	line("Останется   %d ₽" % balance if balance >= 0 else "Не хватает   %d ₽" % ( - balance), 16)
	decor_confirm = key(body, "Уже куплено" if owned else "Купить за %d ₽" % cost, order_furniture.bind(id, cost), "127563")
	decor_confirm.disabled = balance < 0 or owned
	key(body, "Отмена", decor_shop.bind(room, extra))

func order_furniture(id, cost):
	if page != "Покупка" or not visible or decor_confirm.disabled or game.me.is_empty(): return
	if game.moving() or not game.queue.is_empty() or game.me.cash < cost: return
	decor_confirm.disabled = true
	send("order_decor:" + id)

func materials():
	screen("Строймагазин")
	product_id = ""
	catalog_rows.clear()
	stock_label = line("", 16)
	for id in Supply.GOODS:
		var row = key(body, "", product.bind(id), "21455c")
		row.custom_minimum_size.y = 54
		row.icon = Art.product(id)
		row.add_theme_constant_override("icon_max_width", 44)
		row.add_theme_constant_override("h_separation", 9)
		row.get_theme_stylebox("normal").content_margin_left = 7
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", 15)
		catalog_rows[id] = row
	update_shop()

func product(id):
	product_id = id
	quantity = 1
	result_text = ""
	screen("Строймагазин")
	back_to(materials)
	var art = TextureRect.new()
	art.texture = Art.product(id)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size.y = 118
	body.add_child(art)
	var goods = Supply.GOODS[id]
	line(goods[0], 21)
	line("%d ₽ за шт.  •  %s" % [goods[1], goods[2]], 15)
	stock_label = line("", 15)
	var picker = HBoxContainer.new()
	body.add_child(picker)
	minus = key(picker, "−", adjust.bind(-1))
	quantity_label = Label.new()
	quantity_label.custom_minimum_size.x = 100
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	picker.add_child(quantity_label)
	plus = key(picker, "+", adjust.bind(1))
	order_button = key(body, "", purchase, "127563")
	total_label = line("", 15)
	key(body, "Все материалы", materials)
	update_shop()

func adjust(amount):
	quantity = clampi(quantity + amount, 1, 99)
	result_text = ""
	update_shop()

func purchase():
	if order_seq >= 0 or game.moving() or not game.queue.is_empty(): return
	if game.me.cash < quantity * Supply.GOODS[product_id][1]: return
	order_seq = int(game.me.seq) + 1
	game.command("delivery:%s:%d" % [product_id, quantity])
	update_shop()

func update_shop():
	if page != "Строймагазин" or game.me.is_empty(): return
	var p = game.me
	if product_id == "":
		stock_label.text = "Наличные  %d ₽" % p.cash
		for id in catalog_rows:
			var goods = Supply.GOODS[id]
			catalog_rows[id].text = "%s\n%d ₽   •   Запас %d" % [goods[0], goods[1], Supply.count(p, id)]
		return
	var cost = Supply.GOODS[product_id][1] * quantity
	var waiting = order_seq >= 0 or not game.queue.is_empty() or game.moving()
	stock_label.text = "%d ₽ в наличии   •   Запас %d" % [p.cash, Supply.count(p, product_id)]
	quantity_label.text = "%d шт." % quantity
	plus.disabled = quantity >= 99 or waiting
	minus.disabled = quantity <= 1 or waiting
	order_button.text = "Заказать за %d ₽" % cost
	order_button.disabled = waiting or p.cash < cost
	total_label.text = result_text if result_text != "" else ("Не хватает %d ₽" % (cost - p.cash) if p.cash < cost else "Сразу в запас • доставка 0 ₽")
	if waiting: total_label.text = "Заказ обрабатывается…" if order_seq >= 0 else "Завершите текущее действие"

func _process(_dt):
	if game == null: return
	if not company_transfer_action.is_empty(): update_company_transfer()
	if not visible or game.me.is_empty(): return
	if page == "Бизнес": company_app.sync(_dt)
	if page == "Счета бизнеса" and social_seq < 0:
		var current_revision:int=int(game.get("world_snapshot_revision")) if "world_snapshot_revision" in game else -1
		if current_revision<0 or current_revision!=business_bank_snapshot_revision:
			business_bank_snapshot_revision=current_revision
			if business_bank_signature != company_app.view_signature(company_app.view()):bank_business_accounts()
	update_mail()
	if game.latest.has("labor_market"): labor_snapshot = game.latest.labor_market
	var npc_cancelled: bool = not npc_pending_action.is_empty() and game.me.seq < social_seq and game.latest.get("rejected_seq", -1) != social_seq and not game.queue.has(npc_pending_action) and game.pending.get("action","") != npc_pending_action
	if company_transfer_action.is_empty() and social_seq >= 0 and (game.me.seq >= social_seq or ((social_target == -11 or not npc_pending_action.is_empty()) and game.latest.get("rejected_seq", -1) == social_seq) or npc_cancelled):
		npc_pending_action = ""
		social_seq = -1
		social_result = "Действие отменено." if npc_cancelled else game.me.msg
		if social_target == -3:
			community_result = social_result
			social_result = ""
			hub(community_page)
		elif social_target == -8: bank()
		elif social_target == -11:
			var return_to := company_return
			var origin := company_action_revision
			company_return = Callable()
			company_action_revision = -1
			if return_to.is_valid() and screen_revision == origin:
				return_to.call()
			elif page == "Бизнес" or company_app.dialog:
				company_app.open(self, false)
			else:
				social_result = ""
		elif social_target == -6: bank_products()
		elif social_target == -5: career_screen(career_detail_id)
		elif social_target == -4: boutique()
		elif social_target == -2:
			if not game.me.has("household") and game.me.has("lineage"):
				community_result = social_result
				social_result = ""
				hub()
			else: house(house_page)
		elif social_target < 0: clothes()
		else: profile(social_target)
	if order_seq >= 0 and game.me.seq >= order_seq:
		order_seq = -1
		result_text = game.me.msg
	update_shop()

const R = preload("res://residents.gd")
var social_seq = -1
var social_target = -1
var social_result = ""
var list_page = 0

func back_to(fn):
	back_action = fn

func neighbours(offset = 0):
	screen("Жители")
	list_page = offset
	var invite = R.invitation(game.me, game.latest.minutes)
	if invite != "":
		key(body, R.citizen(int(invite))[0] + " зовёт в сквер", invited.bind(int(invite)), "973f62")
	else: line("Тихий двор • дом соседей", 16)
	var ids = range(8)
	for id in game.me.get("friends", {}):
		if int(id) >= 8: ids.append(int(id))
	if offset >= ids.size(): offset = 0
	for i in ids.slice(offset, offset + 4):
		var r = game.me.get("friends", {}).get(str(i), {})
		var state = R.status(game.me, i, game.latest.minutes)
		var info = City.PLACES[state[0]][0] if state[3] >= 1 else "В пути"
		key(body, "%s  •  %s\n%s" % [R.citizen(i)[0], info, R.stage(r)], profile.bind(i), "146f63" if r else "244553")
	var pages = HBoxContainer.new()
	body.add_child(pages)
	if offset: key(pages, "‹ Назад", neighbours.bind(offset - 4))
	if offset + 4 < ids.size(): key(pages, "Далее ›", neighbours.bind(offset + 4), "315e97")
	var row = HBoxContainer.new()
	body.add_child(row)
	key(row, "Дом соседей", send.bind("yard"))
	key(row, "Ателье", send.bind("atelier"))

func invited(i):
	screen("Приглашение")
	back_to(neighbours)
	line(R.citizen(i)[0] + " • Прогуляемся вдвоём? Буду ждать у фонтана в Сиреневом сквере.")
	key(body, "Принять", social.bind(i, "accept"), "146f63")
	key(body, "В другой раз", social.bind(i, "decline"))

func social(i, op):
	if social_seq >= 0: return
	if game.moving() or not game.queue.is_empty():
		social_result = "Дождитесь конца маршрута"
		profile(i)
		return
	social_target = i
	social_seq = int(game.me.seq) + 1
	game.command("social:%d:%s" % [i, op] if i >= 0 else "outfit:" + op)

var npc_pending_action := ""

func npc_social(id: int, op: String):
	if social_seq >= 0:
		social_result = "Предыдущее действие ещё выполняется."
		profile(id)
		return
	if game.moving() or not game.queue.is_empty() or game.pending.has("seq"):
		social_result = "Дождитесь конца маршрута"
		profile(id)
		return
	social_target = id
	social_seq = int(game.me.seq) + 1
	npc_pending_action = "npc47:%d:%s" % [id, op]
	game.command(npc_pending_action)

func npc_hiring():
	business_screen()
	company_app.select(2)

func profile(i):
	if game.me.get("household", {}).get("id", "") == str(i):
		house()
		return
	npc_phone.phone = self
	if npc_phone.enabled() and i >= 0 and i < R.COUNT:
		npc_phone.card(i)
	else: legacy_profile(i)

func legacy_profile(i):
	if game.me.get("household", {}).get("id", "") == str(i):
		house()
		return
	var row = R.citizen(i)
	var r = game.me.get("friends", {}).get(str(i), {})
	var m = int(game.latest.minutes)
	var state = R.status(game.me, i, m)
	var near = R.close_by(game.me, state)
	screen(row[0])
	back_to(neighbours.bind(list_page))
	var description = HBoxContainer.new()
	body.add_child(description)
	var portrait = preload("res://portrait.gd").new()
	description.add_child(portrait)
	portrait.custom_minimum_size = Vector2(60, 62)
	portrait.configure({"style": game.citizen_style(i), "look": R.look(i), "age": R.age(i)}, game.palette, m)
	var bio = Label.new()
	bio.add_theme_font_size_override("font_size", 14)
	bio.text = row[5] + " • " + str(R.age(i)) + " г." + "\n" + row[6] + "\n" + topic_label(i)
	description.add_child(bio)
	line(state[1] if state.size() > 4 else state[1] + " • " + City.PLACES[state[0]][0], 16)
	if social_result != "":
		line(social_result, 15)
		social_result = ""
	if not near:
		key(body, "Идти • " + City.PLACES[state[0]][0], send.bind(state[0]), "315e97")
	if not r:
		if near and state[0] != "yard": key(body, "Познакомиться", social.bind(i, "meet"), "127563")
		elif near:
			line("Утром ищите здесь • " + City.PLACES[row[2]][0])
			key(body, "Постучать • кв. %d" % (i + 1), social.bind(i, "knock"))
		else: line("Подойдите и откройте карточку ещё раз.")
		key(body, "Распорядок дня", routine.bind(i))
		return
	line("%s • дружба %d • ♥ %d" % ["Ссора" if r.get("offended", false) else R.stage(r), r.bond, r.love], 15)
	if near:
		if state[0] == "yard" and not R.meeting(game.me, i, m):
			key(body, "Постучать • кв. %d" % (i + 1), social.bind(i, "knock"), "127563")
		else: key(body, "Поговорить", dialogue.bind(i), "127563")
	if r.get("phone", false): key(body, "Сообщения • %d" % (8101 + i), chat.bind(i))
	elif near: key(body, "Обменяться номерами", social.bind(i, "number"))
	if R.meeting(game.me, i, m):
		if near and state[0] == "home" and not game.me.has("household") and r.love >= 60:
			key(body, "Предложить съехаться", family_cmd.bind("join:" + str(i)), "973f62")
		if near and state[1] == "Визит": key(body, "Войти в гости", visit.bind(i), "127563")
		key(body, "Завершить встречу", social.bind(i, "leave"))
	else: key(body, "Распорядок дня", routine.bind(i))

func topic_label(i): return R.TOPICS[R.citizen(i)[4]]

func routine(i):
	screen("Планы на день")
	back_to(profile.bind(i))
	var day = int(game.latest.minutes / 1440) * 1440
	var shift = i % 4 * 15
	for hour in [410, 550, 760, 840, 1020, 1110, 1280]:
		var start = hour + shift
		var state = R.schedule(i, day + start + 35)
		line("%02d:%02d  →  %s\n%s" % [int(start / 60), start % 60, City.PLACES[state[0]][0], state[1]], 14)

func dialogue(i):
	screen(R.citizen(i)[0])
	back_to(profile.bind(i))
	key(body, "Сказать своими словами", write_to.bind(i))
	var grid = GridContainer.new()
	grid.columns = 2
	body.add_child(grid)
	for topic in R.TOPICS: key(grid, R.TOPICS[topic], social.bind(i, topic))
	key(body, "Подарить цветы • 100 ₽", social.bind(i, "gift"))
	key(body, "Признаться в симпатии", social.bind(i, "flirt"), "973f62")
	if R.meeting(game.me, i, game.latest.minutes):
		key(body, "Выпить чай", social.bind(i, "tea"))
		if game.me.meeting.title == "Свидание": key(body, "Поцеловать", social.bind(i, "kiss"), "973f62")
	var upset = game.me.friends[str(i)].get("offended", false)
	key(body, "Извиниться" if upset else "Поспорить", social.bind(i, "sorry" if upset else "argue"))

func chat(i):
	thread(i)

func history(i, offset = 0):
	screen("История")
	back_to(chat.bind(i))
	var log = game.me.friends[str(i)].memory.duplicate()
	log.reverse()
	for entry in log.slice(offset, offset + 2):
		var m = int(entry[0])
		line("День %d • %02d:%02d\n%s" % [m / 1440 + 1, m / 60 % 24, m % 60, entry[2]], 14)
	if log.size() > 2: key(body, "Ещё  ›", history.bind(i, offset + 2 if offset + 2 < log.size() else 0))

func visit(i):
	if game.me.place != "yard" or R.status(game.me, i, game.latest.minutes)[1] != "Визит": return
	hide()
	var w = Window.new()
	game.ui.add_child(w)
	w.title = "Тихий двор • " + R.citizen(i)[0]
	w.exclusive = true
	w.size = Vector2i(650, 445)
	w.close_requested.connect(w.queue_free)
	var col = VBoxContainer.new()
	w.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var flat = preload("res://flat_view.gd").new()
	col.add_child(flat)

	flat.setup(game, 31 + i % 2, i % 4, false)
	flat.camera.size = 11.2
	flat.camera.position = Vector3(5.4, 9, 12)
	flat.camera.look_at(Vector3(5.4, 0.75, 1.8))
	flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var host_actor = game.person(R.citizen(i)[0], R.look(i), game.citizen_style(i), R.age(i))
	for person in [host_actor, game.person(game.me.name, int(game.me.look), game.me.style, game.CharacterAppearance.years(game.me, int(game.latest.minutes)))]:
		person.reparent(flat.stage, false)
		person.position = Vector3(5.8 if person == host_actor else 4.1, 0.1, 0.47)
		person.rotation.y = PI * 0.5 if person.position.x < 5 else - PI * 0.5
	var session = game
	key(col, "Выпить чай вместе", func():
		session.command("social:%d:tea" % i)
		w.queue_free(), "127563")
	key(col, "Выйти во двор", func():
		session.command("social:%d:leave" % i)
		w.queue_free())
	w.popup_centered()

func try_on(i):
	screen("Примерка")
	back_to(clothes)
	var preview = game.fitting_room(body, Vector2i(264, 240))
	var opts = game.me.style.duplicate()
	while opts.size() < 7: opts.append(0)
	opts[6] = i
	if opts.size() > 7: opts[7] = 0
	game.dress(preview, game.me.look, opts, game.CharacterAppearance.years(game.me, int(game.latest.minutes)))
	line(R.OUTFITS[i])
	var free = i == 0 or str(i) in game.me.get("closet", [])
	key(body, "Надеть" if free else "Купить за %d ₽" % R.COST[i], social.bind(-1, str(i)), "127563").disabled = not free and game.me.cash < R.COST[i]
	key(body, "Отмена", clothes)

func clothes():
	screen("Гардероб")
	key(body, "Магазин одежды", boutique, "834877")
	line("Наличные • %d ₽" % game.me.cash)
	if social_result != "":
		line(social_result)
		social_result = ""
	for i in range(4):
		var owned = i == 0 or str(i) in game.me.get("closet", [])
		var price = "Примерить" if owned else "Примерить • %d ₽" % R.COST[i]
		var b = key(body, R.OUTFITS[i] + "\n" + price, try_on.bind(i), ["334a61", "247766", "993e5e", "485395"][i])
		b.disabled = not owned and game.me.place != "atelier"
	if game.me.place != "atelier": key(body, "Идти в ателье", send.bind("atelier"))
	key(body, "Изменить внешность", func():
		hide()
		game.wardrobe())

var selected_child = 0
var house_page = 0
func family_cmd(op):
	if social_seq >= 0: return
	if game.moving() or not game.queue.is_empty():
		social_result = "Дождитесь конца маршрута"
		house(house_page)
		return
	if op in ["divorce", "switch"] or op.begins_with("join:"): house_page = 0
	social_target = -2
	social_seq = int(game.me.seq) + 1
	game.command("family:" + op)

func family_button(title, op, parent: Control = body):
	key(parent, title, family_cmd.bind(op), "146f63")

func family_card(parent: Control, resident: Dictionary, role: String, details: String, on_select := Callable()):
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UI_PANEL
	style.border_color = Color("416372")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var face = preload("res://portrait.gd").new()
	face.custom_minimum_size = Vector2(58, 57)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(face)
	face.configure(resident, game.palette, int(game.latest.get("minutes", 0)))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var heading := line(role, 13, text) as Label
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.add_theme_color_override("font_color", UI_MINT)
	for value in [[str(resident.get("name", "—")), 17], [details, 14]]:
		var desc := line(value[0], value[1], text) as Label
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if on_select.is_valid(): key(text, "Открыть", on_select, "263e49")


func house(section = 0):
	house_page = section
	var p = game.me
	screen(["Семья", "Бюджет", "Вдвоём", "Дети", "История", "Быт", "Брак", "Забота", "Родословная", "Гости", "Поколения"][section])
	if section: back_to(house.bind(3) if section in [7, 8] else house)
	if social_result != "":
		line(social_result, 15)
		social_result = ""
	if not p.has("household"): return
	var h = p.household
	var m = int(game.latest.minutes)
	match section:
		0:
			var members = mail_scroll()
			members.name = "FamilyMembers"
			var relationship: String = ["Живём вместе", "Кольца куплены", "Помолвка", "В браке"][clampi(int(h.stage), 0, 3)]
			line(relationship, 14, members)
			family_card(members, p, "ВЫ", "%d лет" % p.get("age", 18))
			family_card(members, h.other, "ПАРТНЁР", "%d лет  ·  %s" % [h.other.get("age", 18), h.activity])
			family_button("Сменить персонажа", "switch", members)
			for j in range(1, 6):
				key(members, ["", "Общий бюджет", "Вдвоём  ♥ %d" % h.love, "Дети • %d" % h.children.size(), "История семьи", "Домашние дела"][j], house.bind(j))

		1:
			line("В кассе   %d ₽" % h.fund, 22)
			line("У вас   %d ₽ · у партнёра %d ₽" % [p.cash, h.other.cash])
			var goal := int(h.get("goal_045", 0))
			if goal > 0:
				line("Цель • %d / %d ₽" % [mini(int(h.fund), goal), goal], 14)
				family_button("Убрать цель", "goal:0")
			else:
				family_button("Цель • 5 000 ₽", "goal:5000")
				family_button("Цель • 10 000 ₽", "goal:10000")
			for row in h.get("cash_history_045", []).slice(0, 8):
				if row is Dictionary: line("День %d • %s • %+d ₽" % [int(row.day) + 1, row.title, row.amount], 14)
			family_button("Внести 100 ₽", "deposit")
			family_button("Взять 100 ₽", "withdraw")
			line("Коммунальные услуги • 100 ₽ в день", 15)
			family_button("Из кассы • оплатить %d ₽" % h.due, "pay")
			scroll_content()
		2:
			line(["Живём вместе", "Кольца куплены", "Помолвка", "В браке"][h.stage], 18)
			family_button("Обнять", "hug")
			family_button("Поцеловать", "kiss")
			family_button("Помириться" if h.upset else "Поспорить", "sorry" if h.upset else "argue")
			if h.stage == 3: key(body, "Фамилия и развод", house.bind(6))
			if h.stage == 2: key(body, "Пригласить гостя", house.bind(9))
			if h.stage < 3:
				line("Расходы из общей кассы", 14)
				family_button(["Кольца • 500 ₽", "Предложить брак", "Свадьба • 1000 ₽"][h.stage], ["rings", "propose", "wedding"][h.stage])
		3:
			var children = mail_scroll()
			key(children, "Семейное древо", house.bind(8))
			for index in range(h.children.size()):
				var child: Dictionary = h.children[index]
				var age := maxi(0, int((m - child.born) / 1440))
				var stage := "Младенец" if age < 3 else ("Ребёнок" if age < 12 else ("Подросток" if age < 18 else "Взрослый"))
				family_card(children, child, "РЕБЁНОК", "%s · %d г." % [stage, age], select_child.bind(index))
			if h.children: family_button("Заняться детьми", "care", children)
			if h.has("due_birth"):
				if h.due_birth > m: line("До рождения • %d ч" % ceili((h.due_birth - m) / 60.0), 17, children)
				else:
					var field = LineEdit.new()
					field.placeholder_text = "Имя ребёнка"
					field.max_length = 16
					children.add_child(field)
					key(children, "Выбрать имя", func(): family_cmd("birth:" + field.text))
			elif h.children.size() < 2: family_button("Планировать ребёнка", "plan", children)

		4:
			for event in h.memory.slice(0, 6):
				line("День %d • %s" % [1 + int(event[0] / 1440), event[1]], 15)
		5:
			line("Запас продуктов • %d" % p.stock)
			family_button("Готовить вместе • 2 порции", "cook")
			family_button("Спать вместе", "sleep")
			family_button("Убирает • " + (h.other.name if h.chore else "вы"), "chores")

		6:
			var field = LineEdit.new()
			field.max_length = 14
			field.placeholder_text = "Общая фамилия"
			body.add_child(field)
			key(body, "Взять фамилию", func(): family_cmd("surname:" + field.text))
			line("При разводе каждому по %d ₽. Дом общий. Купленные в браке вещи делятся по очереди. Деньги от продажи получит владелец." % int(h.fund / 2), 15)
			line("Сначала оплатите счета • %d ₽" % h.due, 15)
			key(body, "Подтвердить развод", family_cmd.bind("divorce"), "973f62")

		7:
			if selected_child >= h.children.size(): return
			var c = h.children[selected_child]
			var age = int((m - c.born) / 1440)
			line(c.name + " • " + str(age) + " г.")
			line("Здоровье %d • Сытость %d\nЧистота %d • Радость %d" % [c.get("health", 100), c.get("food", 90), c.get("clean", 90), c.get("joy", 90)], 15)
			var school = "Детский сад" if age < 7 else ("Школа" if age < 16 else ("Колледж" if age < 18 else "Университет"))
			if age >= 3: line(school + " • оценка " + str(c.get("grade", 0)), 15)
			for pair in [["meal", "Покормить"], ["wash", "Искупать"], ["play", "Поиграть"], ["lesson", "Занятие"], ["treat", "Лечение • 50 ₽"]]:
				if pair[0] == "lesson" and age < 3: continue
				family_button(pair[1], "child:%d:%s" % [selected_child, pair[0]])
		8:
			var tree = mail_scroll()
			line("Родители", 14, tree)
			line(p.name + "  +  " + h.other.name, 17, tree)
			if h.children: line("↓  Дети", 14, tree)
			for child in h.children:
				family_card(tree, child, "РЕБЁНОК", "%d г." % maxi(0, int((m - child.born) / 1440)))
				line("Родители при рождении • " + " и ".join(child.parents), 14, tree)
			if not h.children: line("Детей пока нет", 15, tree)
			if preload("res://household.gd").generation_ready(p, m): key(tree, "Смена поколений", house.bind(10))
			if p.has("lineage"): key(tree, "Предки", ancestry.bind(0))

		9:
			line("Выберите свидетеля")
			var count = 0
			for id in p.get("friends", {}):
				if id == h.id or not p.friends[id].get("phone", false): continue
				family_button(R.citizen(int(id))[0], "guest:" + id)
				count += 1
				if count == 6: break
			if not count: line("Обменяйтесь номерами с друзьями")

		10:
			line("Оба родителя достигли 80 лет. Если продолжить, их жизнь завершится, а выбранный взрослый ребёнок получит дом, имущество и сбережения. Остальные дети останутся в древе. Сначала игра сохранит резервную копию.", 15)
			for index in range(h.children.size()):
				family_button("Продолжить • " + h.children[index].name, "successor:" + str(index))

func ancestry(offset):
	screen("Предки")
	back_to(house.bind(8))
	var tree = game.me.lineage.duplicate()
	tree.reverse()
	for generation in tree.slice(offset, offset + 3):
		line(" + ".join(generation.parents), 16)
		line("Дети • " + ", ".join(generation.children), 14)
	if tree.size() > 3: key(body, "Далее", ancestry.bind(offset + 3 if offset + 3 < tree.size() else 0))

func select_child(index):
	selected_child = index
	house(7)

const Community = preload("res://community.gd")
const FinanceCharts = preload("res://finance_charts_045.gd")
const Bank = preload("res://bank_045.gd")
const Career = preload("res://career_045.gd")
var labor_snapshot: Dictionary = {}
var career_filter := ""
var career_detail_id := ""
var community_page = 0
var community_result = ""
var writing_to = -1

func net(op):
	if social_seq >= 0 or game.moving() or not game.queue.is_empty(): return
	social_target = -3
	social_seq = int(game.me.seq) + 1
	game.command("community:" + op)

func hub(section = 0):
	community_page = section
	var p = game.me
	var m = int(game.latest.minutes)
	var names = ["Город", "Учёба и работа", "Лента", "Чат", "Семейный доступ", "Сообщение", "Голос", "Работа"]
	screen(names[section])
	if section: back_to(profile.bind(writing_to) if section == 5 else hub)
	if community_result:
		line(community_result, 14)
		community_result = ""
	match section:
		0:
			line("%s • %d лет" % [p.name, Community.age(p, m)])
			line("Здоровье %d • Репутация %d" % [p.get("health", 100), p.get("reputation", 50)], 15)
			if p.has("lineage"): key(body, "Предки", ancestry.bind(0))
			if p.get("health", 100) < 100: key(body, "Лечение • 50 ₽", net.bind("doctor:"))
			for i in [7, 2, 3, 6, 4]: key(body, names[i], hub.bind(i), "146f63" if i == 1 else "244553")
		7:
			work_board()
		1:
			var level = int(p.get("degree", 0))
			line("Квалификация • " + Community.JOBS[level])
			key(body, "Смена • +%d ₽" % (100 + level * 75), net.bind("job:"))
			line(Community.COURSES[level], 20)
			if level < 3:
				var q = Community.QUESTIONS[level]
				line(q[0])
				for i in range(3): key(body, q[1][i], net.bind("study:%d:%d" % [level, i]))
			else: line("Высшее образование получено")
		2, 3, 5:
			var field = LineEdit.new()
			field.max_length = 80
			field.placeholder_text = "Введите сообщение"
			var op = "post:" if section == 2 else "chat:"
			if section == 5:
				op = "write:%d:" % writing_to
				line(R.citizen(writing_to)[0])
				key(body, "История", history.bind(writing_to))
			else:
				line("Видят все игроки мира", 14)
				var feed = game.latest.get("post" if section == 2 else "chat", [])
				for entry in feed.slice(0, 3): line(entry[0] + " • " + entry[1].left(68), 14)
				key(body, "Обновить", hub.bind(section))
			body.add_child(field)
			key(body, "Отправить", func(): net(op + field.text), "146f63")
		4:
			line("Доступ к вашей семье", 16)
			line("Быт разрешает уход и готовку. Счета добавляют оплату из кассы. Повторное нажатие меняет права.", 14)
			for other in game.latest.players:
				if other.id == p.id: continue
				var id = str(int(other.id))
				var role = p.get("access", {}).get(id, "none")
				var next = {"none": "care", "care": "bills", "bills": "none"}[role]
				var row = HBoxContainer.new()
				body.add_child(row)
				key(row, other.name + " • " + {"none": "закрыто", "care": "быт", "bills": "счета"}[role], net.bind("grant:" + id + ":" + next))
				var allowed = other.get("access", {}).get(str(int(p.id)), "none")
				if allowed != "none": key(row, "Помочь", assist.bind(id, allowed))
			if game.latest.players.size() == 1: line("Подключите второго игрока")
		6:
			line("Голосовое сообщение")
			line("Запись длится одну секунду. После отправки её смогут прослушать все игроки мира до следующей записи.", 15)
			key(body, "Записать", record_voice)
			if not clip.is_empty():
				key(body, "Прослушать", play_voice.bind(clip))
				key(body, "Отправить в мир", net.bind("voice:" + Marshalls.raw_to_base64(clip)))
			var voice = game.latest.get("voice", {})
			if voice: key(body, "Слушать • " + voice.from, play_voice.bind(Marshalls.base64_to_raw(voice.audio)))
			key(body, "Обновить", hub.bind(6))

func assist(id, role):
	screen("Помощь")
	back_to(hub.bind(4))
	for pair in [["care", "Дети"], ["cook", "Ужин"], ["chores", "Уборка"], ["pay", "Оплата счетов"]]:
		if pair[0] != "pay" or role == "bills": key(body, pair[1], net.bind("assist:" + id + ":" + pair[0]))

func write_to(i):
	thread(i)

var clip = PackedByteArray()
var mic
var mic_bus = ""
func stop_voice():
	if is_instance_valid(mic):
		mic.stop()
		mic.queue_free()
		mic = null
	var idx = AudioServer.get_bus_index(mic_bus)
	if idx > 0: AudioServer.remove_bus(idx)
	mic_bus = ""

func record_voice():
	if mic: return
	if OS.has_feature("android") and not OS.request_permission("RECORD_AUDIO"):
		community_result = "Разрешите микрофон и повторите"
		hub(6)
		return
	mic_bus = "Voice" + str(get_instance_id())
	AudioServer.add_bus()
	var idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, mic_bus)
	AudioServer.set_bus_mute(idx, true)
	var capture = AudioEffectCapture.new()
	capture.buffer_length = 1.5
	AudioServer.add_bus_effect(idx, capture)
	mic = AudioStreamPlayer.new()
	add_child(mic)
	mic.bus = mic_bus
	mic.stream = AudioStreamMicrophone.new()
	mic.play()
	screen("Запись…")
	line("Говорите сейчас")
	await get_tree().create_timer(1.1).timeout
	if not mic or mic_bus == "" or AudioServer.get_bus_effect(idx, 0) != capture: return
	var samples = capture.get_buffer(capture.get_frames_available())
	stop_voice()
	clip.clear()
	var rate = AudioServer.get_mix_rate()
	var peak = 0.0
	for j in range(mini(5000, int(samples.size() * 5000 / rate))):
		var value = samples[int(j * rate / 5000)].x
		peak = maxf(peak, absf(value))
		clip.append(clampi(int(value * 127), -128, 127) & 255)
	if peak < 0.001:
		clip.clear()
		community_result = "Нет сигнала микрофона"
	if page == "Запись…": hub(6)

func play_voice(data):
	var wave = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_8_BITS
	wave.mix_rate = 5000
	wave.data = data
	var player = AudioStreamPlayer.new()
	add_child(player)
	player.stream = wave
	player.finished.connect(player.queue_free)
	player.play()

func _exit_tree(): stop_voice()

const Mail = preload("res://messages.gd")
var chat_id = ""
var mail_seq = -1
var mail_action = ""
var chat_input
var chat_log
var chat_hint
var chat_status
var chat_mood
var chat_list
var mail_search
var sent_to = ""
var mail_signature = ""
var chat_scroll
var drafts = {}


func mail_label(parent, txt, font = 14, color = "edf5ff"):
	var label = Label.new()
	label.text = txt
	label.add_theme_color_override("font_color", Color(color))
	label.add_theme_font_size_override("font_size", font)
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func mail_scroll():
	var sc = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true
	sc.scroll_deadzone = 8
	body.add_child(sc)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 7)
	sc.add_child(col)
	return col

func mail_face(parent, id, fn):
	var b = key(parent, "", fn, "193657")
	b.custom_minimum_size = Vector2(60, 58)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var face = preload("res://portrait.gd").new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(face)
	var person = game.me.household.other if Mail.family(game.me, id) else {"style": game.citizen_style(int(id)), "look": R.look(int(id)), "age": R.age(int(id))}
	face.configure(person, game.palette, int(game.latest.get("minutes", 0)))
	return b

func inbox():
	screen("Сообщения")
	mail_search = LineEdit.new()
	mail_search.placeholder_text = "Поиск по имени"
	mail_search.clear_button_enabled = true
	mail_search.custom_minimum_size.y = 40
	body.add_child(mail_search)
	mail_search.text_changed.connect(list_messages)
	chat_list = mail_scroll()
	list_messages("")
	key(body, "Жители и знакомства", neighbours, "315e97")

func list_messages(query):
	for widget in chat_list.get_children():
		chat_list.remove_child(widget)
		widget.queue_free()
	var p = game.me
	var sorted = []
	for id in Mail.ids(p):
		var who = Mail.title(p, id)
		if not who.to_lower().contains(query.to_lower().strip_edges()): continue
		var r = Mail.contact(p, id)
		var log = Mail.history(r)
		var recent = log.back() if log else [-1, false, "Семья" if Mail.family(p, id) else ("Начните разговор" if r.get("phone", false) else "Обменяйтесь номерами")]
		sorted.append([id, recent, r.get("unread", 0)])
	sorted.sort_custom( func(a, b): return a[2] > b[2] if a[2] != b[2] else a[1][0] > b[1][0])
	if not sorted:
		var tip = mail_label(chat_list, "Никого не нашли" if query else "Нажми на прохожего и выбери «Знакомство и отношения». Здесь появится ваш разговор.", 16)
		tip.clip_text = false
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for item in sorted:
		var id = item[0]
		var recent = item[1]
		var row = HBoxContainer.new()
		chat_list.add_child(row)
		mail_face(row, id, chat.bind(int(id)))
		var tile = key(row, "", chat.bind(int(id)), "165460" if item[2] else "1d3957")
		var col = VBoxContainer.new()
		tile.add_child(col)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_left = 7
		col.offset_right = -5
		col.offset_top = 1
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 0)
		var age = person_age(id)
		var m = int(recent[0])
		mail_label(col, Mail.title(p, id) + ", " + str(age), 15)
		var status = "В сети" if Mail.online(p, id, game.latest.minutes) else "Не в сети"
		if m >= 0: status += "  •  %02d:%02d" % [m / 60 % 24, m % 60]
		if item[2]: status += "  •  +%d" % item[2]
		mail_label(col, status, 12, "73e1c9" if item[2] or status.begins_with("В сети") else "bdcde3")
		mail_label(col, recent[2], 13, "dbe8fb")

func person_age(id):
	if Mail.family(game.me, id): return Community.age(game.me.household.other, game.latest.minutes)
	return R.age(int(id))

func relation_bar(title_text, n, color):
	var row = HBoxContainer.new()
	body.add_child(row)
	mail_label(row, title_text, 14).custom_minimum_size.x = 78
	var bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(126, 9)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value = clampi(n, 0, 100)
	for kind in ["background", "fill"]:
		var skin = StyleBoxFlat.new()
		skin.bg_color = Color(color if kind == "fill" else "35506b")
		skin.set_corner_radius_all(5)
		bar.add_theme_stylebox_override(kind, skin)
	row.add_child(bar)
	var score = mail_label(row, "%d%%" % bar.value, 14)
	score.custom_minimum_size.x = 42
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func thread(i):
	var id = str(i)
	var p = game.me
	if not id in Mail.ids(p):
		inbox()
		return
	screen("Переписка")
	back_to(inbox)
	chat_id = id
	var r = Mail.contact(p, id)
	var partner = Mail.family(p, id)
	var row = HBoxContainer.new()
	body.add_child(row)
	mail_face(row, id, profile.bind(i))
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_theme_constant_override("separation", 0)
	var age = person_age(id)
	var suffix = "лет" if age % 100 in range(11, 15) else ("год" if age % 10 == 1 else ("года" if age % 10 in [2, 3, 4] else "лет"))
	mail_label(col, "%s, %d %s" % [Mail.title(p, id), age, suffix], 16)
	chat_status = mail_label(col, "", 13, "71ecd2")
	chat_mood = mail_label(col, Mail.mood(p, id, game.latest.minutes), 13, "ffda92")
	var call_button = key(row, "Звонок", phone_call, "13675f")
	call_button.custom_minimum_size.x = 62
	call_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	call_button.add_theme_font_size_override("font_size", 14)
	relation_bar("Дружба", r.get("bond", p.household.get("bond", 0) if partner else 0), "4ce0c1")
	relation_bar("Симпатия", p.household.love if partner else r.get("love", 0), "f681ad")
	chat_log = mail_scroll()
	chat_scroll = chat_log.get_parent()
	render_messages()
	chat_hint = mail_label(body, "", 13, "ffdb99")
	chat_hint.visible = false
	var actions = HBoxContainer.new()
	body.add_child(actions)
	if partner or r.get("phone", false):
		key(actions, "Ответы", mail_menu.bind(0))
		key(actions, "Действия", mail_menu.bind(1), "166458")
		key(actions, "Ещё", mail_menu.bind(2))
	else:
		call_button.disabled = true
		key(actions, "Обменяться номерами", mail_send.bind("number"), "166458")
	var compose = HBoxContainer.new()
	body.add_child(compose)
	chat_input = LineEdit.new()
	chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_input.placeholder_text = "Сообщение…"
	chat_input.max_length = 80
	chat_input.text = drafts.get(id, "")
	compose.add_child(chat_input)
	chat_input.text_changed.connect( func(t): drafts[id] = t)
	chat_input.text_submitted.connect( func(_t): submit_message())
	var send_button = key(compose, "Отправить", submit_message, "117665")
	send_button.custom_minimum_size.x = 94
	send_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	send_button.add_theme_font_size_override("font_size", 15)
	update_mail()

func render_messages():
	for widget in chat_log.get_children():
		chat_log.remove_child(widget)
		widget.queue_free()
	var log = Mail.history(Mail.contact(game.me, chat_id))

	if not log: mail_label(chat_log, "Напиши первым или выбери ответ", 14, "d4e7ff")
	for entry in log:
		var m = int(entry[0])
		var row = HBoxContainer.new()
		chat_log.add_child(row)
		row.alignment = BoxContainer.ALIGNMENT_END if entry[1] else BoxContainer.ALIGNMENT_BEGIN
		var panel = PanelContainer.new()
		var skin = StyleBoxFlat.new()
		skin.bg_color = Color("126857" if entry[1] else "243f63")
		skin.set_corner_radius_all(13)
		skin.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", skin)
		row.add_child(panel)
		var col = VBoxContainer.new()
		panel.add_child(col)
		var label = mail_label(col, entry[2], 15)
		label.clip_text = false
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = clampi(entry[2].length() * 9, 106, 196)
		var time = mail_label(col, "День %d  •  %02d:%02d" % [m / 1440 + 1, m / 60 % 24, m % 60], 11, "b9e2eb")
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chat_scroll.set_deferred("scroll_vertical", 100000)
	scroll_end(chat_scroll)

func scroll_end(sc):
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(sc): sc.scroll_vertical = 100000

func submit_message():
	var t = chat_input.text.strip_edges()
	if t: mail_send("write:" + t)

func mail_send(op):
	if mail_seq >= 0 or social_seq >= 0 or game.moving() or not game.queue.is_empty():
		if is_instance_valid(chat_hint):
			chat_hint.text = "Дождись завершения действия"
			chat_hint.show()
		return
	sent_to = chat_id
	mail_action = op
	mail_seq = int(game.me.seq) + 1
	game.command("mail:" + chat_id + ":" + op)

func phone_call():
	mail_send("call")

func mail_menu(mode):
	var i = int(chat_id)
	screen(["Ответы", "Действия", "Ещё"][mode])
	back_to(thread.bind(i))
	var partner = Mail.family(game.me, chat_id)
	var options = [["hello", "text", "plan"], ["date", "garden", "invite", "flowers"], ["heart", "miss", "love"]][mode]
	if partner: options = [["hello", "text"], ["flowers"], ["miss", "love"]][mode]
	if mode == 1 and not partner and R.meeting(game.me, i, game.latest.minutes):
		var place = game.me.meeting.place
		key(body, "К месту встречи", send.bind(place), "315e97")
	if mode == 0 and not partner and R.invitation(game.me, game.latest.minutes) == chat_id: options = ["accept", "decline"] + options
	for op in options:
		key(body, Mail.TITLES[op] + (" • 100 ₽" if op == "flowers" else ""), quick_message.bind(i, op), "155f63")
	if mode == 2:
		key(body, "Карточка", profile.bind(i))
		if not partner: key(body, "История встреч", history.bind(i))
		key(body, "Голосовой чат игроков", hub.bind(6))

func quick_message(i, op):
	thread(i)
	mail_send(op)

func update_mail():
	if mail_seq >= 0 and game.me.seq >= mail_seq:
		mail_seq = -1
		if mail_action != "read" and chat_id != "" and chat_id == sent_to:
			var id = chat_id
			var result = game.me.msg
			var log = Mail.history(Mail.contact(game.me, id))
			var delivered = log and log.back()[2] == result
			if delivered and mail_action.begins_with("write:") and chat_input.text.strip_edges() == mail_action.trim_prefix("write:"): drafts.erase(id)
			if mail_action == "call" and delivered and DisplayServer.tts_get_voices_for_language("ru").size() > 0:
				DisplayServer.tts_speak(result, DisplayServer.tts_get_voices_for_language("ru")[0])
			thread(int(id))
			if not delivered:
				chat_hint.text = result
				chat_hint.show()
	if page == "Сообщения":
		var signature = str([int(game.latest.minutes / 15), game.me.get("mail_day", -1), game.me.get("seq", 0)])
		if signature != mail_signature:
			mail_signature = signature
			list_messages(mail_search.text)
	if chat_id == "": return
	var r = Mail.contact(game.me, chat_id)
	var minute = int(game.latest.minutes)
	chat_mood.text = Mail.mood(game.me, chat_id, minute)
	chat_status.text = "В сети" if Mail.online(game.me, chat_id, minute) else "Не в сети"
	if r.get("unread", 0) > 0 and mail_seq < 0 and game.queue.is_empty() and not game.moving():
		render_messages()
		mail_send("read")

var work_status
func work_board():
	key(body, "Вакансии и карьера", career_screen.bind(""), "116c63")
	key(body, "Вакансии предприятий", company_jobs)
	var p = game.me
	line("%d ₽   •   Энергия %d/100" % [p.cash, p.energy], 16)
	work_status = line("Выполнено заказов • %d" % p.get("deliveries", 0), 15)
	if p.has("contract"):
		var id = int(p.contract.id)
		line(Community.ORDERS[id][5], 16)
		key(body, "Продолжить доставку", work_detail.bind(id), "107864")
		key(body, "Отменить заказ", net.bind("order:cancel"))
	else:
		for id in range(Community.ORDERS.size()):
			var job = Community.ORDERS[id]
			key(body, "%s  •  +%d ₽" % [job[0], job[3]], work_detail.bind(id), "116c63")
	key(body, "Отдых на площади • 0 ₽", work_rest)
	key(body, "Учёба и ежедневная смена", hub.bind(1))

const BusinessApp = preload("res://business_app_0463.gd")
var company_app = BusinessApp.new()

func business_screen():
	company_app.open(self)

func company_jobs():
	company_app.phone = self
	company_app.select(5)

func business_property():
	hide()
	preload("res://commercial_view_0461.gd").new().launch(game)

func company_shift(employer: int):
	if social_seq >= 0 or game.moving() or not game.queue.is_empty(): return
	hide()
	game.business_shift(employer)

var company_return := Callable()
var company_action_revision := -1

# Transfer state is tied to the exact gameplay command, not to any new player sequence.
# A queue cancellation has no host ACK; do not leave the phone waiting forever.
var company_transfer_action := ""
var company_transfer_state := ""
var company_transfer_detail := ""
var company_transfer_status: Label

func send_company_transfer(action: String, return_to: Callable, feedback: Label, confirm: Button, cancel: Button) -> void:
	if social_seq >= 0 or company_transfer_queued():
		feedback.text = "Операция уже выполняется. Дождитесь ответа."
		return
	if game.moving() or not game.queue.is_empty() or game.pending.has("seq"):
		feedback.text = "Завершите текущее действие, затем повторите."
		return
	company_transfer_action = "business3:" + action
	company_transfer_state = ""
	company_transfer_detail = ""
	company_transfer_status = feedback
	company_send(action, return_to)
	feedback.text = "Перевод обрабатывается…"
	confirm.disabled = true
	cancel.disabled = true
	if is_instance_valid(back_button): back_button.disabled = true
	if is_instance_valid(close_phone_button): close_phone_button.disabled = true

func company_transfer_queued() -> bool:
	if str(game.pending.get("action", "")).begins_with("business3:transfer:"): return true
	for action in game.queue:
		if str(action).begins_with("business3:transfer:"): return true
	return false

func note_company_transfer_result(action: String, seq: int, state: String, detail: String) -> void:
	if company_transfer_action != action or social_seq != seq: return
	company_transfer_state = state
	company_transfer_detail = detail

func update_company_transfer() -> void:
	if company_transfer_state.is_empty():
		if game.pending.get("action") == company_transfer_action:
			if is_instance_valid(company_transfer_status) and game.session.active() and not game.session.reason.is_empty():
				company_transfer_status.text = "Связь прервана. Проверяем статус операции."
			return
		if game.queue.has(company_transfer_action): return
		company_transfer_state = "cancelled"
		company_transfer_detail = "Перевод не отправлен: действие отменено."
	var origin := company_action_revision
	var refresh := company_return
	var detail := company_transfer_detail
	if detail.is_empty():
		detail = "Не удалось подтвердить результат перевода. Проверьте историю." if company_transfer_state == "unknown" else "Перевод не выполнен."
	company_transfer_action = ""
	company_transfer_state = ""
	company_transfer_detail = ""
	company_transfer_status = null
	company_return = Callable()
	company_action_revision = -1
	social_seq = -1
	game.company_transfer_notice = detail
	if visible and not game.me.is_empty():
		if screen_revision == origin and refresh.is_valid():
			game.company_transfer_notice = ""
			social_result = detail
			refresh.call()
		elif page == "Счета бизнеса": bank_business_accounts()
		elif page == "Бизнес": company_app.open(self, false)

func company_send(action: String, return_to := Callable()):
	if social_seq >= 0: return
	if game.moving() or not game.queue.is_empty():
		social_result = "Завершите текущее действие, затем повторите."
		if return_to.is_valid(): return_to.call()
		else: company_app.open(self, false)
		return
	company_return = return_to
	company_action_revision = screen_revision
	social_target = -11
	social_seq = int(game.me.seq) + 1
	game.command("business3:" + action)

func career_send(action: String):
	if social_seq >= 0 or game.moving() or not game.queue.is_empty(): return
	if career_detail_id == "barista" and action in ["task:0", "task:1"]:
		hide()
		game.career_coffee(int(action.get_slice(":", 1)))
		return
	social_target = -5
	social_seq = int(game.me.seq) + 1
	game.command("career:" + action)

func career_screen(id: String):
	career_detail_id = id
	var p: Dictionary = game.me
	var profile_045: Dictionary = Career.profile(p)
	var job_id: String = str(profile_045.get("job", ""))
	var active: Dictionary = profile_045.get("active", {})
	if not active.is_empty() and (int(active.day) != int(game.latest.minutes / 1440) or not Career.scheduled(int(game.latest.minutes))): active = {}
	var course: Dictionary = profile_045.get("study", {})
	if not Career.JOBS.has(id):
		screen("Вакансии")
		back_to(hub.bind(7))
		if social_result:
			line(social_result, 14)
			social_result = ""
		if Career.JOBS.has(job_id):
			key(body, "Моя работа · " + Career.JOBS[job_id].name, career_screen.bind(job_id), "116c63")
		var stats: Dictionary = game.latest.get("labor_market", labor_snapshot)
		game.pending["labor_market"] = true
		if not stats.is_empty(): line("Рабочие места жителей • %d/%d · без места • %d · карьеры игроков • %d" % [stats.assigned, stats.residents, stats.get("unassigned", 0), stats.player_jobs], 14)
		else: key(body, "Обновить данные района", career_screen.bind(""))
		var search := LineEdit.new()
		search.placeholder_text = "Профессия или работодатель"
		search.text = career_filter
		search.max_length = 60
		body.add_child(search)
		var cards := VBoxContainer.new()
		body.add_child(cards)
		search.text_changed.connect(func(value: String):
			career_filter = value
			career_cards(cards, value))
		career_cards(cards, career_filter)
		if not profile_045.get("history", []).is_empty():
			key(body, "История работы", career_history)
		scroll_content()
		return
	var job: Dictionary = Career.JOBS[id]
	screen(job.name)
	back_to(career_screen.bind(""))
	line(job.employer, 19)
	line("Навык: " + job.skill)
	line("Смена • от %d ₽" % int(job.base))
	if social_result:
		line(social_result, 14)
		social_result = ""
	var level: int = Career.level(p, id)
	if job_id == id:
		line("Форма надета" if not active.is_empty() and Career.scheduled(int(game.latest.minutes)) else "Повседневный комплект", 14)
	key(body, "Посмотреть рабочую форму", career_uniform_preview.bind(id), "315e97")
	FinanceCharts.attach_career(body, p, id)
	line("Карьерная лестница", 17)
	for i in range(job.ranks.size()):
		line(("%s%d. %s" % ["› " if i == level else "", i + 1, job.ranks[i]]), 14)
	line("Опыт • %d  |  Оплата • %d ₽" % [int(profile_045.get("xp", {}).get(id, 0)), Career.pay(p, id, game.latest.get("prices", {}))], 15)
	if job_id == id:
		if active.is_empty():
			line("Смена открыта" if Career.scheduled(int(game.latest.minutes)) else "Вне рабочего графика", 14)
			var place: String = job.steps[0][0]
			line("Будни • 08:00–18:00 · " + City.PLACES[place][0], 14)
			if Career.scheduled(int(game.latest.minutes)):
				if p.place == place: key(body, "Начать смену", career_send.bind("start"), "116c63")
				else: key(body, "К месту начала смены", send.bind(place), "315e97")
		else:
			var step: int = int(active.get("step", 0))
			if step >= 0 and step < job.steps.size():
				var goal: Array = job.steps[step]
				var place: String = str(goal[0])
				line("Задание %d/%d · %s" % [step + 1, job.steps.size(), City.PLACES[place][0]])
				if p.place == place:
					key(body, str(goal[1]), career_send.bind("task:%d" % step), "116c63")
				else: key(body, "Маршрут • " + City.PLACES[place][0], send.bind(place), "315e97")
			if not active.get("break_used", false): key(body, "Перерыв • 5 минут", career_send.bind("break"))
			key(body, "Завершить досрочно", career_cancel_confirm.bind(id))
		key(body, "Уволиться", career_quit_confirm.bind(id))
	elif job_id.is_empty():
		key(body, "Подать заявку", career_send.bind("hire:" + id), "116c63")
	if profile_045.get("certificates", {}).get(id, false):
		line("Сертификат получен", 14)
	elif course.is_empty():
		key(body, "Курс • 300 ₽ · 3 игровых часа", career_send.bind("study:" + id))
	elif str(course.get("job", "")) == id:
		key(body, "Завершить обучение", career_send.bind("graduate"))
	scroll_content()

func career_uniform_preview(id: String):
	if not Career.JOBS.has(id): return
	screen("Рабочая форма")
	back_to(career_screen.bind(id))
	line(Career.JOBS[id].name, 20)
	var viewport = game.fitting_room(body, Vector2i(264, 275))
	game.dress(viewport, game.me.look, game.me.get("style", []), game.CharacterAppearance.years(game.me, int(game.latest.minutes)), id)
	line("Комплект надевается только на смену. Личная одежда сохраняется.", 14)

func career_cancel_confirm(id: String):
	screen("Досрочное завершение")
	back_to(career_screen.bind(id))
	line("Отменить смену без оплаты и вернуть обычную одежду?")
	key(body, "Закончить смену", career_send.bind("cancel"), "974928")
	key(body, "Продолжить работу", career_screen.bind(id))

func career_quit_confirm(id: String):
	screen("Увольнение")
	back_to(career_screen.bind(id))
	line("Завершить работу у работодателя «%s»?" % Career.JOBS[id].employer)
	key(body, "Подтвердить увольнение", career_send.bind("quit"), "974928")
	key(body, "Остаться", career_screen.bind(id))

func career_history():
	screen("История работы")
	back_to(career_screen.bind(""))
	var history: Array = Career.profile(game.me).get("history", [])
	for i in range(mini(history.size(), 12)):
		var row = history[i]
		if row is Dictionary:
			var label: String = str(Career.JOBS.get(str(row.get("job", "")), {}).get("name", "Смена"))
			var amount: int = int(row.get("pay", row.get("amount", 0)))
			line("%s • %s%s" % [label, str(row.get("event", "")), (" • %+d ₽" % amount) if amount else ""], 15)
	scroll_content()

func career_cards(cards: VBoxContainer, query: String):
	for node in cards.get_children():
		cards.remove_child(node)
		node.queue_free()
	var filter: String = query.strip_edges().to_lower()
	for id in Career.JOBS:
		var job: Dictionary = Career.JOBS[id]
		if not filter.is_empty() and not (job.name + " " + job.employer).to_lower().contains(filter): continue
		key(cards, "%s • %d ₽\n%s" % [job.name, int(job.base), job.employer], career_screen.bind(str(id)), "244553")
	if cards.get_child_count() == 0:
		key(cards, "Нет подходящих вакансий", career_screen.bind("")).disabled = true

func work_detail(id):
	var job = Community.ORDERS[id]
	var p = game.me
	screen(job[0])
	back_to(hub.bind(7))
	line(job[5], 18)
	line(City.PLACES[job[1]][0] + " → " + City.PLACES[job[2]][0], 15)
	line("Оплата • %d ₽" % job[3])
	line("Расход энергии • %d" % job[4])
	work_status = line("Автоматический маршрут", 14)
	if p.shift: work_status.text = "Завершите смену в кафе"
	elif not p.has("contract") and p.energy < job[4]:
		key(body, "Отдохнуть бесплатно", work_rest)
	else:
		key(body, "Продолжить" if p.has("contract") else "Взять заказ", work_route.bind(id), "107864")

func work_ready():
	if game.moving() or not game.queue.is_empty() or social_seq >= 0:
		work_status.text = "Дождитесь конца действия"
		return false
	hide()
	return true

func work_rest():
	if not work_ready(): return
	game.command("square")
	game.command("bench")

func work_route(id):
	if not work_ready(): return
	var job = Community.ORDERS[id]
	var action = "community:order:" + str(id)
	if not game.me.has("contract"):
		game.command(job[1])
		game.command(action)
	game.command(job[2])
	game.command(action)

var rack = 0
var choice = 1
func boutique():
	screen("Магазин одежды")
	line("Наличные • %d ₽" % game.me.cash, 16)
	if social_result:
		line(social_result, 14)
		social_result = ""
	for k in range(4):
		var v = Fashion.slot(Fashion.code(game.me.style), k)
		var name_now = Fashion.ITEMS[k][v - 1] if v else "Базовый стиль"
		var b = key(body, Fashion.GROUPS[k] + " • " + name_now, open_rack.bind(k), "654478")
		b.add_theme_font_size_override("font_size", 14)
	key(body, "Готовые комплекты", clothes)
	key(body, "Изменить внешность", func():
		hide()
		game.wardrobe())

func open_rack(k):
	rack = k
	var v = Fashion.slot(Fashion.code(game.me.style), k)
	look_at_item(v if v else 1)

func look_at_item(v):
	choice = v
	screen(Fashion.GROUPS[rack])
	back_to(boutique)
	var p = game.me
	var current = Fashion.code(p.style)
	var model = Fashion.dressed(p.style, Fashion.change(current, rack, v))
	var preview = game.fitting_room(body, Vector2i(264, 197))
	game.dress(preview, p.look, model, game.CharacterAppearance.years(p, int(game.latest.minutes)))
	var row = HBoxContainer.new()
	body.add_child(row)
	for j in range(1, 4):
		var b = key(row, str(j) + ("  ✓" if Fashion.owned(p, rack, j) else ""), look_at_item.bind(j), Fashion.COLORS[rack][j - 1])
		b.add_theme_color_override("font_color", Color.BLACK if Color(Fashion.COLORS[rack][j - 1]).get_luminance() > 0.42 else Color.WHITE)
		b.disabled = j == v
	line(Fashion.ITEMS[rack][v - 1] if v else "Базовый стиль", 17)
	var owned = Fashion.owned(p, rack, v)
	var price = 0 if owned else Fashion.PRICE[rack][v - 1]
	var wearing = Fashion.slot(current, rack) == v
	var text = "Уже надето" if wearing else ("Надеть" if owned else "Купить и надеть • %d ₽" % price)
	if p.cash < price: text = "%d ₽ • Не хватает %d ₽" % [price, price - p.cash]
	key(body, text, wear_choice, "127563").disabled = wearing or p.cash < price
	if Fashion.slot(current, rack) and v: key(body, "Снять вещь", look_at_item.bind(0))

func wear_choice():
	if social_seq >= 0: return
	if game.moving() or not game.queue.is_empty():
		social_result = "Дождитесь конца маршрута"
		boutique()
		return
	social_target = -4
	social_seq = int(game.me.seq) + 1
	game.command("wear:%d%d" % [rack, choice])
