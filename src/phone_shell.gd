extends Control
var clock = ""

func rounded(rect, radius, color):
	var style = StyleBoxFlat.new()
	style.bg_color = Color(color)
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)
var phone
var desk = Control.new()
var shade = ColorRect.new()
var dim = ColorRect.new()
var search = LineEdit.new()
var grid = Control.new()
var apps = []
var textures = []
var recent = []
var mode = ""
var start = Vector2.ZERO
var unread = 0
var day = 1

func hit(parent, x, y, w, h, fn):
	var b = Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func caption(c, t, x, y, w, fs = 12, color = Color.WHITE):
	c.draw_string(ThemeDB.fallback_font, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_CENTER, w, fs, color)

func glyph(c, path, x, y, s, col = "white"):
	var img = Image.new()
	var svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"96\" height=\"96\" viewBox=\"0 0 24 24\"><path d=\"%s\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.65\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>" % [path, col]
	img.load_svg_from_string(svg)
	var tex = ImageTexture.create_from_image(img)
	c.draw.connect( func(): c.draw_texture_rect(tex, Rect2(x, y, s, s), false))

func setup(p):
	phone = p
	apps = [
	["Контакты", p.contacts, "0cd885", "019757", "M6 3L3 6Q5 18 18 21L21 18L16 14L14 16Q10 14 8 10L10 8Z"], 
	["Сообщения", p.inbox, "46e2bf", "4374ed", "M4 20V5Q4 3 6 3H19Q21 3 21 5V15Q21 17 19 17H8Z M8 8H17M8 12H14"], 
	["Банк", p.bank, "45cacc", "006996", "M2 9L12 3L22 9Z M6 12V18M12 12V18M18 12V18M3 21H21"], 
	["Такси", p.taxi, "ffcf36", "f07811", "M3 18V12L6 6H18L21 12V18Z M4 12H20M6 15H7M17 15H18M6 18V20M18 18V20M10 3H14"], 
	["Жители", p.neighbours, "ffbe29", "f16c26", "M12 3A4 4 0 1 0 12.1 3M4 20Q4 13 12 13T20 20Z"], 
	["Жильё", p.housing, "67c5ff", "435ade", "M2 11L12 3L22 11M5 10V21H10V14H14V21H19V10"], 
	["Стройка", p.materials, "ff9374", "db4144", "M3 5H21V11H3ZM3 11V17H21V11M9 5V11M15 11V17M3 20H21"], 
	["Мебель", p.decor_shop, "bd8aff", "6844cf", "M5 10V7Q5 5 7 5H17Q19 5 19 7V10M3 11H7V14H17V11H21V18H3ZM6 18V20M18 18V20"], 
	["Город", p.hub, "57d9ff", "1668dc", "M2 21H22M4 21V10H10V21M10 10V4H19V21M14 8H15M14 12H15M14 16H15"], 
	["Работа", p.hub.bind(7), "51d4b7", "138a75", "M3 7H21V20H3ZM9 7V4H15V7M3 12L12 14L21 12M12 12V16"], 
	["Лента", p.hub.bind(2), "71aaff", "3451bc", "M4 3H20V21H4ZM8 8H16M8 12H16M8 16H13"], 
	["Чат", p.hub.bind(3), "88de4b", "149677", "M3 12A9 8 0 1 1 8 19L3 21L4 16Z M8 12H8.2M12 12H12.2M16 12H16.2"], 
	["Голос", p.hub.bind(6), "f780ca", "b33996", "M9 6A3 3 0 0 1 15 6V11A3 3 0 0 1 9 11ZM5 11A7 7 0 0 0 19 11M12 18V21"], 
	["Доступ", p.hub.bind(4), "899ff6", "554abd", "M5 10H19V21H5ZM8 10V7A4 4 0 0 1 16 7V10M12 14V17"]]
	apps.append(["Одежда", p.boutique, "ff89aa", "943ebb", "M8 3L3 6L1 11L6 13V21H18V13L23 11L21 6L16 3Q12 9 8 3Z"])
	if p.game.me.has("household"):
		apps.append(["Семья", p.house, "ff9969", "ef337b", "M12 21L4 13C-2 5 7 1 12 7C17 1 26 5 20 13Z"])
	for a in apps:
		var img = Image.new()
		img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"128\" height=\"128\" viewBox=\"0 0 32 32\"><defs><linearGradient id=\"a\" x2=\"70%%\" y2=\"100%%\"><stop stop-color=\"#%s\"/><stop offset=\"1\" stop-color=\"#%s\"/></linearGradient></defs><rect width=\"32\" height=\"32\" rx=\"10\" fill=\"url(#a)\"/><path transform=\"translate(4 4)\" d=\"%s\" fill=\"none\" stroke=\"white\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>" % [a[2], a[3], a[4]])
		textures.append(ImageTexture.create_from_image(img))
	add_child(desk)
	desk.position = Vector2(8, 36)
	desk.size = Vector2(288, 526)
	desk.add_child(grid)
	desk.add_child(search)
	search.position = Vector2(14, 6)
	search.size = Vector2(260, 39)
	search.placeholder_text = "Поиск приложений"
	search.clear_button_enabled = true
	search.text_changed.connect(filter_apps)
	hit(self, 10, 6, 284, 30, show_shade)
	glyph(hit(self, 10, 565, 92, 31, drawer.bind(true)), "M6 5V19M12 5V19M18 5V19", 36, 5, 20)
	glyph(hit(self, 106, 565, 92, 31, p.home), "M7 4H17Q20 4 20 7V17Q20 20 17 20H7Q4 20 4 17V7Q4 4 7 4Z", 36, 5, 20)
	glyph(hit(self, 202, 565, 92, 31, back), "M15 4L7 12L15 20", 36, 5, 20)
	setup_shade()

func reset_view():
	gesture_pointer = -2
	mode = ""
	desk.hide()
	shade.hide()
	phone.body.show()
	queue_redraw()

func back():
	if shade.visible: shade.hide()
	elif mode == "home": phone.hide()
	elif mode != "": phone.home()
	elif phone.body.get_child_count(): phone.body.get_child(0).get_child(0).pressed.emit()

func launch(i):
	recent.erase(i)
	recent.push_front(i)
	apps[i][1].call()

func tile(i, x, y):
	var b = hit(grid, x, y, 72, 72, launch.bind(i))
	b.draw.connect( func():
		b.draw_texture_rect(textures[i], Rect2(14, 3, 44, 44), false)
		caption(b, apps[i][0], 0, 63, 72)
		if i == 1 and unread:
			b.draw_circle(Vector2(56, 8), 10, Color("ff542e"))
			caption(b, str(min(unread, 99)), 46, 12, 20, 11))

func clear_grid():
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()

func desktop():
	mode = "home"
	phone.body.hide()
	desk.show()
	search.hide()
	clear_grid()
	unread = 0
	for id in phone.Mail.ids(phone.game.me): unread += phone.Mail.contact(phone.game.me, id).get("unread", 0)
	for i in range(4):
		tile(i, i * 72, 449)
		tile(i + 4, i * 72, 260)
	tile(8, 216, 179)
	tile(9, 144, 179)
	tile(14, 72, 179)
	var pill = hit(grid, 10, 351, 268, 38, drawer)
	pill.draw.connect( func():
		var style = StyleBoxFlat.new()
		style.bg_color = Color("eff6ff")
		style.set_corner_radius_all(19)
		pill.draw_style_box(style, Rect2(0, 0, 268, 38))
		caption(pill, "Поиск приложений", 0, 24, 268, 14, Color("465570")))
	glyph(pill, "M17 10A7 7 0 1 1 3 10A7 7 0 1 1 17 10M15 15L21 21", 12, 8, 22, "#287ac5")
	var more = hit(grid, 52, 391, 184, 52, drawer)
	more.draw.connect( func(): caption(more, "Все приложения", 0, 41, 184))
	glyph(more, "M5 15L12 8L19 15", 82, 3, 20)

func drawer(history = false):
	phone.home()
	mode = "recent" if history else "drawer"
	search.text = ""
	search.visible = not history
	filter_apps("")
	queue_redraw()

func filter_apps(q):
	clear_grid()
	var n = 0
	var list = recent if mode == "recent" else range(apps.size())
	for i in list:
		var alias = {0: "телефон звонки", 5: "недвижимость аренда дома", 6: "строймагазин материалы", 9: "учёба учеба", 13: "семейный"}.get(i, "")
		if q.strip_edges() != "" and not (apps[i][0] + " " + alias).to_lower().contains(q.strip_edges().to_lower()): continue
		tile(i, n % 4 * 72, 66 + n / 4 * 87)
		n += 1
	if not n:
		var empty = hit(grid, 0, 100, 288, 52, drawer)
		empty.draw.connect( func(): caption(empty, "Нет недавних приложений" if mode == "recent" else "Ничего не найдено", 0, 28, 288, 15))

func setup_shade():
	add_child(shade)
	shade.position = Vector2(7, 7)
	shade.size = Vector2(290, 588)
	shade.color = Color(0, 0, 0, 0.6)
	shade.hide()
	shade.draw.connect( func():
		var style = StyleBoxFlat.new()
		style.bg_color = Color("fafbfc")
		style.set_corner_radius_all(18)
		shade.draw_style_box(style, Rect2(0, 0, 290, 275))
		caption(shade, clock + "    |    День " + str(day), 12, 26, 150, 14, Color("273342"))
		caption(shade, "Яркость", 9, 234, 66, 13, Color("384357"))
		shade.draw_line(Vector2(126, 265), Vector2(164, 265), Color.GRAY, 3))
	for j in range(8):
		var i = [1, 11, 4, 0, 2, 3, 5, 8][j]
		var b = hit(shade, 1 + j % 4 * 72, 43 + j / 4 * 79, 72, 72, launch.bind(i))
		glyph(b, apps[i][4], 23, 6, 26, "#079fca")
		b.draw.connect( func():
			b.draw_line(Vector2(10, 40), Vector2(62, 40), Color("d5dade"))
			caption(b, apps[i][0], 0, 58, 72, 12, Color("202c39")))
	var slider = HSlider.new()
	slider.min_value = 35
	slider.value = 100
	slider.position = Vector2(82, 210)
	slider.size = Vector2(191, 40)
	shade.add_child(slider)
	slider.value_changed.connect( func(v): dim.color = Color(0, 0, 0, 1 - v / 100.0))
	hit(shade, 0, 252, 290, 336, shade.hide)
	glyph(hit(shade, 232, 0, 52, 40, shade.hide), "M5 5L19 19M5 19L19 5", 15, 9, 22, "#334455")
	add_child(dim)
	dim.position = shade.position
	dim.size = shade.size
	dim.color = Color.TRANSPARENT
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_shade():
	search.release_focus()
	shade.show()
	shade.queue_redraw()

var gesture_pointer = -2

func _input(e):
	if not is_visible_in_tree() or e.device == InputEvent.DEVICE_ID_EMULATION: return
	var pointer = -1
	if e is InputEventScreenTouch:
		pointer = e.index
	elif not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		if gesture_pointer != -2 or not Rect2(Vector2.ZERO, size).has_point(e.position): return
		gesture_pointer = pointer
		start = e.position
		return
	if pointer != gesture_pointer: return
	gesture_pointer = -2
	if e.canceled: return
	apply_swipe(e.position)

func apply_swipe(position):
	var delta = position - start
	if abs(delta.y) < 46 or abs(delta.y) < abs(delta.x): return
	if shade.visible:
		if delta.y < 0: shade.hide()
	elif delta.y > 0 and (start.y < 36 or mode == "home"): show_shade()
	elif mode == "home" and delta.y < 0: drawer()
	elif mode == "drawer" and delta.y > 0: phone.home()

func _process(_dt):
	if not phone or phone.game.latest.is_empty(): return
	var m = int(phone.game.latest.minutes)
	var t = "%02d:%02d" % [m / 60 % 24, m % 60]
	if clock != t or day != m / 1440 + 1:
		day = m / 1440 + 1
		clock = t
		queue_redraw()
		shade.queue_redraw()

func _draw():
	rounded(Rect2(0, 0, 304, 602), 28, "8995aa")
	rounded(Rect2(2, 2, 300, 598), 26, "050812")
	rounded(Rect2(6, 6, 292, 590), 22, "040b27")
	var dark = mode != "home"
	for y in range(26, 577, 3):
		var t = float(y - 26) / 550
		var base = Color("030923").lerp(Color("06487f"), sin(t * t * PI))
		if dark: base = base.darkened(0.68)
		draw_rect(Rect2(6, y, 292, 3), base)
	for i in range(4): draw_rect(Rect2(196 + i * 4, 24 - i * 3, 2, 2 + i * 3), Color.WHITE)
	rounded(Rect2(219, 16, 18, 10), 2, "ffffff")
	draw_rect(Rect2(237, 19, 2, 4), Color.WHITE)
	rounded(Rect2(221, 18, 12, 6), 1, "143954")
	caption(self, clock, 241, 26, 47, 13)
	if mode == "recent": caption(self, "Недавние", 0, 70, 304, 18)
	if mode == "home":
		caption(self, clock, 0, 125, 304, 44)
		caption(self, "День %d   •   Городская сеть" % day, 0, 151, 304, 14)
