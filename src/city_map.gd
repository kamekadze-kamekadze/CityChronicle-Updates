extends Control
const City = preload("res://city.gd")
signal destination(id)
signal dismissed
signal house(b)
const Housing = preload("res://housing.gd")
var homes = []
var offers = []

var player = Vector2.ZERO
var route = []
var locations = {"cafe": Vector2(306, 111), "home": Vector2(674, 111), "square": Vector2(490, 111), "market": Vector2(106, 232), "bakery": Vector2(286, 232), "park": Vector2(490, 245), "bank": Vector2(694, 232), "clinic": Vector2(874, 232), "court": Vector2(250, 445), "vista": Vector2(730, 445), "quay": Vector2(490, 376)}
var pins = {}
var font = ThemeDB.fallback_font
func project(v):
	if v.y < -4.25 or (absf(v.x) > 29 and v.y < 6.5): return Vector2(392 + 10 * v.x, 143 + v.y * 2.25)
	if v.x < -21 and v.y >= 22:
		return Vector2(140 + (v.x + 21) * 2.45, 110 + 6.4 * v.y if v.y < 26 else 276.4 + 4.93 * (v.y - 26))
	if v.x > 28:
		return Vector2(715 + minf(205, (v.x - 28) * 3.1), 442 - (v.x - 28) * 4.72 + (v.y - City.trail(v.x)) * 3)
	return Vector2(392 + 12 * v.x, 110 + 6.4 * v.y if v.y < 26 else 276.4 + 4.93 * (v.y - 26))

func _ready():
	custom_minimum_size = Vector2(980, 516)
	for id in locations:
		locations[id].x *= 0.8
		if locations[id].y == 111: locations[id].y = 140
	locations.merge({"linden": Vector2(228, 85), "birch": Vector2(392, 85), "dawn": Vector2(562, 85), "orchard": Vector2(711, 85)})
	locations.merge({"arcade": Vector2(82, 302), "marina": Vector2(82, 377), "roses": Vector2(234, 377), "pines": Vector2(876, 373), "camp": Vector2(876, 266), "peak": Vector2(876, 142)})
	locations.merge({"lilac": Vector2(876, 202), "yard": Vector2(408, 32), "atelier": Vector2(876, 90), "gallery": Vector2(78, 110), "west_bus": Vector2(214, 188), "east_bus": Vector2(570, 188)})
	for id in locations:
		var btn = Button.new()
		btn.text = City.PLACES[id][0]
		if id in City.LINES: btn.text = "К банку →" if id == "west_bus" else "← К кафе"
		btn.size = Vector2(138 if locations[id].x < 784 else 172, 41 if locations[id].y < 220 else 51)
		if id == "yard": btn.size.x = 111
		btn.position = locations[id] - btn.size / 2
		var skin = StyleBoxFlat.new()
		skin.bg_color = Color("fffdf6")
		skin.set_corner_radius_all(18)
		skin.shadow_color = Color("273e4d30")
		skin.shadow_size = 4
		skin.shadow_offset = Vector2(0, 3)
		skin.border_width_left = 6
		skin.border_color = Color(City.PLACES[id][2])
		for state in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(state, skin)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(state, Color("173845"))
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(choose.bind(id))
		add_child(btn)
		pins[id] = btn
	pins.home.hide()
	for b in range(9):
		var pin = Button.new()
		pin.text = Housing.address(b) if b == 0 else str(b)
		pin.size = Vector2(174 if b == 0 else 56, 42 if b == 0 else 46)
		pin.position = (Vector2(554, 140) if b == 0 else Vector2(410 + 13 * Housing.X[b - 1] + (-24 if b <= 4 else 24), 32)) - pin.size / 2
		pin.add_theme_font_size_override("font_size", 16 if b == 0 else 20)
		pin.pressed.connect(select_house.bind(b))
		if offers.size() >= 9:
			var count = offers[b].size()
			var style = StyleBoxFlat.new()
			style.bg_color = Color("12664e" if count else "46515c")
			style.set_corner_radius_all(8)
			for state in ["normal", "pressed", "hover"]: pin.add_theme_stylebox_override(state, style)
			var badge = Label.new()
			badge.text = str(count) if count else "–"
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge.add_theme_font_size_override("font_size", 14)
			badge.add_theme_color_override("font_color", Color("19313f"))
			var paper = StyleBoxFlat.new()
			paper.bg_color = Color("ffcf76" if count else "d7ddde")
			paper.set_corner_radius_all(9)
			badge.add_theme_stylebox_override("normal", paper)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.position = Vector2(pin.size.x - 20, -5)
			badge.size = Vector2(20, 18)
			pin.add_child(badge)
		add_child(pin)

		homes.append(pin)
	var garden = Button.new()
	garden.text = "Садовая • участки"
	garden.position = Vector2(297, 463)
	garden.size = Vector2(192, 46)
	garden.pressed.connect(select_house.bind(9))
	add_child(garden)
	var close = Button.new()
	close.text = "Закрыть"
	close.position = Vector2(834, 10)
	close.size = Vector2(128, 48)
	close.pressed.connect( func(): dismissed.emit())
	add_child(close)

func select_house(b):
	house.emit(b)

func choose(id):
	destination.emit(id)

func _draw():
	draw_rect(Rect2(0, 0, 980, 516), Color("e9e6d8"))
	draw_rect(Rect2(0, 0, 980, 60), Color("12303d"))
	draw_string(font, Vector2(361, 26), "Северная", 0, -1, 19, Color.WHITE)
	draw_string(font, Vector2(384, 47), "улица", 0, -1, 16, Color("b6dcd8"))
	draw_set_transform(Vector2.ZERO, 0, Vector2(0.8, 1))
	draw_rect(Rect2(0, 277, 980, 88), Color("70b3cb"))
	draw_rect(Rect2(0, 365, 980, 121), Color("abc79b"))
	draw_rect(Rect2(0, 365, 980, 29), Color("dfcfaf"))
	for x in range(10, 970, 57):
		draw_line(Vector2(x, 300 + x % 39), Vector2(x + 27, 300 + x % 39), Color("aad9e1"), 3)
	for x in [68, 175, 805]:
		draw_rect(Rect2(x - 27, 271, 54, 104), Color("90775f"))
		draw_rect(Rect2(x - 22, 271, 44, 104), Color("f8e6c9"))
	for x in [175, 490, 805]:
		draw_line(Vector2(x, 373), Vector2(x, 445), Color("f9efd6"), 16)
	draw_line(Vector2(40, 445), Vector2(940, 445), Color("f9efd6"), 14)
	for x in [85, 115, 365, 395, 585, 615, 865, 895]:
		draw_circle(Vector2(x, 410), 13, Color("4f8561"))
	for x in [106, 286, 694, 874, 490, 306, 674]:
		var y = 110 if x in [490, 306, 674] else 233
		draw_rect(Rect2(x - 83, y - 35, 166, 70), Color("d6bc9d"))
	draw_rect(Rect2(390, 195, 200, 81), Color("87b889"))
	draw_circle(Vector2(490, 234), 39, Color("75abbd"))
	draw_rect(Rect2(0, 148, 980, 48), Color("879399"))
	draw_dashed_line(Vector2(0, 172), Vector2(980, 172), Color("fff1d1"), 2, 15)
	for x in City.CROSSINGS:
		for j in range(6): draw_rect(Rect2(476 + 15 * x, 150 + j * 7.6, 28, 4), Color("fdf6ea"))
	draw_string(font, Vector2(435, 329), "Р Е К А", 0, -1, 21, Color("164a62"))
	draw_set_transform(Vector2.ZERO)
	draw_polyline(PackedVector2Array([Vector2(64, 172), Vector2(64, 78), Vector2(734, 78), Vector2(734, 172)]), Color("879399"), 16)
	draw_line(Vector2(88, 112), Vector2(707, 112), Color("bca789"), 6)
	draw_rect(Rect2(784, 68, 196, 418), Color("a3bc90"))
	for n in range(7):
		draw_arc(Vector2(947, 85), 58 + n * 25, 1.43, 2.36, 32, Color("799f79"), 2)
	for i in range(14):
		var x = 805 + i * 12
		var y = 450 - i * 23
		draw_circle(Vector2(x, y), 10, Color("568263"))
	var line = PackedVector2Array([Vector2(710, 445), Vector2(790, 411), Vector2(864, 373), Vector2(825, 300), Vector2(874, 266), Vector2(930, 213), Vector2(876, 142)])
	draw_polyline(line, Color("f4dfaf"), 10, true)
	draw_string(font, Vector2(818, 99), "ГОРНАЯ ТРОПА", 0, -1, 16, Color("234839"))
	for b in range(1, 9):
		var x = homes[b].get_rect().get_center().x
		draw_line(Vector2(x, 55), Vector2(x, 78), Color("176354"), 3)
	var cursor = project(player)
	for p in route:
		var target = project(Vector2(p.x, p.z))
		draw_line(cursor, target, Color.WHITE, 8, true)
		draw_line(cursor, target, Color("d45c35"), 4, true)
		cursor = target
	var marker = project(player)
	for id in locations:
		if Rect2(locations[id] - Vector2(69, 32), Vector2(138, 64)).has_point(marker):
			marker = locations[id] + Vector2(0, -40 if locations[id].y > 190 else 40)
	draw_circle(marker, 15, Color("14354545"))
	draw_circle(marker, 11, Color.WHITE)
	draw_circle(marker, 7, Color("e54930"))
	draw_line(Vector2(0, 486), Vector2(980, 486), Color("bfd0c7"), 1)
	draw_circle(Vector2(32, 500), 6, Color("e54930"))
	draw_string(font, Vector2(47, 506), "Вы здесь", 0, -1, 16, Color("173845"))
	draw_string(font, Vector2(165, 506), "Нажмите на дом, чтобы увидеть квартиры. Жёлтая метка — сколько в продаже.", 0, -1, 16, Color("146788"))
