extends Window
const Market = preload("res://commercial_0461.gd")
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
	var tabs := OptionButton.new()
	tabs.custom_minimum_size.y = 42
	for caption in ["Все объекты", "Купить", "Арендовать", "Моя недвижимость", "Мои аренды"]: tabs.add_item(caption)
	base.add_child(tabs)
	tabs.item_selected.connect(func(index): filter_mode = index; rebuild())
	var filters := GridContainer.new()
	filters.columns = 2
	base.add_child(filters)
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
		rebuild())
	var scroll := ScrollContainer.new()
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

func clear(parent: Node) -> void:
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()

func estate() -> Dictionary:
	return game.latest.get("estate", {})

func rebuild() -> void:
	clear(list)
	clear(detail)
	var now := int(game.latest.get("minutes", 480))
	var id := int(game.me.get("id", -1))
	var ids: Array[int] = []
	for key in Market.UNITS:
		var row: Array = Market.UNITS[key]
		var rec := Market.record(estate(), key)
		var lease := Market.active_lease(rec, now)
		var mine := int(rec.get("owner", -1)) == id
		var vacant := not rec.has("owner")
		var buyable := not mine and lease.is_empty() and (vacant or rec.has("sale_asking"))
		var rentable: bool = not mine and lease.is_empty() and not rec.has("sale_asking") and (vacant or rec.get("rent_listed", false))
		if filter_mode == 1 and not buyable: continue
		if filter_mode == 2 and not rentable: continue
		if filter_mode == 3 and not mine: continue
		if filter_mode == 4 and int(lease.get("tenant", -1)) != id: continue
		if not title_search.is_empty() and not str(row.slice(0, 3)).to_lower().contains(title_search): continue
		if max_price > 0 and (int(row[6]) * Market.TERM if filter_mode == 2 else int(rec.get("sale_asking", row[5]))) > max_price: continue
		if int(row[4]) < min_area: continue
		ids.append(key)
	if selected not in ids: selected = ids[0] if not ids.is_empty() else -1
	for key in ids:
		var row: Array = Market.UNITS[key]
		var b := action(list, "%s · %d м²" % [row[0], row[4]], select_unit.bind(key))
		b.disabled = pending >= 0 or key == selected
		b.set_meta("commercial_unit", key)
	if selected < 0:
		add_line(detail, "Нет подходящих предложений")
		return
	var row: Array = Market.UNITS[selected]
	var rec := Market.record(estate(), selected)
	var lease := Market.active_lease(rec, now)
	var mine := int(rec.get("owner", -1)) == id
	var tenant := int(lease.get("tenant", -1)) == id
	var revision := int(rec.get("commercial_revision", 0))
	if revision != source_revision: confirmed = ""
	source_revision = revision
	add_line(detail, "%s • %s" % [row[1], row[2]], 18).add_theme_color_override("font_color", Color("8fe0ca"))
	var entrance := Market.may_visit(estate(), selected, id, now)
	var inside := entrance and int(game.me.get("commercial_inside", 0)) == selected
	if inside:
		var room = Room.new()
		detail.add_child(room)
		room.render_room(selected, int(rec.get("finish", 0)))
	else:
		add_preview(row, int(rec.get("finish", 0)))
	add_line(detail, "%s • %s" % [("В собственности" if mine else ("Ваша аренда" if tenant else ("Занято" if not lease.is_empty() else ("Частная собственность" if rec.has("owner") else "Городской объект")))), "Земля без постройки" if selected == 45 else Market.FINISH[int(rec.get("finish", 0))]])
	add_line(detail, "Цена %d ₽ • аренда %d ₽ / 7 игровых дней" % [int(rec.get("sale_asking", row[5])), int(row[6]) * Market.TERM])
	if not feedback.is_empty(): add_line(detail, feedback).add_theme_color_override("font_color", Color("ffd69c"))
	if pending >= 0: return
	if not confirmed.is_empty():
		add_line(detail, confirm_label + "?")
		action(detail, "Подтвердить", send.bind(confirmed))
		action(detail, "Отмена", func(): confirmed = ""; rebuild())
		return
	if inside:
		action(detail, "Выйти из помещения", request.bind("leave", "Выйти из помещения", -1))
		if selected == Market.COFFEE: action(detail, "Кофейная стойка", open_business)
	elif entrance:
		if game.me.get("place", "") == row[3] and selected != 45:
			action(detail, "Войти в помещение", request.bind("enter", "Войти в помещение", -1))
		else:
			action(detail, "Отправиться к объекту", request.bind("visit", "Отправиться к объекту", -1))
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
		if not rec.has("owner") or rec.has("sale_asking"):
			var buy_caption := "Купить • %d ₽" % int(rec.get("sale_asking", row[5]))
			action(detail, buy_caption, request.bind("buy", buy_caption, -1))
		if not rec.has("sale_asking") and (not rec.has("owner") or rec.get("rent_listed", false)):
			var rent_caption := "Арендовать • %d ₽ / 7 дн." % (int(row[6]) * Market.TERM)
			action(detail, rent_caption, request.bind("rent", rent_caption, -1))
	if selected != 45 and not rec.has("sale_asking") and Market.operator(estate(), selected, id, now):
		for i in Market.FINISH.size():
			if i == int(rec.get("finish", 0)): continue
			var title_text := "%s • %d ₽" % [Market.FINISH[i], Market.FINISH_PRICE[i]]
			action(detail, title_text, request.bind("finish", title_text, i))
	if selected == Market.COFFEE:
		add_line(detail, "Кофейной стойкой управляйте через «Работа → Кофейная стойка». Для других помещений отдельные бизнес-механики пока не открыты.")

func add_preview(row: Array, finish: int) -> void:
	# One cheap isometric preview, not a continuously rendered SubViewport.
	var visual := Control.new()
	visual.custom_minimum_size.y = 106
	detail.add_child(visual)
	visual.draw.connect(func():
		var center := Vector2(visual.size.x * 0.5, 51)
		var tint := Color(row[7])
		if finish == 1: tint = Color("af6154")
		elif finish == 2: tint = Color("be986e")
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-110, 12), center + Vector2(14, -26), center + Vector2(104, 3), center + Vector2(-18, 44)]), Color("243540"))
		if selected == 45: return
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-76, 13), center + Vector2(4, -11), center + Vector2(66, 10), center + Vector2(-16, 36)]), tint.darkened(0.23))
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-76, 13), center + Vector2(-76, -25), center + Vector2(4, -49), center + Vector2(4, -11)]), tint)
		visual.draw_colored_polygon(PackedVector2Array([center + Vector2(4, -49), center + Vector2(66, -28), center + Vector2(66, 10), center + Vector2(4, -11)]), tint.darkened(0.12))
		var opening := Color("9bcad8")
		for i in 3:
			var offset := Vector2(i * 24, -i * 7)
			visual.draw_colored_polygon(PackedVector2Array([center + offset + Vector2(-70, -17), center + offset + Vector2(-55, -22), center + offset + Vector2(-55, -5), center + offset + Vector2(-70, 0)]), opening)
		if selected == Market.COFFEE:
			visual.draw_colored_polygon(PackedVector2Array([center + Vector2(-35, 3), center + Vector2(13, -11), center + Vector2(28, -6), center + Vector2(-20, 9)]), Color("f2c480")))
	visual.queue_redraw()

func open_business() -> void:
	hide()
	game.open_mobile()
	game.mobile.business_screen()

func select_unit(key: int) -> void:
	selected = key
	feedback = ""
	confirmed = ""
	rebuild()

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
