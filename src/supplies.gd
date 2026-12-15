extends RefCounted
const GOODS = {"wall": ["Стеновая панель", 65, "1 м стены"], "door": ["Дверной блок", 180, "1 проём"], "window": ["Стеклопакет", 145, "1 окно"], "paint": ["Обои", 35, "1 секция"], "wood": ["Ламинат", 160, "1 м² / зона"], "tile": ["Плитка", 195, "1 м² / зона"], "color": ["Эмаль", 45, "1 предмет"]}
static func need(a):
	var parts = a.split(":")
	if parts.size() < 2: return ""
	if parts[1] == "finish": return "color"
	if parts[1] == "floor" and parts.size() == 6: return "tile" if int(parts[5]) in [3, 4, 5, 8, 9] else "wood"
	return parts[1] if GOODS.has(parts[1]) else ""

static func count(p, k):
	return int(p.get("supplies", {}).get(k, 0))

static func available(p):
	var stock = {}
	for k in GOODS:
		var amount = count(p, k)
		if amount > 0: stock[k] = amount
	return stock

static func buy(p, a):
	var v = a.split(":")
	if v.size() != 3 or not GOODS.has(v[1]) or not v[2].is_valid_int() or v[2].length() > 2 or int(v[2]) < 1 or int(v[2]) > 99: return "Проверьте заказ"
	if v[0] != "delivery" and not p.place in ["home", "market"]: return "Откройте Строймагазин в телефоне"
	var k = v[1]
	var amount = int(v[2])
	var cost = GOODS[k][1] * amount
	if p.cash < cost: return "Недостаточно денег"
	p.cash -= cost
	if not p.has("supplies"): p.supplies = {}
	p.supplies[k] = count(p, k) + amount
	return "%s × %d • −%d ₽" % [GOODS[k][0], amount, cost]

static func shop(game):
	var box = game.sheet("Строймагазин • доставка сразу")
	var dialog = box.get_parent()
	var info = Label.new()
	box.add_child(info)
	var rows = {}
	var buttons = []
	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	box.add_child(grid)
	for key in GOODS:
		var product = GOODS[key]
		var label = Label.new()
		label.text = product[0] + "  •  " + product[2]
		label.custom_minimum_size.x = 290
		var goods = HBoxContainer.new()
		grid.add_child(goods)
		var icon = TextureRect.new()
		icon.texture = preload("res://material_art.gd").product(key)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(46, 46)
		goods.add_child(icon)
		goods.add_child(label)
		var stock = Label.new()
		grid.add_child(stock)
		rows[key] = stock
		for q in [1, 5]:
			var cost = q * product[1]
			var b = game.button(grid, "%d шт. • %d ₽" % [q, cost], preload("res://purchase.gd").ask.bind(dialog, game, "%s × %d" % [product[0], q], cost, game.command.bind("supply:%s:%d" % [key, q])))
			b.custom_minimum_size.x = 155
			buttons.append([b, cost])
	dialog.popup_centered(Vector2i(856, 547))
	while is_instance_valid(dialog) and dialog.visible:
		if game.me.is_empty(): dialog.hide();return
		var p = game.me
		var waiting = game.moving() or not game.queue.is_empty()
		info.text = "Наличные %d ₽    •    " % p.cash + ("Выполняется заказ…" if waiting else str(p.msg).left(50))
		for key in GOODS: rows[key].text = "Запас  %d" % count(p, key)
		for pair in buttons: pair[0].disabled = waiting or p.cash < pair[1]
		await game.get_tree().process_frame
