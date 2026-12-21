extends Window
const Housing = preload("res://housing.gd")
const Flat = preload("res://flat_view.gd")
var g
var n = 1
const Market = Housing.Market
var courtyard = false
var sample := ""
var original := false
var angle = 0

const HousePreview = preload("res://house_preview_0462.gd")
const HouseShell = preload("res://cottage_shell_046.gd")
var house_preview: SubViewportContainer
var property_scroll: ScrollContainer
var property_strip: VBoxContainer
var staircase_footer: VBoxContainer
var finish_actions: HFlowContainer
var finish_title: Label
var compare_button: Button
var cancel_button: Button
var apply_button: Button
var finish_cards: Dictionary = {}
var finish_icons: Dictionary = {}

func inspect_part(part):
	var rec: Dictionary = g.latest.get("estate", {}).get(str(n), {})
	if not courtyard or awaiting >= 0 or not Market.PRICES.has(part) or not Market.available_extra(rec, part): return
	sample = "" if rec.get("extras", {}).has(part) else part
	original = false
	sync_finishes()

func compare():
	if sample.is_empty(): return
	original = not original
	sync_finishes()

func cancel_sample() -> void:
	sample = ""
	original = false
	sync_finishes()

func rotate_plot():
	angle = (angle + 1) % 4
	if is_instance_valid(house_preview): house_preview.view_angle(angle)

var awaiting = -1
var lease_label
var last_stamp = ""
var body = VBoxContainer.new()
var active = false
var preview
var details
var controls
var portfolio = false
var feedback = ""
var property_filter: OptionButton
var property_list: VBoxContainer
var status_filter := 0
var sale_kind := 0
var sale_address := -1
var sale_budget := 0
var sale_min_area := 0

func launch(game, room = 0, inside = false):
	g = game
	active = room < 30 and inside and not game.latest.get("estate", {}).get(str(int(room)), {}).has("tiles")
	n = int(room) if room else maxi(1, int(g.me.room))
	borderless = true
	exclusive = true
	var screen := Vector2i(g.get_viewport().get_visible_rect().size)
	size = Vector2i(clampi(screen.x - 20, 240, 1010), clampi(screen.y - 20, 240, 550))
	g.ui.add_child(self)
	var panel = PanelContainer.new()
	var skin = StyleBoxFlat.new()
	skin.bg_color = Color("101d26")
	skin.set_corner_radius_all(19)
	skin.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", skin)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var split := VBoxContainer.new()
	panel.add_child(split)
	property_strip = VBoxContainer.new()
	split.add_child(property_strip)
	property_strip.hide()
	property_scroll = ScrollContainer.new()
	property_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(property_scroll)
	property_scroll.add_child(body)
	# The real catalog is below the preview; pointer scroll never moves the camera.
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.theme = g.menu.theme
	staircase_footer = VBoxContainer.new()
	staircase_footer.name = "FixedStaircaseFooter"
	staircase_footer.theme = g.menu.theme
	split.add_child(staircase_footer)
	body.add_theme_constant_override("separation", 8)
	close_requested.connect(hide)
	visibility_changed.connect( func():
		if not visible: queue_free())
	refresh()
	popup_centered(size)

func setup_property_strip() -> void:
	if is_instance_valid(house_preview): return
	house_preview = HousePreview.new()
	house_preview.name = "PersistentHousePreview"
	property_strip.add_child(house_preview)
	var preview_height := clampi(int(size.y * 0.35), 85, 198)
	house_preview.custom_minimum_size = Vector2(0, preview_height)
	finish_title = label(property_strip, "", 15)
	finish_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	finish_actions = HFlowContainer.new()
	finish_actions.add_theme_constant_override("h_separation", 6)
	property_strip.add_child(finish_actions)
	btn(finish_actions, "‹ К дому", garden_page.bind(false))
	btn(finish_actions, "Ракурс", rotate_plot)
	compare_button = btn(finish_actions, "До", compare)
	compare_button.name = "CompareFacade"
	cancel_button = btn(finish_actions, "Отменить", cancel_sample)
	cancel_button.name = "CancelFacadeDraft"
	apply_button = btn(finish_actions, "Применить", apply_finish)
	apply_button.name = "ApplyFacadeDraft"

func show_property_strip() -> void:
	var supported := n >= 30 and n < 34 and not stairs
	property_strip.visible = supported
	if not supported: return
	setup_property_strip()
	var rec: Dictionary = g.latest.get("estate", {}).get(str(n), {})
	if not rec.has("tiles") or not mine(n) or rec.has("lease") or rec.get("listed", false) or rec.has("sale_asking"):
		courtyard = false
		sample = ""
		original = false
	if rec.get("extras", {}).has(sample): sample = ""
	finish_title.visible = courtyard and size.y >= 295
	finish_actions.visible = courtyard
	sync_finishes()

func apply_finish() -> void:
	if courtyard and not original and not sample.is_empty() and awaiting < 0: ask(sample)

func sync_finishes() -> void:
	if not is_instance_valid(house_preview) or n < 30 or n >= 34: return
	var rec: Dictionary = g.latest.get("estate", {}).get(str(n), {})
	house_preview.show_house(g, n - 30, rec, sample if courtyard and not original else "")
	if not courtyard: return
	finish_title.text = "Двор и крыша • Потяните для вращения, сведите пальцы для масштаба"
	if not sample.is_empty():
		finish_title.text = ("Сейчас • " if original else "Предпросмотр • ") + ("%s • %d ₽" % [Market.LABELS[sample], Market.PRICES[sample]])
	compare_button.text = "После" if original else "До"
	var idle := sample.is_empty() or awaiting >= 0
	compare_button.disabled = idle
	cancel_button.disabled = idle
	apply_button.disabled = idle or original
	var extras: Dictionary = rec.get("extras", {})
	for key in finish_cards:
		var card: Button = finish_cards[key]
		var chosen: bool = key == sample and not original
		card.text = str(Market.LABELS[key]) + ("
Установлено" if extras.has(key) else "
%d ₽" % Market.PRICES[key])
		card.set_pressed_no_signal(chosen)
		card.disabled = awaiting >= 0 or (extras.has(key) and sample.is_empty())

func finish_icon(key: String) -> Texture2D:
	if finish_icons.has(key): return finish_icons[key]
	var tex: Texture2D
	if key in Market.FACADES:
		tex = HouseShell.facade_material(key, "ffffff").albedo_texture
	else:
		var outline: String = {"roof": "3,30 25,13 47,30 42,34 25,23 8,34",
			"roof_shed": "3,30 45,14 47,22 5,38", "fence": "4,21 12,16 12,33 23,33 23,20 30,16 30,33 41,33 41,20 46,16 46,39 4,39",
			"garage": "4,37 4,20 25,12 46,20 46,37", "garden": "7,37 13,26 9,26 19,12 29,26 25,26 31,37", "patio": "4,35 4,24 46,24 46,35"}.get(key, "6,20 44,20 44,36 6,36")
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="50" height="50"><rect x="0" y="0" width="50" height="50" rx="8" fill="#314853"/><polygon points="%s" fill="#a4d3c3"/></svg>' % outline)
		tex = ImageTexture.create_from_image(image)
	finish_icons[key] = tex
	return tex

func draw_finishes() -> void:
	theme = g.menu.theme
	var row := HFlowContainer.new()
	body.add_child(row)
	label(row, Housing.address(n - 21) + "   •   Отделка", 18)
	btn(row, "Закрыть", hide)
	if not feedback.is_empty(): label(body, feedback.left(68), 15)
	var rec: Dictionary = g.latest.get("estate", {}).get(str(n), {})
	for group in [["Фасады и цвета", Market.FACADES], ["Крыши", Market.ROOFS], ["Двор", ["fence", "garage", "garden", "patio"]]]:
		var heading = label(body, group[0], 18)
		heading.modulate = Color("8fe0ca")
		for key in group[1]:
			if not Market.available_extra(rec, key): continue
			var card: Button = btn(body, "", inspect_part.bind(key))
			card.custom_minimum_size = Vector2(0, 62)
			card.alignment = HORIZONTAL_ALIGNMENT_LEFT
			card.icon = finish_icon(key)
			card.toggle_mode = true
			card.set_meta("finish_id", key)
			finish_cards[key] = card
	sync_finishes()

func label(parent, txt, fs = 18):
	var l = Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	parent.add_child(l)
	return l

func btn(parent, txt, fn):
	var b = g.button(parent, txt, fn)
	b.add_theme_font_size_override("font_size", 17)
	return b

func refresh():
	upper_editing = false
	plot_active = false
	last_stamp = ""
	lease_label = null
	finish_cards.clear()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	show_property_strip()
	property_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if courtyard else ScrollContainer.SCROLL_MODE_AUTO
	if courtyard:
		draw_finishes()
		return
	var head = HBoxContainer.new()
	body.add_child(head)
	var heading = label(head, "Моя квартира" if active else "Недвижимость", 24)
	heading.add_theme_color_override("font_color", Color("8fe0ca"))
	head.add_spacer(false)
	label(head, "%d ₽" % g.me.cash).add_theme_color_override("font_color", Color("ffd69c"))
	if not stairs:
		if n < 30: btn(head, "Подъезд", show_stairs)
		if not active: btn(head, "Частные дома", choose.bind(30))
		if active:
			btn(head, "Быт", switch_to.bind(0))
			btn(head, "Магазин", switch_to.bind(1))
			btn(head, "Ремонт", switch_to.bind(2))
	if not active and not stairs: btn(head, "Все дома" if portfolio else "Мои объекты", toggle)
	btn(head, "Закрыть", hide)
	if not active and not stairs:
		# Keep the link outside the crowded desktop-width header on Android.
		var commerce: Button = btn(body, "Коммерция • купить или арендовать", open_commercial)
		commerce.custom_minimum_size.y = 48
		commerce.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var main = HBoxContainer.new()
	body.add_child(main)
	main.add_theme_constant_override("separation", 10)
	if stairs:
		draw_stairs(main)
		return
	if not active:
		var side = VBoxContainer.new()
		main.add_child(side)
		if portfolio:
			status_filter = 2
		property_filter = OptionButton.new()
		for caption in ["По адресам", "Можно арендовать", "Мои объекты", "Можно купить"]: property_filter.add_item(caption)
		property_filter.custom_minimum_size = Vector2(190, 46)
		side.add_child(property_filter)
		property_filter.select(status_filter)
		property_filter.item_selected.connect(filter_properties)
		if status_filter == 0:
			var list = OptionButton.new()
			list.custom_minimum_size = Vector2(190, 46)
			list.add_theme_font_size_override("font_size", 16)
			side.add_child(list)
			for b in range(13): list.add_item(Housing.address(b), b)
			list.select(Housing.building(n))
			list.item_selected.connect(select_house)
		if status_filter == 3: sale_filters(side)
		var scroll = ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(195, 207)
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		side.add_child(scroll)
		property_list = VBoxContainer.new()
		property_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(property_list)
		var pool = (range(30, 34) if n >= 30 else g.units(Housing.building(n))) if status_filter == 0 else range(1, 34)
		for num in pool:
			if status_filter == 1 and not property_available(num): continue
			if status_filter == 2 and not (mine(num) or g.me.room == num): continue
			var title = Housing.unit(num) if num >= 30 else "Этаж %d" % Housing.floor_no(num)
			if status_filter != 0 and num < 30:
				title += " • " + Housing.address(Housing.building(num))
			var record = g.latest.get("estate", {}).get(str(num), {})
			if status_filter == 3 and not sale_matches(num, record): continue
			var subtitle = ""
			if num < 30:
				var area = record.tiles.count("1") if record.has("tiles") else g.latest.prices.estate.areas[Housing.kind(num)]
				subtitle = "%d м²" % area
			if status_filter == 1:
				var rate = Market.rent(record, Housing.fee(num, g.latest.prices)) if num >= 30 else Housing.fee(num, g.latest.prices)
				subtitle += (" • " if not subtitle.is_empty() else "") + "%d ₽" % rate
			elif status_filter == 3:
				if num < 30 and not record.has("tiles"): subtitle = "от 1 м²"
				if num >= 30:
					var area := sale_area(num, record)
					if area > 0: subtitle = "%d м²" % area
				subtitle += (" • " if not subtitle.is_empty() else "") + "%d ₽" % offer_price(num, record)
			elif status_filter == 2:
				subtitle += (" • " if not subtitle.is_empty() else "") + ("Живёте здесь" if g.me.room == num else "Ваш объект")
			var card = btn(property_list, title + ("\n" + subtitle if not subtitle.is_empty() else ""), choose.bind(num))
			card.custom_minimum_size = Vector2(180, 56)
			card.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			card.disabled = num == n
			card.set_meta("property_unit", num)
		if property_list.get_child_count() == 0:
			scroll.hide()
			var empty = label(side, ["Нет объектов", "Нет доступной аренды", "У вас пока нет объектов", "Нет подходящих предложений"][status_filter], 16)
			empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn(side, "К участку" if n >= 30 else "К подъезду", visit)
		btn(side, "Ипотека: расчёт", open_mortgage)
	var center = VBoxContainer.new()
	main.add_child(center)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kind = Housing.kind(n)
	var rec = g.latest.get("estate", {}).get(str(n), {})
	if n >= 30:
		draw_property(main, center, rec)
		return
	label(center, Housing.unit(n) + "   •   " + ("Свободный план" if rec.has("tiles") else "Аренда • " + Housing.TYPES[kind]), 18)
	preview = Flat.new()
	center.add_child(preview)
	preview.setup(g, n, g.me.finish if g.me.room == n else rec.get("finish", Housing.building(n) % 4), active)
	if not active:
		preview.custom_minimum_size = Vector2(clampi(size.x - 465, 280, 530), 250 if rec.has("lease") or rec.get("income", 0) else 299)
	if active:
		live_ui(main, center)
		return
	var state = "Свободна"
	if mine(n): state = "Ваша • сдаётся" if rec.listed else "Ваша собственность"
	elif not rec.is_empty(): state = "Сдаётся владельцем" if rec.listed else "Частная собственность"
	if rec.has("lease"): state = "Аренда жителю"
	elif g.latest.occupied.has(float(n)): state = "Вы живёте здесь" if g.me.room == n else ("Сдана жильцу" if mine(n) else "Занята")
	label(center, "%d м²    •    %s" % [rec.tiles.count("1") if rec.has("tiles") else g.latest.prices.estate.areas[kind], state])
	label(center, "1 000 ₽/м² при покупке • Аренда %d ₽" % [Housing.fee(n, g.latest.prices)], 16)
	if rec.has("lease") or rec.get("income", 0): lease_info(center, rec)
	controls = VBoxContainer.new()
	main.add_child(controls)
	controls.custom_minimum_size.x = 194
	label(controls, "Квартира №%d" % n)
	if rec.has("sale_asking"):
		sale_buttons(controls, rec)
		return
	var busy = g.latest.occupied.has(float(n))
	if rec.has("lease"):
		if mine(n): btn(controls, "Завершить аренду", ask.bind("stop"))
		return
	if g.me.room == n:
		btn(controls, "Домой", visit)
		if g.me.place == "home" and not rec.has("tiles"): btn(controls, "Комнаты", inside_view)
		btn(controls, "Освободить", ask.bind("leave"))
	elif not busy:
		if mine(n):
			btn(controls, "Заселиться", ask.bind("move"))
			btn(controls, "Снять объявление" if rec.listed else "Сдать игроку", ask.bind("unlist" if rec.listed else "list"))
			if not rec.listed: btn(controls, "Сдать жителю", ask.bind("npc"))
			btn(controls, "Городу • %d ₽" % sale_price(rec), ask.bind("sell"))
			if not rec.listed: btn(controls, "Выставить на продажу", ask.bind("offer_sale"))
		elif rec.is_empty() or rec.listed: btn(controls, "Снять", ask.bind("rent"))
	if rec.is_empty() and ( not busy or g.me.room == n): btn(controls, "Выбрать площадь", plot)
	if mine(n) and rec.has("tiles") and ( not busy or g.me.room == n): btn(controls, "Расширить", plot)
	if not feedback.is_empty(): label(body, feedback.left(55), 15)

func offer_price(num: int, record: Dictionary) -> int:
	if record.has("sale_asking"): return int(record.sale_asking)
	if record.is_empty(): return Market.LAND if num >= 30 else Lots.UNIT
	return 0

func sale_area(num: int, record: Dictionary) -> int:
	if record.has("tiles"): return area_of(record)
	return 0 if num >= 30 else 1

func sale_matches(num: int, record: Dictionary) -> bool:
	var price := offer_price(num, record)
	var kind := 1 if num < 30 else (2 if record.has("tiles") else 3)
	return price > 0 and not mine(num) and not g.latest.occupied.has(float(num)) and (
		(sale_kind == 0 or sale_kind == kind) and (sale_address < 0 or sale_address == Housing.building(num))
		and (sale_budget <= 0 or price <= sale_budget) and sale_area(num, record) >= sale_min_area
	)

func sale_filters(parent: Control):
	var kinds := OptionButton.new()
	for text in ["Все типы", "Квартиры", "Частные дома", "Земля"]: kinds.add_item(text)
	parent.add_child(kinds)
	kinds.select(sale_kind)
	var addresses := OptionButton.new()
	addresses.add_item("Все адреса")
	for b in range(13): addresses.add_item(Housing.address(b))
	parent.add_child(addresses)
	addresses.select(sale_address + 1)
	var budget := SpinBox.new()
	budget.max_value = 1000000
	budget.step = 100
	budget.value = sale_budget
	budget.suffix = "₽ макс."
	budget.tooltip_text = "0 — без ограничения цены"
	parent.add_child(budget)
	var area := SpinBox.new()
	area.max_value = 300
	area.value = sale_min_area
	area.suffix = "м² мин."
	area.tooltip_text = "Площадь участка не равна доступной площади текущего дома"
	parent.add_child(area)
	btn(parent, "Применить", func():
		sale_kind = kinds.selected
		sale_address = addresses.selected - 1
		sale_budget = int(budget.value)
		sale_min_area = int(area.value)
		refresh())

func sale_buttons(parent: Control, record: Dictionary):
	var price: int = int(record.sale_asking)
	if not feedback.is_empty():
		var note = label(parent, feedback, 14)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = 152
	if mine(n):
		label(parent, "На продаже • %d ₽" % price, 15)
		btn(parent, "Снять с продажи", ask.bind("withdraw_sale"))
	else:
		btn(parent, "Купить • %d ₽" % price, ask.bind("buy_offer"))

func property_available(num):
	var rec = g.latest.get("estate", {}).get(str(num), {})
	if rec.has("lease") or mine(num) or g.me.room == num or g.latest.occupied.has(float(num)): return false
	return (num < 30 and rec.is_empty()) or rec.get("listed", false)

func filter_properties(filter):
	status_filter = clampi(filter, 0, 3)
	portfolio = status_filter == 2
	refresh()

func mine(num):
	return g.latest.get("estate", {}).get(str(num), {}).get("owner", -1) == g.me.id

func select_house(b):
	choose(g.units(b)[0])

func choose(num):
	if awaiting >= 0: return
	courtyard = false
	sample = ""
	original = false
	if n != num: angle = 0
	n = num
	feedback = ""
	refresh()

func toggle():
	portfolio = not portfolio
	status_filter = 2 if portfolio else 0
	if portfolio:
		for i in range(1, 34):
			if mine(i) or g.me.room == i:
				n = i
				break
	refresh()

func visit():
	hide()
	g.go_building(Housing.building(n))

func open_commercial():
	hide()
	preload("res://commercial_view_0461.gd").new().launch(g)

func inside_view():
	hide()
	g.real_estate(n, true)

const I = preload("res://interior.gd")
var tab = 0
var room_index = 0
var item = ""
var candidate = []
var valid = false
var wait_seq = -1
var pending_action = ""
var stairs = false
var chosen_floor = 1
var stair_view
var floor_btn
var side_list
var place_btn
var scroller

func show_stairs():
	if active and busy(): return
	item = ""
	stairs = not stairs
	chosen_floor = Housing.floor_no(n) if active else 1
	refresh()

func draw_stairs(main):
	stair_view = preload("res://stairs.gd").new()
	stair_view.custom_minimum_size = Vector2(500, 380)
	stair_view.floors = g.units(Housing.building(n)).size()
	stair_view.level = chosen_floor
	stair_view.target = chosen_floor
	main.add_child(stair_view)
	var right = VBoxContainer.new()
	main.add_child(right)
	label(right, Housing.address(Housing.building(n)) + "  •  Подъезд", 22)
	label(right, "Выберите этаж", 16)
	var floors = GridContainer.new()
	floors.columns = 2
	right.add_child(floors)
	for num in g.units(Housing.building(n)):
		btn(floors, "Этаж %d" % Housing.floor_no(num), climb.bind(Housing.floor_no(num)))
	floor_btn = btn(right, "", open_landing)
	stair_view.reached.connect(on_landing)
	on_landing(chosen_floor)
	btn(right, "Вернуться", show_stairs)

func climb(f):
	stair_view.target = f
	floor_btn.disabled = true
	floor_btn.text = "Идём по лестнице…"
	if stair_view.level == f: on_landing(f)

func on_landing(f):
	chosen_floor = f
	var num = g.units(Housing.building(n))[f - 1]
	floor_btn.disabled = false
	floor_btn.text = ("Войти домой" if g.me.room == num else "Осмотреть квартиру") + " • №%d" % num

func open_landing():
	n = g.units(Housing.building(n))[chosen_floor - 1]
	stairs = false
	if g.me.room == n and g.me.place != "home":
		visit()
		return
	active = g.me.room == n and not g.latest.estate.get(str(n), {}).has("tiles")
	room_index = 0
	tab = 0
	item = ""
	portfolio = false
	refresh()

func clear_list():
	for c in side_list.get_children():
		side_list.remove_child(c)
		c.queue_free()
	scroller.scroll_vertical = 0

func option(text, fn):
	var b = btn(side_list, text, fn)
	b.custom_minimum_size = Vector2(247, 45)
	b.add_theme_font_size_override("font_size", 15)
	return b

func live_ui(main, center):
	preview.custom_minimum_size = Vector2(674, 314)
	var row = HBoxContainer.new()
	center.add_child(row)
	for i in range(preview.rooms.size()): btn(row, preview.rooms[i], change_room.bind(i))
	details = label(center, feedback if feedback != "" else "Коснитесь комнаты или предмета", 16)
	preview.arrived.connect(arrived)
	preview.used.connect(submit_task)
	preview.placed.connect(at_point)
	preview.picked_item.connect(select_item)
	scroller = ScrollContainer.new()
	main.add_child(scroller)
	scroller.custom_minimum_size = Vector2(282, 417)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_list = VBoxContainer.new()
	scroller.add_child(side_list)
	show_tools()

func change_room(i):
	if busy() or item != "": return
	feedback = ""
	preview.visit(i)
	details.text = "Идём • " + preview.rooms[i]

func arrived(i):
	room_index = i
	tab = 0
	details.text = preview.rooms[i] + "   •   Выберите действие"
	show_tools()

func busy():
	return wait_seq >= 0 or not pending_action.is_empty() or g.moving() or not g.queue.is_empty()

func switch_to(i):
	if busy(): return
	item = ""
	tab = i
	feedback = ""
	refresh()

func show_tools():
	clear_list()
	if tab == 0:
		label(side_list, preview.rooms[room_index], 20)
		for key in I.tasks(n, room_index):
			var title = I.EXTRA.get(key, I.Life.VERBS.get(key, key))
			if key in ["cook", "soup"]: title += "  %d ₽" % g.latest.prices[key]
			option(title, task.bind(key, ""))
	elif tab == 1:
		label(side_list, "Мебель и техника", 18)
		var bag = g.me.get("furniture", {})
		var placed = I.locations(g.me)
		for key in I.ITEMS:
			var state = (" • дома" if preview.layout.has(key) else (" • в другой квартире" if placed.has(key) else " • склад")) if bag.has(key) else "   %d ₽" % I.ITEMS[key][1]
			option(I.ITEMS[key][0] + state, select_item.bind(key))
		for key in I.BASE:
			if preview.layout.has(key): option(I.BASE[key] + " • перенос", select_item.bind(key))
	elif tab == 2:
		label(side_list, "Стены и пол • бесплатно", 17)
		for i in range(4):
			option(Housing.FINISH[i] + (" ✓" if i == g.me.finish else ""), send.bind("finish:" + str(i)))
		label(side_list, "Сейчас • " + Housing.FINISH[int(g.me.finish)], 16)

func select_item(k):
	if busy(): return
	item = k
	preview.path.clear()
	preview.editing = k
	preview.actor.hide()
	clear_list()
	var owned = g.me.get("furniture", {}).has(k)
	var name_text = I.name_of(k)
	label(side_list, name_text, 18)
	if k in ["bed", "sofa", "desk"]:
		var choices = {"bed": ["rest", "make"], "sofa": ["nap", "watch"], "desk": ["study", "read"]}
		for key in choices[k]:
			option(I.EXTRA.get(key, I.Life.VERBS.get(key, key)), base_task.bind(k, key))
	if preview.layout.has(k) and I.ITEMS.has(I.base(k)):
		option("Выключить свет" if I.base(k) == "lamp" and g.me.get("light", false) else I.ITEMS[I.base(k)][2], task.bind(k, k))
		option("На склад", send.bind(code("store", k)))
	var buy = not owned and I.ITEMS.has(k)
	option("Повернуть на 90°", rotate_piece)
	place_btn = option("Купить за %d ₽" % I.ITEMS[k][1] if buy else "Поставить", commit)
	option("Отмена", switch_to.bind(1))
	candidate = preview.layout.get(k, [1.5, 2.25, 0]).duplicate()
	at_point(Vector2(candidate[0], candidate[1]))

func rotate_piece():
	candidate[2] = (int(candidate[2]) + 1) % 4
	at_point(Vector2(candidate[0], candidate[1]))

func at_point(point):
	if item == "" or busy(): return
	candidate[0] = point.x
	candidate[1] = point.y
	var reason = I.valid(n, preview.layout, item, candidate, preview.plan)
	valid = reason == ""
	preview.ghost(item, candidate, valid)
	details.text = "Коснитесь пола или перетащите мебель • зелёный — можно ставить" if valid else reason + " • выберите другую точку"
	place_btn.disabled = not valid

func code(op, key):
	return "flat:%d:%d:%s:%s" % [n, room_index, op, key]

func commit():
	if not valid or busy(): return
	var op = "buy" if I.ITEMS.has(item) and not g.me.get("furniture", {}).has(item) else "place"
	var cmd = code(op, item) + ":%d:%d:%d" % [roundi(candidate[0] * 4), roundi(candidate[1] * 4), candidate[2]]
	if op == "buy": preload("res://purchase.gd").ask(self, g, I.name_of(item), I.price(item), send.bind(cmd))
	else: send(cmd)

func base_task(k, key):
	if busy(): return
	room_index = {"bed": mini(1, Housing.kind(n)), "sofa": 2, "desk": 3}[k]
	preview.editing = ""
	preview.actor.show()
	preview.ghost(k, preview.layout[k], true)
	task(key, "")

func task(key, k):
	if busy(): return
	if k != "":
		preview.editing = ""
		preview.actor.show()
		preview.ghost(k, preview.layout[k], true)
	if not preview.perform(room_index, key, k):
		details.text = "Нет прохода к предмету"
		return
	pending_action = code("use" if k != "" else "do", key)
	details.text = "Выполняется • " + (I.ITEMS[I.base(k)][2] if k != "" else I.EXTRA.get(key, I.Life.VERBS.get(key, key)))
	clear_list()

var task_ready = false

func submit_task():
	task_ready = not pending_action.is_empty()
	flush_task()

func flush_task():
	if not task_ready or wait_seq >= 0 or not g.queue.is_empty() or g.moving(): return
	task_ready = false
	var cmd = pending_action
	pending_action = ""
	send(cmd)

func send(cmd):
	if busy(): return
	wait_seq = int(g.me.seq) + 1
	g.command(cmd)

func _process(_dt):
	if awaiting >= 0 and (g.me.get("seq", -1) >= awaiting or g.latest.get("rejected_seq") == awaiting):
		awaiting = -1
		feedback = g.me.msg
		refresh()
	if visible and not active and not stairs and not plot_active and not upper_editing:
		var rec = g.latest.get("estate", {}).get(str(n), {})
		var stamp = str([rec, g.latest.occupied.has(float(n)), int(g.latest.minutes / 1440)])
		if last_stamp != "" and stamp != last_stamp:
			last_stamp = stamp
			refresh()
		elif is_instance_valid(lease_label) and rec.has("lease"): lease_label.text = lease_text(rec)
		last_stamp = stamp
	if not active or not visible: return
	if g.me.is_empty() or g.me.room != n or g.me.place != "home":
		hide()
		return
	if task_ready: flush_task()
	if wait_seq >= 0 and g.me.seq >= wait_seq:
		wait_seq = -1
		feedback = g.me.msg
		item = ""
		refresh()

func ask(op):
	if op == "buy":
		plot()
		return
	if awaiting >= 0 or g.moving() or not g.queue.is_empty():
		feedback = "Сначала дождитесь завершения действий."
		refresh()
		return
	var price = g.latest.prices
	var wording = {"leave": "Освободить квартиру? Оплата аренды не возвращается.", "move": "Заселиться бесплатно?", "rent": "Снять за %d ₽? Разовая оплата." % Housing.fee(n, price), "sell": "Продать городу за %d ₽?" % Housing.resale(n, price), "list": "Сдать другому игроку за %d ₽ при заселении?" % Housing.fee(n, price), "unlist": "Снять объявление?"}
	var rec = g.latest.estate.get(str(n), {})
	var fee = Market.rent(rec, Housing.fee(n, price))
	wording.sell = "Продать городу за %d ₽? Цена меняется ежедневно.\nОтделка будет утрачена, мебель останется на складе." % sale_price(rec)
	wording.npc = "Сдать жителю за %d ₽ в день на 7 дней?\nПодбор займёт час игрового времени. Первый платёж при въезде." % fee
	wording.stop = "Остановить поиск или выселить жильца?\nБудущие начисления прекратятся."
	wording.list = "Сдать другому игроку за %d ₽ при заселении?" % fee
	wording.rent = "Снять за %d ₽? Разовая оплата." % fee
	wording.offer_sale = "Выставить за %d ₽? Цена фиксируется при размещении. Сначала уберите мебель на склад." % sale_price(rec)
	wording.withdraw_sale = "Снять объявление о продаже?"
	wording.buy_offer = "Приобрести объект без личных вещей продавца за %d ₽? Деньги спишутся сразу после подтверждения." % int(rec.get("sale_asking", 0))
	wording.land = "Купить землю на Садовой за %d ₽? Дом строится отдельно." % Market.LAND
	wording.upper = "Построить второй этаж с лестницей за %d ₽?\nПосле этого площадь основания изменить нельзя." % (rec.get("tiles", "").count("1") * Lots.UNIT)
	for item in Market.PRICES:
		wording[item] = "%s • списать %d ₽?" % [Market.LABELS[item], Market.PRICES[item]]
	var confirm = ConfirmationDialog.new()
	add_child(confirm)
	confirm.title = Housing.unit(n)
	confirm.dialog_text = wording[op] + ("\nПрежнее жильё освободится." if g.me.room and op in ["move", "rent"] else "")
	confirm.ok_button_text = "Подтвердить"
	confirm.cancel_button_text = "Отмена"
	confirm.confirmed.connect(submit.bind(op, int(rec.get("sale_asking", 0)) if op == "buy_offer" else sale_price(rec), int(rec.get("sale_revision", 0)), n))
	confirm.confirmed.connect(confirm.queue_free)
	confirm.canceled.connect(confirm.queue_free)
	confirm.popup_centered(Vector2i(568, 195))

func submit(op, quote = -1, offer_revision := 0, address := 0):
	if (address > 0 and address != n) or awaiting >= 0: return
	sample = ""
	if n >= 30 or op in ["npc", "stop", "offer_sale", "withdraw_sale", "buy_offer"]:
		if op in ["move", "leave", "rent", "visit"]: hide()
		else: awaiting = int(g.me.seq) + 1
	else: hide()
	var cmd = "estate:%s:%d" % [op, n]
	if op in ["sell", "buy_offer"] and quote >= 0: cmd += ":" + str(quote)
	if op == "buy_offer": cmd += ":" + str(offer_revision)
	g.command(cmd)
	if courtyard: sync_finishes()

const Lots = preload("res://lots.gd")
const ConstructionEditor = preload("res://construction_editor_0461.gd")
const ConstructionCamera = preload("res://construction_camera_0461.gd")
const FloorPlan = preload("res://construction_0461.gd")

func area_of(record: Dictionary) -> int:
	var ground: int = record.get("tiles", "").count("1")
	return ground + (record.get("upper_tiles", "").count("1") if record.has("upper_tiles") else ground if record.get("upper", false) else 0)

var upper_editing := false

func upper_editor():
	if n < 30 or not mine(n) or awaiting >= 0: return
	var record: Dictionary = g.latest.estate.get(str(n), {})
	if (record.get("upper", false) and not record.has("upper_tiles")) or not record.has("tiles") or record.has("lease") or record.get("listed", false): return
	var ground: Dictionary = g.me.get("plans", {}).get(str(n), Lots.plan(record.tiles))
	var layout: Dictionary = g.me.get("layouts", {}).get(str(n), {})
	upper_editing = true
	plot_active = false
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	property_strip.hide()
	var editor := ConstructionEditor.new()
	body.add_child(editor)
	editor.back.connect(refresh)
	editor.requested.connect(order_upper.bind(n, int(record.get("construction_revision", 0))))
	editor.configure(ground, layout, int(g.me.cash), record.get("upper_tiles", ""), record.get("stair", ""), staircase_footer)

func order_upper(mask: String, staircase: String, address: int, revision: int):
	if n != address or not mine(address) or awaiting >= 0 or g.moving() or not g.queue.is_empty(): return
	awaiting = int(g.me.seq) + 1
	g.command("estate:upper_checked:%d:%d:%s:%s" % [address, revision, mask, staircase])

var bits = ""
var prior = ""
var plot_revision := 0
const DRAFT_LIMIT := 64
var draft_undos: Array[String] = []
var draft_redos: Array[String] = []
var draft_undo_button: Button
var draft_redo_button: Button
var grid_skins: Dictionary = {}
var squares = []
var amount_label
var lot_buy
var plot_camera: Control
var warning
var plot_active = false
func plot():
	property_strip.hide()
	plot_active = true
	draft_undos.clear()
	draft_redos.clear()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var plot_record: Dictionary = g.latest.estate.get(str(n), {})
	prior = plot_record.get("tiles", "")
	plot_revision = int(plot_record.get("construction_revision", 0))
	bits = prior if prior != "" else Lots.rect(2, 5)
	var head = HBoxContainer.new()
	body.add_child(head)
	label(head, Housing.unit(n) + "    •    1 м² = 1 000 ₽", 21)
	head.add_spacer(false)
	btn(head, "Назад", refresh)
	var row = HFlowContainer.new()
	body.add_child(row)
	row.add_theme_constant_override("h_separation", 12)
	var grid = GridContainer.new()
	grid.columns = Lots.W
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	row.add_child(grid)
	squares.clear()
	for i in range(Lots.W * Lots.D):
		var b = Button.new()
		b.custom_minimum_size = Vector2(26, 27)
		b.pressed.connect(toggle_cell.bind(i))
		grid.add_child(b)
		squares.append(b)
	var tools = VBoxContainer.new()
	row.add_child(tools)
	label(tools, "Расширение" if prior != "" else ("План дома" if n >= 30 else "Квартира без отделки"), 21)
	label(tools, "Касайтесь клеток на плане.\nЗолотая клетка — вход.", 16)
	plot_camera = ConstructionCamera.new()
	row.add_child(plot_camera)
	row.move_child(plot_camera, 0)
	plot_camera.hide()
	var camera_actions := HFlowContainer.new()
	tools.add_child(camera_actions)
	camera_actions.hide()
	btn(camera_actions, "Вид сверху", plot_camera.set_top.bind(true))
	btn(camera_actions, "Перспектива", plot_camera.set_top.bind(false))
	btn(camera_actions, "Центр", plot_camera.reset_view)
	btn(camera_actions, "Осмотр", func(): plot_camera.set_inspection(not plot_camera.inspecting))
	var view_button = btn(tools, "3D-вид", func():
		plot_camera.visible = not plot_camera.visible
		grid.visible = not plot_camera.visible
		camera_actions.visible = plot_camera.visible)
	view_button.name = "DraftCamera"
	var presets = HBoxContainer.new()
	tools.add_child(presets)
	for v in [Vector2i(2, 5), Vector2i(5, 5), Vector2i(10, 10)]:
		btn(presets, "%d×%d" % [v.x, v.y], preset.bind(v))
	var history_buttons := HBoxContainer.new()
	tools.add_child(history_buttons)
	draft_undo_button = btn(history_buttons, "Отменить", undo_draft)
	draft_undo_button.name = "DraftUndo"
	draft_redo_button = btn(history_buttons, "Повторить", redo_draft)
	draft_redo_button.name = "DraftRedo"
	btn(tools, "Сбросить", preset.bind(Vector2i(1, 1)))
	amount_label = label(tools, "", 18)
	warning = label(tools, "", 15)
	warning.modulate = Color("ffd589")
	lot_buy = btn(tools, "Купить", confirm_plot)
	label(tools, "Без мебели и отделки", 15)
	paint_grid()

func toggle_cell(i):
	if i == Lots.GATE or (prior != "" and prior[i] == "1"): return
	var changed: String = bits
	changed[i] = "0" if changed[i] == "1" else "1"
	edit_draft(changed)

func preset(v):
	var changed: String = Lots.rect(v.x, v.y)
	for i in range(prior.length()):
		if prior[i] == "1": changed[i] = "1"
	edit_draft(changed)

func edit_draft(changed: String):
	if changed == bits: return
	draft_undos.append(bits)
	if draft_undos.size() > DRAFT_LIMIT: draft_undos.pop_front()
	draft_redos.clear()
	bits = changed
	paint_grid()

func undo_draft():
	if not plot_active or draft_undos.is_empty(): return
	draft_redos.append(bits)
	bits = draft_undos.pop_back()
	paint_grid()

func redo_draft():
	if not plot_active or draft_redos.is_empty(): return
	draft_undos.append(bits)
	bits = draft_redos.pop_back()
	paint_grid()

func grid_skin(hex: String) -> StyleBoxFlat:
	if not grid_skins.has(hex):
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color(hex)
		skin.set_corner_radius_all(5)
		grid_skins[hex] = skin
	return grid_skins[hex]

func paint_grid():
	var placement_error: String = Lots.check(bits, prior)
	draft_undo_button.disabled = draft_undos.is_empty()
	draft_redo_button.disabled = draft_redos.is_empty()
	for i in range(bits.length()):
		var tint := "234353"
		if i == Lots.GATE: tint = "efb653"
		elif prior != "" and prior[i] == "1": tint = "547a99"
		elif bits[i] == "1": tint = "2bb59a" if placement_error == "" else "b96862"
		var skin := grid_skin(tint)
		for state in ["normal", "hover", "pressed", "focus"]:
			squares[i].add_theme_stylebox_override(state, skin)
	var count = bits.count("1")
	var cost = (count - prior.count("1")) * Lots.UNIT
	amount_label.text = "Площадь   %d м²\nНаличные   %d ₽\nОстаток   %d ₽" % [count, g.me.cash, g.me.cash - cost]
	warning.text = placement_error
	if warning.text == "" and g.me.cash < cost: warning.text = "Не хватает %d ₽" % (cost - g.me.cash)
	lot_buy.disabled = warning.text != ""
	lot_buy.text = "Купить за %d ₽" % cost
	if is_instance_valid(plot_camera): plot_camera.set_plan(bits, "", [], placement_error.is_empty())

func confirm_plot():
	if lot_buy.disabled: return
	var box = ConfirmationDialog.new()
	add_child(box)
	box.title = Housing.unit(n)
	box.dialog_text = "Итого %d м². Списать %d ₽?\nЗаселение отдельно, через «Мои объекты»." % [bits.count("1"), (bits.count("1") - prior.count("1")) * Lots.UNIT]
	box.confirmed.connect(order_plot.bind(bits, n, prior != "", plot_revision))
	box.confirmed.connect(box.queue_free)
	box.canceled.connect(box.queue_free)
	box.popup_centered(Vector2i(550, 190))

func order_plot(mask, address: int, expand: bool, revision: int):
	if n != address or awaiting >= 0 or g.moving() or not g.queue.is_empty(): return
	var op := "expand" if expand else "plot"
	if address >= 30:
		awaiting = int(g.me.seq) + 1
		g.command("estate:%s_checked:%d:%d:%s" % [op, address, revision, mask])
	else:
		hide()
		g.command("estate:%s:%d:%s" % [op, address, mask])

func sale_price(rec):
	return Market.sale(rec, 0 if n >= 30 else Housing.resale(n, g.latest.prices), g.latest.prices, g.latest.minutes)

func lease_text(rec):
	var lease = rec.get("lease", {})
	var text = "Доход от жителей • %d ₽" % rec.get("income", 0)
	if lease:
		var who = Market.Residents.citizen(int(lease.tenant))[0] if lease.has("tenant") else "Ищем жильца"
		var remaining = maxi(0, lease.next - int(g.latest.minutes))
		text = "%s • %d ₽/день • %d из 7 • %d ч %02d мин\n" % [who, lease.rate, lease.paid, remaining / 60, remaining % 60] + text
	return text

func lease_info(center, rec):
	lease_label = label(center, lease_text(rec), 15)
	lease_label.modulate = Color("8fe3c0")

func open_mortgage():
	var record: Dictionary = g.latest.estate.get(str(n), {})
	var price: int
	var description: String = Housing.address(Housing.building(n))
	if n >= 30:
		var area: int = record.get("tiles", "").count("1") if record.has("tiles") else 25
		price = Market.LAND + area * Lots.UNIT
		if record.get("upper", false):
			price += FloorPlan.price(record.upper_tiles) if record.has("upper_tiles") else area * Lots.UNIT
		for extra in record.get("extras", {}):
			price += int(Market.PRICES.get(extra, 0))
		description += " • смета земли и строительства (%d м²)" % (area_of(record) if record.has("tiles") else area)
	else:
		var area: int = record.get("tiles", "").count("1") if record.has("tiles") else 10
		price = maxi(area, 1) * Lots.UNIT
		description += " • расчёт площади квартиры (%d м²)" % area
	if record.has("sale_asking"):
		price = int(record.sale_asking)
		description = Housing.unit(n) + " • цена объявления"
	var calculator = preload("res://mortgage_view_046.gd").new()
	add_child(calculator)
	calculator.show_estimate(description, price, int(g.me.cash))

func enter_house():
	if awaiting >= 0 or g.queue_slots() >= 6:
		feedback = "Дождитесь завершения действий"
		refresh()
		return
	submit("visit")

func submit_exit():
	hide()
	g.command("leave_flat")

func garden_page(on):
	if courtyard == on: return
	sample = ""
	original = false
	courtyard = on
	refresh()
	property_scroll.set_deferred("scroll_vertical", 0)

func draw_property(main, center, rec):
	var mine_here = mine(n)
	var built = rec.has("tiles")
	var busy = g.latest.occupied.has(float(n))
	var floors = 2 if rec.get("upper", false) else 1
	var title = "Свободный участок" if not rec else ("Ваша земля" if mine_here else "Частный участок")
	if built: title = "%d м² • %d эт. • " % [area_of(rec), floors] + ("Ваш дом" if mine_here else "Дом")
	label(center, Housing.address(n - 21) + "    /    " + title, 18)
	if built and not rec.has("lease") and (g.me.room == n or (mine_here and not busy)):
		if g.me.room == n and g.me.place == "home":
			btn(center, "Вернуться в дом", hide)
		else:
			btn(center, "Войти в дом", enter_house)

	var rate = Market.rent(rec, Housing.fee(n, g.latest.prices))
	if rec.has("lease") or rec.get("income", 0): lease_info(center, rec)
	if rec.get("listed", false): label(center, "Объявление для игроков", 15)
	if not rec: label(center, "Земля • 8 000 ₽    /    Строительство • 1 000 ₽/м²", 16)
	elif not built: label(center, "Выберите площадь и нарисуйте план первого этажа.", 16)
	elif not rec.has("lease") and not courtyard:
		label(center, ("Вы живёте здесь" if g.me.room == n else "Занято" if busy else ("Сдаётся игрокам" if rec.listed else "Аренда")) + " • %d ₽" % rate, 16)
	if feedback: label(center, feedback.left(48), 14)
	controls = VBoxContainer.new()
	main.add_child(controls)
	controls.custom_minimum_size.x = 214
	if rec.has("sale_asking"):
		sale_buttons(controls, rec)
		return
	if not rec:
		btn(controls, "Купить землю", ask.bind("land"))
		return
	if rec.has("lease"):
		if mine_here: btn(controls, "Завершить аренду", ask.bind("stop"))
		return
	if g.me.room == n:
		if g.me.has("return_room"): btn(controls, "Выйти во двор", submit_exit)
		else:
			btn(controls, "Освободить", ask.bind("leave"))
	elif busy:
		label(controls, "Дом занят")
		return
	elif not mine_here:
		if rec.listed: btn(controls, "Снять • %d ₽" % rate, ask.bind("rent"))
		return
	if not mine_here: return
	if not built:
		btn(controls, "Построить дом", plot)
	elif rec.listed:
		btn(controls, "Снять объявление", ask.bind("unlist"))
	else:
		if not busy: btn(controls, "Переехать сюда", ask.bind("move"))
		if floors == 1:
			btn(controls, "Расширить", plot)
			btn(controls, "Второй этаж", upper_editor)
		elif rec.has("upper_tiles"):
			btn(controls, "Расширить второй этаж", upper_editor)
		btn(controls, "Двор и крыша", garden_page.bind(true))
		if not busy:
			btn(controls, "Сдать жителю", ask.bind("npc"))
			btn(controls, "Сдать игроку", ask.bind("list"))
	if not busy and not rec.listed:
		btn(controls, "Городу • %d ₽" % sale_price(rec), ask.bind("sell"))
		btn(controls, "Выставить на продажу", ask.bind("offer_sale"))
