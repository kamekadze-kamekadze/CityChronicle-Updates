extends Window
const Market = preload("res://commercial_0461.gd")
const Business = preload("res://business_045.gd")
const Room = preload("res://commercial_room_0461.gd")
var game
var list := VBoxContainer.new()
var detail := VBoxContainer.new()
var selected := Market.COFFEE
var filter_mode := 0
var title_search := ""
var max_price := 0
var min_area := 0
var pending := -1
var feedback := ""
var confirmed := ""
var confirm_label := ""
var source_revision := -1
var detail_mode := false
var scroll: ScrollContainer
var market_controls := VBoxContainer.new()
var list_offset := 0
var room_preview: SubViewportContainer
var room_key := Vector2i(-1, -1)

func launch(g) -> void:
	game = g
	title = "Недвижимость • коммерция"
	borderless = true
	exclusive = true
	game.ui.add_child(self)
	var safe_size := Vector2i(game.get_viewport().get_visible_rect().size) - Vector2i(18, 18)
	size = Vector2i(maxi(225, mini(safe_size.x, 565)), maxi(180, mini(safe_size.y, 600)))
	var panel := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("101d26")
	skin.set_corner_radius_all(16)
	skin.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", skin)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base := VBoxContainer.new()
	base.theme = game.menu.theme
	panel.add_child(base)
	var top := HBoxContainer.new()
	base.add_child(top)
	add_line(top, "Коммерческая недвижимость", 18)
	top.add_spacer(true)
	action(top, "Закрыть", hide)
	base.add_child(market_controls)
	var tabs := OptionButton.new()
	tabs.custom_minimum_size.y = 42
	for caption in ["Все объекты", "Купить", "Арендовать", "Мои помещения", "Мои коммерческие аренды"]: tabs.add_item(caption)
	market_controls.add_child(tabs)
	tabs.item_selected.connect(func(index):
		if pending >= 0: return
		filter_mode = index
		show_list(true))
	var filters := GridContainer.new()
	filters.columns = 2
	market_controls.add_child(filters)
	var search := LineEdit.new()
	search.placeholder_text = "Тип, название или адрес"
	search.max_length = 40
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filters.add_child(search)
	var budget := SpinBox.new()
	budget.min_value = 0
	budget.max_value = 1000000
	budget.step = 100
	budget.get_line_edit().placeholder_text = "Цена до"
	filters.add_child(budget)
	var area := SpinBox.new()
	area.max_value = 100
	area.get_line_edit().placeholder_text = "Площадь от"
	filters.add_child(area)
	action(filters, "Применить фильтры", func():
		title_search = search.text.strip_edges().to_lower()
		max_price = int(budget.value)
		min_area = int(area.value)
		show_list(true))
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	base.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	column.add_child(list)
	column.add_child(detail)
	visibility_changed.connect(func(): if not visible: queue_free())
	close_requested.connect(hide)
	set_process(false)
	rebuild()
	popup_centered(size)

func add_line(parent: Control, caption: String, size_px := 15) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size_px)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = caption
	parent.add_child(label)
	return label

func action(parent: Control, caption: String, handler: Callable) -> Button:
	var b: Button = game.button(parent, caption, handler)
	b.custom_minimum_size.y = 44
	b.add_theme_font_size_override("font_size", 15)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b

func clear(parent: Node, keep: Node = null) -> void:
	for node in parent.get_children():
		if node == keep: continue
		parent.remove_child(node)
		node.queue_free()

func estate() -> Dictionary:
	return game.latest.get("estate", {})

func rebuild() -> void:
	var keep_room := detail_mode and is_instance_valid(room_preview)
	if not keep_room:
		room_preview = null
		room_key = Vector2i(-1, -1)
	clear(detail, room_preview)
	market_controls.visible = not detail_mode
	list.visible = not detail_mode
	detail.visible = detail_mode
	var now := int(game.latest.get("minutes", 480))
	var id := int(game.me.get("id", -1))
	if not detail_mode:
		clear(list)
		var ids: Array[int] = []
		for key in Market.UNITS:
			var row: Array = Market.UNITS[key]
			var rec := Market.record(estate(), key)
			var lease := Market.active_lease(rec, now)
			var mine := int(rec.get("owner", -1)) == id
			var terms := Market.offer(rec, key, id, now)
			if filter_mode == 1 and not terms.buy: continue
			if filter_mode == 2 and not terms.rent: continue
			if filter_mode == 3 and not mine: continue
			if filter_mode == 4 and int(lease.get("tenant", -1)) != id: continue
			if not title_search.is_empty() and not str(row.slice(0, 3)).to_lower().contains(title_search): continue
			if max_price > 0 and (int(row[6]) * Market.TERM if filter_mode == 2 else int(rec.get("sale_asking", row[5]))) > max_price: continue
			if int(row[4]) < min_area: continue
			ids.append(key)
		if selected not in ids: selected = ids[0] if not ids.is_empty() else -1
		for key in ids:
			add_card(key, id, now)
		if ids.is_empty():
			var empty := ["Нет объектов по этим фильтрам. Сбросьте цену, площадь или поиск.",
				"Нет доступных покупок по этим условиям. Откройте «Все объекты», чтобы увидеть статус.",
				"Нет доступной аренды по этим условиям. Откройте «Все объекты», чтобы увидеть статус.",
				"У вас пока нет коммерческих помещений.",
				"У вас нет активной коммерческой аренды."]
			add_line(list, empty[filter_mode])
	if not detail_mode or not Market.UNITS.has(selected): return
	var row: Array = Market.UNITS[selected]
	var rec := Market.record(estate(), selected)
	var lease := Market.active_lease(rec, now)
	var mine := int(rec.get("owner", -1)) == id
	var tenant := int(lease.get("tenant", -1)) == id
	var revision := int(rec.get("commercial_revision", 0))
	if revision != source_revision: confirmed = ""
	source_revision = revision
	var terms := Market.offer(rec, selected, id, now)
	action(detail, "← К списку объектов", show_list).disabled = pending >= 0
	add_line(detail, "%s • %s" % [row[0], row[2]], 18).add_theme_color_override("font_color", Color("8fe0ca"))
	if pending < 0 and not confirmed.is_empty():
		add_line(detail, confirm_label)
		action(detail, "Подтвердить", send.bind(confirmed))
		action(detail, "Отмена", func(): confirmed = ""; rebuild())
	var entrance := Market.may_visit(estate(), selected, id, now)
	var inside := entrance and int(game.me.get("commercial_inside", 0)) == selected
	var preview_key := Vector2i(selected, int(rec.get("finish", 0)))
	if preview_key != room_key and is_instance_valid(room_preview):
		detail.remove_child(room_preview)
		room_preview.queue_free()
		room_preview = null
	room_key = preview_key
	if selected != 45:
		if not is_instance_valid(room_preview):
			room_preview = Room.new()
			detail.add_child(room_preview)
			room_preview.render_room(selected, preview_key.y)
		detail.move_child(room_preview, -1)
	else:
		add_preview(detail, selected, preview_key.y)
	add_line(detail, "%s • %d м² • %s" % [row[1], row[4], terms.status])
	add_line(detail, "Покупка %d ₽ • аренда %d ₽ / 7 игровых дней" % [terms.price, terms.fee])
	if not feedback.is_empty(): add_line(detail, feedback).add_theme_color_override("font_color", Color("ffd69c"))
	if pending >= 0 or not confirmed.is_empty(): return
	if inside:
		action(detail, "Выйти из помещения", request.bind("leave", "Выйти из помещения", -1))
	elif entrance:
		if game.me.get("place", "") == row[3] and selected != 45:
			action(detail, "Войти в помещение", request.bind("enter", "Войти в помещение", -1))
		else:
			action(detail, "Отправиться к объекту", request.bind("visit", "Отправиться к объекту", -1))
	if selected == Market.COFFEE:
		cafe_details(id, now, rec, lease)
	if tenant:
		var left := ceili((int(lease.until) - now) / 1440.0)
		add_line(detail, "Аренда оплачена • осталось %d дн." % left)
		action(detail, "Завершить аренду без возврата", request.bind("rent_end", "Завершить оплаченную аренду без возврата", -1))
	elif mine and not lease.is_empty():
		add_line(detail, "Объект сдан; досрочное выселение не предусмотрено")
	if mine and lease.is_empty():
		if rec.has("sale_asking"):
			action(detail, "Снять с продажи", request.bind("withdraw", "Снять с продажи", -1))
		else:
			action(detail, "Выставить • %d ₽" % floori(int(row[5]) * 0.8), request.bind("sale", "Выставить объект на продажу", -1))
			var listed := bool(rec.get("rent_listed", false))
			action(detail, "Снять с аренды" if listed else "Предложить к аренде", request.bind("rent_unlist" if listed else "rent_list", "Изменить статус аренды", -1))
		for visitor in rec.get("access", []):
			action(detail, "Отозвать доступ • игрок %d" % int(visitor), request.bind("revoke", "Отозвать гостевой доступ", int(visitor)))
		for peer in game.latest.get("players", []):
			if int(peer.id) == id or int(peer.id) in rec.get("access", []): continue
			action(detail, "Дать доступ • " + str(peer.name), request.bind("grant", "Разрешить посещение игроку " + str(peer.name), int(peer.id)))
	elif not mine and lease.is_empty():
		if terms.buy:
			var buy_caption := "Купить • %d ₽" % int(rec.get("sale_asking", row[5]))
			action(detail, buy_caption, request.bind("buy", buy_caption, -1))
		if terms.rent:
			var rent_caption := "Арендовать • %d ₽ / 7 дн." % (int(row[6]) * Market.TERM)
			action(detail, rent_caption, request.bind("rent", rent_caption, -1))
	if selected != 45 and not rec.has("sale_asking") and Market.operator(estate(), selected, id, now):
		for i in Market.FINISH.size():
			if i == int(rec.get("finish", 0)): continue
			var title_text := "%s • %d ₽" % [Market.FINISH[i], Market.FINISH_PRICE[i]]
			action(detail, title_text, request.bind("finish", title_text, i))

func add_card(unit: int, id: int, now: int) -> void:
	var row: Array = Market.UNITS[unit]
	var rec := Market.record(estate(), unit)
	var terms := Market.offer(rec, unit, id, now)
	var panel := PanelContainer.new()
	panel.set_meta("commercial_unit", unit)
	list.add_child(panel)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("192c38")
	skin.set_corner_radius_all(10)
	skin.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", skin)
	var card := VBoxContainer.new()
	panel.add_child(card)
	add_line(card, str(row[0]), 17)
	add_line(card, "%s • %d м² • %s" % [row[2], row[4], row[1]], 14)
	add_preview(card, unit, int(rec.get("finish", 0)), true)
	add_line(card, "Покупка %d ₽ • аренда %d ₽ / 7 дн." % [terms.price, terms.fee], 14)
	add_line(card, str(terms.status), 14)
	action(card, "Осмотреть", select_unit.bind(unit)).disabled = pending >= 0
	if terms.buy: action(card, "Купить", select_offer.bind(unit, "buy", "Купить за %d ₽" % terms.price, int(rec.get("commercial_revision", 0)))).disabled = pending >= 0
	if terms.rent: action(card, "Арендовать", select_offer.bind(unit, "rent", "Арендовать на 7 игровых дней за %d ₽" % terms.fee, int(rec.get("commercial_revision", 0)))).disabled = pending >= 0

func cafe_details(id: int, now: int, rec: Dictionary, lease: Dictionary) -> void:
	var entitled := Market.operator(estate(), Market.COFFEE, id, now)
	var book := Business.book(game.me)
	var linked: bool = book.get("commercial_unit", -1) == Market.COFFEE
	var active: bool = linked and Business.can_operate(game.me, estate(), now)
	var role := "Арендатор" if int(lease.get("tenant", -1)) == id else ("Собственник" if int(rec.get("owner", -1)) == id else "Нет права на помещение")
	add_line(detail, "Кофейная точка • " + role, 18)
	add_line(detail, "Открыта" if active else ("Закрыта • лицензия и запасы сохранены" if book.get("closed", false) else "Не открыта в этом помещении"))
	if not book.is_empty():
		add_line(detail, "Выручка %d ₽ • расходы %d ₽ • прибыль %+d ₽" % [book.income, book.expenses, book.income - book.expenses])
	if entitled and not active:
		var fee := Business.LICENSE if book.is_empty() else 0
		var offer_caption := "Открыть кофейную точку • %d ₽" % fee if fee > 0 else "Открыть кофейную точку • лицензия уже есть"
		var condition := "%s. Лицензия не возвращается; закупка партии стоит %d ₽" % [offer_caption, Business.STOCK_COST] if fee > 0 else offer_caption
		var opening := action(detail, offer_caption, ask_coffee.bind("open" if fee > 0 else "bind", condition))
		opening.disabled = game.me.get("cash", 0) < fee
		if opening.disabled: add_line(detail, "Недостаточно денег на лицензию")
	elif not entitled:
		add_line(detail, "Для открытия купите помещение или оформите действующую аренду.")
	if active:
		action(detail, "Управлять кофейной точкой", open_business)
	if linked and not book.get("closed", false):
		action(detail, "Закрыть кофейную точку", ask_coffee.bind("close", "Закрыть кофейную точку? Лицензия и запасы сохранятся."))

func ask_coffee(op: String, label: String) -> void:
	if pending >= 0: return
	confirmed = "business:" + op
	confirm_label = label
	rebuild()

func add_preview(parent: Control, unit: int, finish: int, compact := false) -> void:
	# Cheap schematic for list cards; the selected occupied room has one event-rendered 3D view.
	var row: Array = Market.UNITS[unit]
	var visual := Control.new()
	visual.custom_minimum_size.y = 68 if compact else 106
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(visual)
	visual.draw.connect(func():
		var scale := minf(0.65 if compact else 1.0, visual.size.x / 225.0)
		var center := Vector2.ZERO
		visual.draw_set_transform(visual.size * 0.5, 0.0, Vector2(scale, scale))
		var tint := Color(row[7])
		if finish == 1: tint = Color("af6154")
		elif finish == 2: tint = Color("be986e")
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-110, 12), center + Vector2(14, -26), center + Vector2(104, 3), center + Vector2(-18, 44)]), Color("243540"))
		if unit == 45: return
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-76, 13), center + Vector2(4, -11), center + Vector2(66, 10), center + Vector2(-16, 36)]), tint.darkened(0.23))
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-76, 13), center + Vector2(-76, -25), center + Vector2(4, -49), center + Vector2(4, -11)]), tint)
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(4, -49), center + Vector2(66, -28), center + Vector2(66, 10), center + Vector2(4, -11)]), tint.darkened(0.12))
		var opening := Color("9bcad8")
		for i in 3:
			var offset := Vector2(i * 24, -i * 7)
			visual.draw_colored_polygon(PackedVector2Array([center + offset + Vector2(-70, -17), center + offset + Vector2(-55, -22), center + offset + Vector2(-55, -5), center + offset + Vector2(-70, 0)]), opening)
		if unit == Market.COFFEE:
			visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-35, 3), center + Vector2(13, -11), center + Vector2(28, -6), center + Vector2(-20, 9)]), Color("f2c480")))
	visual.queue_redraw()

func open_business() -> void:
	hide()
	game.open_mobile()
	game.mobile.business_screen()

func show_list(reset := false) -> void:
	detail_mode = false
	confirmed = ""
	feedback = ""
	if reset: list_offset = 0
	rebuild()
	scroll.set_deferred("scroll_vertical", list_offset)

func select_offer(key: int, op: String, caption: String, revision: int) -> void:
	select_unit(key)
	if source_revision != revision:
		feedback = "Объявление изменилось. Проверьте новые условия ниже."
		rebuild()
		return
	request(op, caption, -1)

func select_unit(key: int) -> void:
	if not detail_mode: list_offset = scroll.scroll_vertical
	detail_mode = true
	selected = key
	feedback = ""
	confirmed = ""
	rebuild()
	scroll.set_deferred("scroll_vertical", 0)

func request(op: String, caption: String, argument: int) -> void:
	if pending >= 0: return
	var cmd := "commercial:%s:%d:%d" % [op, selected, source_revision]
	if argument >= 0: cmd += ":%d" % argument
	if op in ["visit", "enter", "leave"]: send(cmd); return
	confirmed = cmd
	confirm_label = caption
	rebuild()

func send(cmd: String) -> void:
	if pending >= 0 or game.moving() or not game.queue.is_empty():
		feedback = "Сначала дождитесь текущего действия"
		rebuild()
		return
	confirmed = ""
	pending = int(game.me.seq) + 1
	game.command(cmd)
	if cmd.begins_with("commercial:visit:"):
		hide()
		return
	set_process(true)
	rebuild()

func _process(_dt: float) -> void:
	if pending < 0: return
	if int(game.me.seq) < pending and int(game.latest.get("rejected_seq", -1)) != pending: return
	feedback = str(game.me.get("msg", ""))
	pending = -1
	set_process(false)
	rebuild()
