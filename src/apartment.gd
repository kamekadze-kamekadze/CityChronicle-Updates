extends Control
const Telemetry = preload("res://perf/performance_monitor.gd")
const Supplies = preload("res://supplies.gd")
const I = preload("res://interior.gd")
const H = preload("res://housing.gd")
const Flat = preload("res://flat_view.gd")
var g
var n
var flat
var top = HBoxContainer.new()
var bottom = HBoxContainer.new()
var note = Label.new()
var surface = Control.new()
var mode = "live"
var tool = ""
var source_edge = ""
var item = ""
var candidate = []
var allowed = false
var angle = 0.0
var tilt = 0.91
var scale_view = 1.0
var center = Vector3.ZERO
var glide
var high = false
var vertical = false
var color_index = 0
var room = 0
var pending = ""
var sequence = -1
var last = null
var origin = null
var contacts = {}
var multitouch = false
var status = ""
var clock_label
const LIGHT_MODES := ["Свет выкл.", "Бра", "Весь свет"]
var light_mode_button: Button
var floor_switch: Button
var current_floor_label: Label
var last_point = Vector2.INF
var deck = VBoxContainer.new()
const CATALOG_LABELS := ["Отдых", "Кухня", "Ванная", "Прочее"]
const CATALOG_GROUPS := [["bed", "sofa", "chair", "bench", "pouf", "lamp"], ["fridge", "stove", "sink", "coffee", "table"], ["wc", "shower", "washer", "linen"], ["desk", "low", "chest", "night", "shelf", "tv", "rug", "mat"]]
const CATALOG_EXTRA_ROOMS := ["Гостиная", "Кухня", "Ванная", "Спальня"]
const CATALOG_PAGE_SIZE := 12
var catalog_tools: HBoxContainer
var catalog_search: LineEdit
var catalog_sort: OptionButton
var catalog_query := ""
var catalog_group := 0
var catalog_order := 0
var catalog_page := 0
var card_interactions := {}
var pending_catalog_icons: Array = []
var catalog_preview_delay := 0
var catalog_placeholder: ImageTexture

# The opaque full-screen apartment has its own World3D. Rendering the root
# city's 3D background behind it only consumes GPU work. Never pause the
# SceneTree or change rendering on the interior/cached catalog viewports.
var apartment_backdrop: ColorRect
var hidden_city_viewport: Viewport
const HiddenCityLease0492=preload("res://viewport_disable_3d_0492.gd")

func _covers_city_viewport() -> bool:
	if not is_inside_tree() or not is_visible_in_tree() or not is_instance_valid(apartment_backdrop):
		return false
	if not get_parent() is CanvasLayer or not get_parent().visible or get_viewport()!=get_tree().root:
		return false
	if not is_instance_valid(flat) or not is_instance_valid(flat.view) or not flat.view.own_world_3d:
		return false
	var bg := apartment_backdrop
	if not bg.is_visible_in_tree() or bg.material!=null or material!=null or bg.color.a!=1.0 or bg.modulate.a!=1.0 or bg.self_modulate.a!=1.0 or modulate.a!=1.0:
		return false
	var transform := bg.get_global_transform_with_canvas()
	if not is_zero_approx(transform.x.y) or not is_zero_approx(transform.y.x) or transform.x.x<=0.0 or transform.y.y<=0.0:
		return false
	var coverage:Rect2=transform * Rect2(Vector2.ZERO,bg.size)
	var target:=get_viewport_rect()
	return target.size.x>0.0 and target.size.y>0.0 and coverage.encloses(target)

func _release_hidden_city() -> void:
	if is_instance_valid(hidden_city_viewport):
		HiddenCityLease0492.release(hidden_city_viewport,get_instance_id())
	hidden_city_viewport=null

func _refresh_hidden_city() -> void:
	if not _covers_city_viewport():
		_release_hidden_city()
		return
	var viewport:=get_viewport()
	if hidden_city_viewport==viewport:return
	_release_hidden_city()
	hidden_city_viewport=viewport
	HiddenCityLease0492.acquire(viewport,get_instance_id())

func _exit_tree() -> void:
	_release_hidden_city()

func start(game):
	g = game
	n = int(g.me.room)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = g.menu.theme
	apartment_backdrop = ColorRect.new()
	var bg := apartment_backdrop
	bg.color = Color("101d26")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(deck)
	deck.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deck.offset_left = 10
	deck.offset_right = -10
	deck.offset_top = 8
	deck.offset_bottom = -8
	deck.add_child(top)
	var middle = Control.new()
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	deck.add_child(middle)
	middle.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.gui_input.connect(pointer)
	surface.clip_contents = true
	surface.draw.connect(draw_grid)
	middle.resized.connect(camera_update)
	deck.add_child(note)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 17)
	note.add_theme_color_override("font_color", Color("ffdda1"))
	note.clip_text = true
	var ribbon = preload("res://ribbon.gd").new()
	deck.add_child(ribbon)
	ribbon.setup(bottom)
	bottom.size_flags_horizontal = SIZE_EXPAND_FILL
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	reset_camera()
	rebuild()
	visibility_changed.connect(_refresh_hidden_city)
	bg.visibility_changed.connect(_refresh_hidden_city)
	bg.item_rect_changed.connect(_refresh_hidden_city)
	_refresh_hidden_city()
	_refresh_hidden_city.call_deferred()

func stop_glide():
	if glide and glide.is_valid(): glide.kill()

func reset_camera():
	stop_glide()
	angle = 0.47
	tilt = 0.72
	scale_view = 1
	var plan = I.design(g.me, I.active_address(g.me))
	center = Vector3(I.span(n, plan) * 0.5, 0.72, I.depth(n, plan) * 0.5 - 4)
	if plan.has("tiles"):
		var mid = I.L.bounds(plan).get_center()
		center = Vector3(mid.x, 0.64 + I.active_floor(g.me) * I.FLOOR_HEIGHT, mid.y)
		if mode != "live":
			angle = 0
			tilt = PI / 2
			high = false
	camera_update()

func in_plan():
	return mode != "live" and is_instance_valid(flat) and flat.plan.has("tiles") and is_equal_approx(tilt, PI / 2)

func overview_camera():
	reset_camera()
	if in_plan(): menu()

func switch_view():
	if in_plan():
		angle = 0.47
		tilt = 0.78
		camera_update()
	else: blueprint()
	menu()

func draw_grid():
	if not in_plan(): return
	var plan = flat.plan
	var box = I.L.bounds(plan)
	var cam = flat.camera
	var unit = surface.size.x / cam.size
	var dx = Vector2(cos(angle), sin(angle)) * unit
	var dz = Vector2( - sin(angle), cos(angle)) * unit
	var corner = cam.unproject_position(Vector3(box.position.x, flat.floor_y(), box.position.y))
	var font = ThemeDB.fallback_font
	for i in range(plan.tiles.length()):
		if plan.tiles[i] != "1": continue
		var cell = I.L.cell(i)
		var p = corner + dx * (cell.x - box.position.x) + dz * (cell.y - box.position.y)
		var poly = PackedVector2Array([p, p + dx, p + dx + dz, p + dz])
		var tint = Color("ffc35e88") if i == int(plan.get("entry_index", I.L.GATE)) else Color("24baad33")
		if not plan.floor.has(str(i)): surface.draw_colored_polygon(poly, tint)
		for j in range(4):
			var a = poly[j]
			var b = poly[(j + 1) % 4]
			var edge = cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][j]
			var outer = not I.L.has(plan, edge.x, edge.y)
			surface.draw_line(a, b, Color("83f6d5") if outer else Color("123b4999"), 2.4 if outer else 1.15, true)

	for id in plan.edges:
		var r = I.segment(id)
		var mid = cam.unproject_position(Vector3(r.get_center().x, flat.floor_y(), r.get_center().y))
		var half = (dx if id.begins_with("h") else dz) * 0.5
		var thick = maxf(4, unit * 0.14)
		if plan.edges[id] == "door":
			var hinge = mid - half
			var normal = half.rotated( - PI / 2) * 1.7
			surface.draw_line(hinge, hinge + normal, Color("ffc363"), thick * 0.68, true)
			surface.draw_arc(hinge, normal.length(), normal.angle(), normal.angle() + PI / 2, 18, Color("ffd58a"), 1.8, true)
			for end in [-1, 1]:
				surface.draw_circle(mid + half * end, thick * 0.6, Color("ffc363"))
		else:
			surface.draw_line(mid - half, mid + half, Color("193849"), thick + 2, true)
			surface.draw_line(mid - half, mid + half, Color("8bdefa" if plan.edges[id] == "window" else "fff1d1"), thick, true)
	for axis in [0, 1]:
		var step = dx if axis == 0 else dz
		var side = dz if axis == 0 else dx
		for i in range(int(box.size[axis])):
			var pos = corner + step * (i + 0.5) - side.normalized() * 14
			surface.draw_string(font, pos + Vector2(-12, 5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 14, Color("b6eadf"))
	if minf(corner.x, corner.x + dx.x * box.size.x + dz.x * box.size.y) < 195: return
	var caption = "%d × %d м   •   %d м²" % [box.size.x, box.size.y, plan.tiles.count("1")]
	surface.draw_string(font, Vector2(14, 29), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("a8f2dc"))
	surface.draw_string(font, Vector2(14, 54), "1 клетка = 1 м²", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("e3efed"))
	surface.draw_string(font, Vector2(14, 80), "Проведи для сдвига", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("acced3"))

func camera_update():
	if not is_instance_valid(flat) or surface.size.y < 1: return
	var cam = flat.camera
	var aspect = surface.size.x / surface.size.y
	var w = I.span(n, flat.plan)
	var d = I.depth(n, flat.plan)
	if flat.plan.has("tiles"):
		var box = I.L.bounds(flat.plan)
		w = box.size.x
		d = box.size.y
	var horiz = w * abs(cos(angle)) + d * abs(sin(angle))
	var depth = d * abs(cos(angle)) + w * abs(sin(angle))
	cam.size = maxf(horiz + 1.1, (depth * sin(tilt) + 2.45 * cos(tilt) + 0.45) * aspect) * scale_view
	if in_plan(): cam.size = maxf(horiz * surface.size.x / maxf(1, surface.size.x - 54), depth * surface.size.x / maxf(1, surface.size.y - 48)) * scale_view
	cam.position = center + Vector3(sin(angle) * cos(tilt), sin(tilt), cos(angle) * cos(tilt)) * 40
	if is_equal_approx(tilt, PI / 2):
		cam.look_at(center, Vector3.FORWARD.rotated(Vector3.UP, angle))
	else: cam.look_at(center)
	surface.queue_redraw()
	flat.reveal(high, angle)

var last_geometry := []

func geometry_inputs() -> Array:
	var key := str(int(n))
	return [g.me.get("finish", 0), I.compact(g.me, n),
		g.me.get("plans", {}).get(key, {}), g.me.get("layouts", {}).get(key, {}), g.me.get("plans", {}).get(str(n + I.UPPER_OFFSET), {}),
		g.me.get("layouts", {}).get(str(n + I.UPPER_OFFSET), {})]


func rebuild():
	var perf_started := Telemetry.span_start()
	_rebuild_profiled()
	Telemetry.span_end(&"resource_load", perf_started)

func _rebuild_profiled():
	clear_marks()
	run_start = null
	var parent = surface.get_parent()
	var pos = I.entry(I.design(g.me, I.active_address(g.me)))
	if is_instance_valid(flat):
		if flat.actor and flat.actor.rotation.x == 0: pos = Vector2(flat.actor.position.x, flat.actor.position.z)
		if flat.return_spot != null: pos = Vector2(flat.return_spot.x, flat.return_spot.z)
	else:
		flat = Flat.new()
		parent.add_child(flat)
		parent.move_child(flat, 0)
		flat.external = true
		flat.used.connect(finish_task)
		flat.floor_arrived.connect(floor_transition_done)
	flat.setup(g, n, g.me.finish, true)
	last_geometry = geometry_inputs().duplicate(true)
	var look: String = g.character_key(g.me, int(g.latest.get("minutes", 0)))
	if last_look != "" and look != last_look: flat.refresh_actor()
	last_look = look
	# Children under the old geometry have been released; rebuild only
	# their placement caches, never the viewport used by the overlay.
	guest_flat = null
	remote_flat = null
	flat.custom_minimum_size = Vector2.ZERO
	flat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flat.mouse_filter = MOUSE_FILTER_IGNORE
	var goal = Vector2i((pos * 4).round())
	if flat.nav.region.has_point(goal) and not flat.nav.is_point_solid(goal) and not flat.nav.get_id_path(Vector2i(I.entry(flat.plan) * 4), goal).is_empty():
		flat.actor.position = Vector3(goal.x * 0.25, flat.floor_y() + 0.1, goal.y * 0.25)
	else:
		var entry := Vector2(I.entry(flat.plan))
		flat.actor.position = Vector3(entry.x, flat.floor_y() + 0.1, entry.y)
	flat.actor.visible = mode == "live"
	item = ""
	tool = ""
	camera_update()
	menu()

func clear(box):
	if box == bottom:
		pending_catalog_icons.clear()
		stock_open = false
		if is_instance_valid(catalog_tools): catalog_tools.hide()
		trim_previews.call_deferred()
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func btn(box, title, fn, hot = false):
	var b = Button.new()
	b.custom_minimum_size = Vector2(64, 51 if box == top else 74)
	var interaction_id := int(hot) + 2 * int(box == top)
	if not card_interactions.has(interaction_id):
		var style := StyleBoxFlat.new()
		style.bg_color = Color("ffd69c" if hot else "192c38")
		style.set_corner_radius_all(12)
		style.content_margin_left = 8 if box == top else 13
		style.content_margin_right = 8 if box == top else 13
		var hover_skin := style.duplicate() as StyleBoxFlat
		hover_skin.bg_color = Color("ffe4bb" if hot else "325364")
		var pressed_skin := style.duplicate() as StyleBoxFlat
		pressed_skin.bg_color = Color("f5bb77" if hot else "274555")
		card_interactions[interaction_id] = [style, hover_skin, pressed_skin]
	# Batch layout/theme changes before attachment. Live overrides each
	# invalidate the ribbon and reshape the Cyrillic price labels.
	b.begin_bulk_theme_override()
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", card_interactions[interaction_id][0])
	b.add_theme_stylebox_override("hover", card_interactions[interaction_id][1])
	b.add_theme_stylebox_override("pressed", card_interactions[interaction_id][2])
	b.add_theme_color_override("font_color", Color("101d26" if hot else "f5f4eb"))
	b.add_theme_color_override("font_hover_color", Color("101d26" if hot else "ffffff"))
	b.add_theme_color_override("font_pressed_color", Color("101d26" if hot else "ffffff"))
	b.end_bulk_theme_override()
	b.pressed.connect(fn)
	box.add_child(b)
	b.text = title
	return b

var fine = false
var run_start = null
var run_length = 3
var gap = false
var hinged = false
var marks = []
var run_command = ""

func clear_marks():
	for m in marks:
		if is_instance_valid(m): m.queue_free()
	marks.clear()
	run_command = ""

func blueprint():
	stop_glide()
	angle = 0
	tilt = PI / 2 if flat.plan.has("tiles") else 1.55
	high = false
	camera_update()

func resize_run(delta):
	run_length = clampi(run_length + delta, 2, 19)
	menu()

func direction(v):
	if flat.plan.has("tiles") and not in_plan(): blueprint()
	vertical = v
	if tool not in ["run", "shift"]:
		source_edge = ""
		tool = "wall"
	menu()

func axes():
	btn(bottom, "Горизонталь", direction.bind(false), not vertical and tool in ["run", "wall", "shift"])
	btn(bottom, "Вертикаль", direction.bind(true), vertical and tool in ["run", "wall", "shift"])

func toggle_door():
	hinged = not hinged
	gap = hinged
	menu()

func toggle_gap():
	gap = not gap or hinged
	hinged = false
	menu()

func show_run():
	clear_marks()
	var count = run_length - int(gap)
	var cut = floori(run_length * 0.5) if gap else -1
	note.text = "Коснитесь начала • %d м • панелей %d из %d" % [run_length, count, Supplies.count(g.me, "wall")]
	if hinged: note.text += " • дверей в запасе %d" % Supplies.count(g.me, "door")
	if run_start == null: return
	var along_z = world_vertical()
	var x = roundi(run_start.x) if along_z else floori(run_start.x)
	var z = floori(run_start.y) if along_z else roundi(run_start.y)
	if in_plan():
		var direction = Vector3(0, 0, 1) if vertical else Vector3(1, 0, 0)
		direction = direction.rotated(Vector3.UP, angle)
		if direction.x < - 0.5: x -= run_length - 1
		if direction.z < - 0.5: z -= run_length - 1
	var axis = "v" if along_z else "h"
	var cmd = "build:%s:%s:%d:%d:%d:%d" % ["door_run" if hinged else "run", axis, x, z, run_length, cut]
	var check = I.run_wall(g.me.duplicate(true), cmd.split(":"))
	if check == "Перегородка установлена":
		if hinged and Supplies.count(g.me, "door") < 1: check = "Купите дверной блок в телефоне"
		elif count <= Supplies.count(g.me, "wall"): run_command = cmd
		else: check = "Не хватает панелей"
	for j in range(run_length):
		var r = I.segment("%s,%d,%d" % [axis, x + (0 if along_z else j), z + (j if along_z else 0)])
		if not flat.plan.has("tiles") and along_z and x == 3 and z + j < 2: r.position.x = 2.58
		var c = r.get_center()
		marks.append(flat.block(c.x, flat.floor_y() + 0.27, c.y, r.size.x, 0.05 if j == cut else 0.54, r.size.y, "ffc36a" if j == cut else ("53df9a" if run_command != "" else "ed6554")))
	note.text = "%d м • %d панелей • " % [run_length, count] + ("Зелёный контур готов к установке" if run_command != "" else check)

func place_run():
	if run_command != "" and not busy(): send(run_command)

var trim_index = 0
func next_trim():
	trim_index = (trim_index + 1) % 3
	menu()

func has_floor_switch() -> bool:
	return flat.physical_levels() or (n >= 30 and g.latest.get("estate", {}).get(str(n), {}).get("upper", false))

func sync_floor_controls() -> void:
	if not is_instance_valid(floor_switch) or not is_instance_valid(current_floor_label):
		return
	# Walkable houses switch when the actor reaches the landing. Legacy
	# houses have no physical transition callback and take the server ACK.
	var level := int(flat.floor_index) if flat.physical_levels() else int(g.me.get("upstairs", false))
	var target := "1 этаж ↓" if level == 1 else "2 этаж ↑"
	if floor_switch.text != target:
		floor_switch.text = target
		current_floor_label.text = "Текущий этаж: %d" % (level + 1)

func add_floor_controls() -> void:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 1)
	top.add_child(group)
	current_floor_label = Label.new()
	current_floor_label.name = "CurrentFloor"
	current_floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_floor_label.add_theme_font_size_override("font_size", 13)
	group.add_child(current_floor_label)
	floor_switch = btn(group, "", climb_house, true)
	floor_switch.name = "FloorSwitch"
	floor_switch.custom_minimum_size = Vector2(108, 49)
	sync_floor_controls()

func menu():
	floor_switch = null
	current_floor_label = null
	clear(top)
	clear(bottom)
	bottom.get_parent().scroll_horizontal = 0
	btn(top, "Строить" if mode == "live" else "Жить", change.bind("build" if mode == "live" else "live"), true)
	if mode != "live":
		btn(top, "Телефон", g.open_mobile)
		btn(top, "Отменить", send.bind("build:undo"))
		btn(top, "Повтор", send.bind("build:redo"))
	else:
		btn(top, "Телефон", g.open_mobile)
		if has_floor_switch():
			add_floor_controls()
		else: btn(top, "Карта", g.show_map)
		if not flat.plan.get("compact", false): btn(top, "Новый дом", renew, true)
	top.add_spacer(false)
	clock_label = Label.new()
	top.add_child(clock_label)
	clock_label.add_theme_font_size_override("font_size", 16)
	top.add_spacer(false)
	btn(top, "↶", turn.bind(-1))
	btn(top, "↷", turn.bind(1))
	btn(top, "−", zoom.bind(1.18))
	btn(top, "+", zoom.bind(0.84))
	btn(top, "Обзор", overview_camera)
	if in_plan(): btn(top, "×2", double_scale)
	else: btn(top, "Стены ↓" if high else "Стены ↑", toggle_walls)
	btn(top, "На улицу" if n > 5 else "В подъезд", leave)
	btn(top, "Меню", g.exit_world)
	if item != "":
		piece_menu()
	elif mode == "live":
		rooms_menu()
	else:
		if tool != "run": btn(bottom, "3D" if in_plan() else "План", switch_view)
		if tool != "run": btn(bottom, "Мебель", change.bind("furniture"), mode == "furniture")
		if tool != "run" and mode != "build": btn(bottom, "Техника", change.bind("devices"), mode == "devices")
		if tool != "run" and mode != "build": btn(bottom, "Стены", change.bind("build"), mode == "build")
		if tool != "run": btn(bottom, "Отделка", change.bind("finish"), mode == "finish")
		if mode == "build" and tool == "run":
			btn(bottom, "Назад", choose.bind("run"))
			btn(bottom, "−", resize_run.bind(-1))
			btn(bottom, "%d м +" % run_length, resize_run.bind(1))
			axes()
			btn(bottom, "Проём", toggle_gap, gap and not hinged)
			btn(bottom, "С дверью", toggle_door, hinged)
			btn(bottom, "Готово", place_run, true)
			show_run()
		elif mode == "build":
			axes()
			btn(bottom, "Дверь", choose.bind("door"), tool == "door")
			if tool in ["door", "window"]:
				btn(bottom, ["Дуб", "Белая", "Стекло"][trim_index] if tool == "door" else ["Подоконник", "Шторы", "Жалюзи"][trim_index], next_trim, true)
			btn(bottom, "Перегородка", choose.bind("run"))
			for key in ["window", "shift", "remove"]:
				btn(bottom, {"wall": "Стена", "door": "Дверь", "window": "Окно", "remove": "Снести", "shift": "Перенести"}[key], choose.bind(key), tool == key)
			note.text = "Стена 1 м • выберите направление и коснитесь линии сетки. Для длинной стены — Перегородка."
		elif mode == "finish":
			for key in ["paint", "floor"]:
				btn(bottom, "Стены" if key == "paint" else "Пол", choose.bind(key), tool == key)
			for i in range(I.COLORS.size()):
				var b = btn(bottom, "✓" if i == color_index else "", tint.bind(i))
				b.get_theme_stylebox("normal").bg_color = Color((I.FLOORS if tool == "floor" else I.COLORS)[i])
			note.text = ("Плитка" if color_index in [3, 4, 5, 8, 9] else "Ламинат") + " • коснитесь пола комнаты" if tool == "floor" else "Обои • коснитесь участка стены"
		else:
			if mode == "furniture":
				btn(bottom, "Предметы", all_items)
			if flat.plan.has("tiles"): btn(bottom, "Купить", catalog, true)
			btn(bottom, "Склад", warehouse)
			if flat.plan.has("tiles"):
				note.text = "Купить → выбрать предмет → коснуться пола → подтвердить покупку"
			var locations = {} if flat.plan.has("tiles") else I.locations(g.me)
			for k in ([] if flat.plan.has("tiles") else I.ITEMS):
				if (mode == "devices") != (k in ["washer", "tv", "coffee", "lamp", "pc", "oven", "micro", "hood", "kettle", "pendant", "switcher", "vacuum"]): continue
				var cost = "%d ₽" % I.ITEMS[k][1]
				if g.me.get("furniture", {}).has(k): cost = "В квартире" if locations.has(k) else "На складе"
				var b = btn(bottom, I.ITEMS[k][0] + "\n" + cost, select.bind(k))
				b.icon = icon_for(k)
			if not flat.plan.has("tiles"): note.text = "Выберите покупку или нажмите на мебель в квартире, чтобы её передвинуть"
	if tool == "shift":
		note.text = "Выберите стену, дверь или окно, затем новое место" if source_edge == "" else "Нажмите на новое место • перенос бесплатный"
	if tool in ["wall", "door", "window", "floor", "paint"]:
		var material = Supplies.need("build:%s:h:0:0:%d" % [tool, color_index])
		note.text = "%s • запас %d • нужно 1 • " % [Supplies.GOODS[material][0], Supplies.count(g.me, material)] + ("коснитесь пола" if tool in ["wall", "floor"] else "коснитесь стены")
		if tool == "door" and flat.plan.has("tiles"): note.text = "Дверей %d • коснитесь стены или линии в проёме" % Supplies.count(g.me, "door")
		if tool == "wall": note.text = ("Вертикаль" if vertical else "Горизонталь") + " • коснитесь линии сетки • панелей %d" % Supplies.count(g.me, "wall")
		if Supplies.count(g.me, material) == 0: note.text = "Нет в запасе • " + Supplies.GOODS[material][0] + " • Телефон → Строймагазин"
	if tool == "floor" and flat.plan.has("tiles"):
		note.text = ["Ламинат", "Ламинат", "Ламинат", "Плитка", "Плитка", "Плитка", "Паркет", "Линолеум", "Плитка", "Плитка"][color_index] + " • " + note.text + " • 1 м²"
	if tool == "paint": note.text = ("Краска" if color_index < 5 else "Обои в полоску") + " • " + note.text
	if status != "":
		note.text = status
		status = ""

var stock_open = false

func warehouse():
	clear(bottom)
	stock_open = true
	bottom.get_parent().scroll_horizontal = 0
	btn(bottom, "Назад", menu)
	var stock = Supplies.available(g.me)
	var free = I.available(g.me)
	var total = 0
	for k in stock:
		total += stock[k]
		var b = btn(bottom, Supplies.GOODS[k][0] + "\n× %d" % stock[k], use_supply.bind(k))
		b.set_meta("supply", k)
		b.icon = preload("res://material_art.gd").product(k)
		b.add_theme_constant_override("icon_max_width", 46)
	for k in free:
		var b = btn(bottom, I.name_of(k) + "\nПоставить", select.bind(k))
		b.set_meta("instance", k)
		b.icon = icon_for(k)
	note.text = "На складе • вещей %d • материалов %d шт." % [free.size(), total] if total + free.size() > 0 else "Склад пуст • заказы доступны в телефоне"
	for addr in I.locations(g.me).values():
		if int(addr) != n:
			btn(bottom, "Другие квартиры", other_homes)
			break

func other_homes():
	clear(bottom)
	btn(bottom, "Назад", warehouse)
	var placed = I.locations(g.me)
	for k in placed:
		if int(placed[k]) == n: continue
		btn(bottom, I.name_of(k) + "\nКв. №" + str(placed[k]), select.bind(k))
	note.text = "При установке вещь переместится из указанной квартиры"

func use_supply(k):
	if busy() or Supplies.count(g.me, k) < 1: return
	if k == "color":
		change("furniture")
		all_items()
		note.text = "Выберите установленную вещь → Цвет или Материал"
		return
	if k in ["wood", "tile", "paint"]:
		color_index = 3 if k == "tile" else 0
		change("finish")
		if k == "paint": choose("paint")
	else:
		change("build")
		choose(k)

func catalog(group = 0):
	catalog_group = clampi(group, 0, CATALOG_GROUPS.size() - 1)
	catalog_query = ""
	catalog_page = 0
	ensure_catalog_tools()
	catalog_search.clear()
	draw_catalog()

func ensure_catalog_tools():
	if is_instance_valid(catalog_tools): return
	catalog_tools = HBoxContainer.new()
	deck.add_child(catalog_tools)
	deck.move_child(catalog_tools, note.get_index())
	catalog_search = LineEdit.new()
	catalog_search.placeholder_text = "Найти мебель"
	catalog_search.clear_button_enabled = true
	catalog_search.max_length = 48
	catalog_search.custom_minimum_size.y = 48
	catalog_search.size_flags_horizontal = SIZE_EXPAND_FILL
	catalog_tools.add_child(catalog_search)
	catalog_search.text_submitted.connect(search_catalog)
	catalog_search.text_changed.connect(func(value):
		if value.is_empty() and not catalog_query.is_empty(): search_catalog(""))
	btn(catalog_tools, "Найти", func(): search_catalog(catalog_search.text)).custom_minimum_size.y = 48
	catalog_sort = OptionButton.new()
	for caption in ["Категория", "Дешевле", "Дороже", "По названию"]: catalog_sort.add_item(caption)
	catalog_sort.custom_minimum_size.y = 48
	catalog_tools.add_child(catalog_sort)
	catalog_sort.item_selected.connect(func(order):
		catalog_order = order
		catalog_page = 0
		draw_catalog())

func search_catalog(value):
	catalog_query = value.strip_edges().to_lower().replace("ё", "е")
	catalog_page = 0
	catalog_search.release_focus()
	draw_catalog()

func catalog_price(k):
	var lowest := 0
	for index in I.Styles.NAMES.size():
		var variant_id = I.variant(k, index)
		if I.next_item(g.me, variant_id).is_empty(): continue
		var amount: int = I.price(variant_id)
		if lowest == 0 or amount < lowest: lowest = amount
	return lowest

func draw_catalog():
	clear(bottom)
	catalog_tools.show()
	bottom.get_parent().scroll_horizontal = 0
	btn(bottom, "Назад", menu)
	if catalog_query.is_empty():
		for j in CATALOG_GROUPS.size():
			btn(bottom, ("✓ " if j == catalog_group else "") + CATALOG_LABELS[j], catalog.bind(j), j == catalog_group)
	var offers := []
	var groups = [catalog_group] if catalog_query.is_empty() else range(CATALOG_GROUPS.size())
	for group in groups:
		for k in CATALOG_GROUPS[group] + I.ADDITIONS[CATALOG_EXTRA_ROOMS[group]]:
			var name_text: String = I.name_of(k)
			if not catalog_query.is_empty() and not name_text.to_lower().replace("ё", "е").contains(catalog_query):
				continue
			var price = catalog_price(k)
			if price > 0: offers.append([k, name_text, price, group])
	if catalog_order == 1: offers.sort_custom(func(left, right): return (left[2] < right[2]) if left[2] != right[2] else left[0] < right[0])
	if catalog_order == 2: offers.sort_custom(func(left, right): return (left[2] > right[2]) if left[2] != right[2] else left[0] < right[0])
	if catalog_order == 3: offers.sort_custom(func(left, right): return left[1] < right[1])
	if offers.is_empty():
		note.text = "Ничего не найдено • попробуйте другое название"
		return
	var pages := ceili(float(offers.size()) / CATALOG_PAGE_SIZE)
	if catalog_page > 0: btn(bottom, "‹ Страница", catalog_turn.bind(-1))
	for offer in offers.slice(catalog_page * CATALOG_PAGE_SIZE, (catalog_page + 1) * CATALOG_PAGE_SIZE):
		var b = btn(bottom, "%s\nот %d ₽" % [offer[1], offer[2]], variants.bind(offer[0], offer[3]))
		set_catalog_icon(b, offer[0])
		b.set_meta("catalog_item", offer[0])
		b.set_meta("catalog_price", offer[2])
	if catalog_page + 1 < pages: btn(bottom, "Страница ›", catalog_turn.bind(1))
	note.text = "Мебель • %d предложений • %d/%d • покупка после подтверждения" % [offers.size(), catalog_page + 1, pages]

func catalog_turn(step):
	catalog_page += step
	draw_catalog()

func variants(k, group):
	clear(bottom)
	bottom.get_parent().scroll_horizontal = 0
	btn(bottom, "Назад", draw_catalog if is_instance_valid(catalog_tools) else catalog.bind(group))
	for i in range(5):
		var id = I.next_item(g.me, I.variant(k, i))
		if id == "": continue
		var b = btn(bottom, I.Styles.NAMES[i] + "\n%d ₽" % I.price(id), select.bind(id))
		b.icon = icon_for(id)
	note.text = I.name_of(k) + " • выберите вариант, затем место"

func set_catalog_icon(card: Button, key: String) -> void:
	if previews.has(I.variant(key, I.style(key))):
		card.icon = icon_for(key)
		return
	if catalog_placeholder == null:
		catalog_placeholder = ImageTexture.create_from_image(Image.create_empty(52, 52, false, Image.FORMAT_RGBA8))
	card.icon = catalog_placeholder
	pending_catalog_icons.append([card, key])
	catalog_preview_delay = 2

func advance_catalog_preview() -> void:
	if pending_catalog_icons.is_empty() or not is_visible_in_tree(): return
	# Draw the catalog before starting cold preview generation, then build
	# one new 3D preview per frame. clear(bottom) cancels retired cards.
	if catalog_preview_delay > 0:
		catalog_preview_delay -= 1
		return
	var pending = pending_catalog_icons.pop_front()
	var card := pending[0] as Button
	if is_instance_valid(card) and card.get_parent() == bottom:
		card.icon = icon_for(pending[1])
		trim_previews()

const PREVIEW_CACHE_LIMIT = 24
var previews = {}
var preview_order = []

func trim_previews():
	# ViewportTexture needs its viewport to stay alive while a button uses it.
	var visible = {}
	for child in bottom.get_children():
		if child is Button and child.icon != null:
			visible[child.icon] = true
	for key in preview_order.duplicate():
		if previews.size() <= PREVIEW_CACHE_LIMIT: break
		var vp = previews[key]
		if visible.has(vp.get_texture()): continue
		previews.erase(key)
		preview_order.erase(key)
		vp.queue_free()

func icon_for(k):
	# An inventory serial changes ownership/placement, not appearance.
	var key = I.variant(k, I.style(k))
	if previews.has(key):
		preview_order.erase(key)
		preview_order.append(key)
		return previews[key].get_texture()
	var vp = SubViewport.new()
	vp.size = Vector2i(52, 52)
	vp.transparent_bg = true
	vp.own_world_3d = true
	add_child(vp)
	previews[key] = vp
	preview_order.append(key)
	var cam = Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = I.preview_size(k)
	cam.position = Vector3(2, 2.4, 4)
	cam.look_at(Vector3(0, 0.36 if I.base(k) in ["rug", "mat", "runner"] else 0.91, 0))
	cam.environment = flat.camera.environment
	var group = Node3D.new()
	vp.add_child(group)
	var old = flat.stage
	flat.stage = group
	I.model(flat, k, 0, 0, false)
	flat.stage = old
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return vp.get_texture()

func rooms_menu():
	clear(bottom)
	btn(bottom, "Гардероб", func():
		g.open_mobile()
		g.mobile.clothes())
	btn(bottom, "Мыть пол • грязь %d%%" % I.Dream.dirt(g.me), mop)
	if flat.plan.has("tiles"):
		btn(bottom, "Обустроить", change.bind("furniture"), true)
		btn(bottom, "В квартире", all_items)
		btn(bottom, "Квартира", g.real_estate.bind(n, false))
		note.text = "%d м²  •  Коснитесь предмета для действия или пола для ходьбы" % flat.plan.tiles.count("1")
		if flat.physical_levels(): note.text = "%d этаж  •  " % (flat.floor_index + 1) + note.text
		return
	for i in range(flat.rooms.size()): btn(bottom, flat.rooms[i], go_room.bind(i))
	light_mode_button = btn(bottom, LIGHT_MODES[clampi(int(g.me.get("lighting", 0)), 0, 2)], send.bind("home_light"))
	btn(bottom, "Санузел", go_room.bind(-1))
	btn(bottom, "Квартира", g.real_estate.bind(n, false))
	note.text = H.unit(n) + "   •   Коснитесь комнаты, предмета или пола. Проведите пальцем для поворота."

func go_room(i):
	if busy(): return
	room = i
	stop_glide()
	var goal = Vector3(5 + 4 * i, 0.65, - 0.7)
	if i == -1: goal.x = 1.35
	if i >= 2 and flat.plan.get("compact", false): goal = Vector3(3.65 if i == 2 else 9.0, 0.65, 5.15)
	glide = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	glide.tween_method(focus_room.bind(center, goal, scale_view), 0.0, 1.0, 0.52)
	if i == -1: flat.route(Vector2(1.25, 0.25))
	else: flat.visit(i)
	actions(i)

func focus_room(t, start, end, zoom_from):
	center = start.lerp(end, t)
	scale_view = lerpf(zoom_from, 0.57, t)
	camera_update()

func overview():
	reset_camera()
	rooms_menu()

func actions(i):
	clear(bottom)
	btn(bottom, "Все комнаты", overview)
	var keys = I.tasks(n, maxi(0, i))
	if i < 0: keys = ["wash", "toilet"]
	else:
		keys.erase("wash")
		keys.erase("toilet")
	for k in keys:
		var title = I.EXTRA.get(k, I.Life.VERBS.get(k, k))
		if k in ["cook", "soup"]: title += "\n%d ₽" % g.latest.prices[k]
		btn(bottom, title, perform.bind(i, k, ""))
	note.text = "Санузел" if i < 0 else flat.rooms[i]

func busy():
	return sequence >= 0 or pending != "" or not g.queue.is_empty() or g.moving()

func perform(i, key, k):
	if busy(): return
	i = maxi(i, 0)
	if not flat.perform(i, key, k):
		note.text = "Путь закрыт"
		return
	pending = "flat:%d:%d:%s:%s" % [n, i, "do" if k == "" else "use", key]
	note.text = "Выполняется • " + (I.ITEMS[k][2] if k != "" else I.EXTRA.get(key, I.Life.VERBS.get(key, key)))

var task_ready = false

func cancel_local_task() -> bool:
	# Once queued, an action belongs to the host transaction and cannot
	# be cancelled locally. Only abort the walking/animation prelude.
	if pending.is_empty() or sequence >= 0 or not is_instance_valid(flat) or flat.climb_target >= 0: return false
	pending = ""
	task_ready = false
	flat.cancel_task()
	note.text = "Действие отменено"
	return true

func finish_task():
	task_ready = not pending.is_empty()
	flush_task()

func flush_task():
	if not task_ready or sequence >= 0 or not g.queue.is_empty() or g.moving(): return
	task_ready = false
	var cmd = pending
	pending = ""
	send(cmd)

func send(cmd):
	Telemetry.marker(&"household_action")
	var perf_started := Telemetry.span_start()
	_send_profiled(cmd)
	Telemetry.span_end(&"ui", perf_started)

func _send_profiled(cmd):
	if busy(): return
	sequence = int(g.me.seq) + 1
	g.command(cmd)

func leave():
	if busy(): return
	if flat.physical_levels() and flat.floor_index > 0:
		climb_house()
		return
	g.command("leave_flat" if n > 5 else "old_lobby")

func floor_transition_done(level: int):
	center.y = flat.floor_y() + 0.64
	var focus: Vector2 = I.L.bounds(flat.plan).get_center()
	center.x = focus.x
	center.z = focus.y
	camera_update()
	menu()
	if is_instance_valid(guest):
		guest.visible = guest.get_meta("flat_placed", false) and int(guest.get_meta("floor_level", -1)) == level
	for member in family_models:
		member.visible = member.get_meta("flat_placed", false) and absf(member.position.y - flat.floor_y() - 0.1) <= I.FLOOR_HEIGHT * 0.52
	remote_signature = ""
	finish_task()

func climb_house():
	if busy(): return
	if flat.physical_levels():
		var target := 1 - int(flat.floor_index)
		if not flat.climb_to(target):
			note.text = "Проход к лестнице перекрыт"
			return
		pending = "flat:%d:%d:level:stairs" % [n, target]
		note.text = "По лестнице…"
		return
	var veil = ColorRect.new()
	veil.color = Color("0c2234db")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var steps = preload("res://stairs.gd").new()
	veil.add_child(steps)
	steps.position = Vector2((size.x - 500) / 2, (size.y - 380) / 2)
	steps.floors = 2
	steps.level = 2 if g.me.get("upstairs", false) else 1
	steps.target = 3 - int(steps.level)
	steps.reached.connect( func(_floor):
		veil.queue_free()
		send("house_stairs"))

var last_upper = false
var last_stock = []
var last_clock = []
const Neighbours = preload("res://residents.gd")
var guest
var guest_key = ""
var guest_flat
var guest_mode = ""
var guest_appearance := ""
var family_models = []
var family_signature = ""
var last_look = ""
var remote_players: Dictionary = {}
var remote_flat
var remote_signature := ""

func update_guest():
	var m = g.me.get("meeting", {})
	var id = m.get("id", "") if m.get("place", "") == "home" and m.get("until", 0) > g.latest.minutes else ""
	var h = g.me.get("household", {})
	var minute := int(g.latest.get("minutes", 0))
	var signature = ""
	if h:
		var members: Array = [h.other] + h.children
		signature = str([h.partner_active, members.map(func(member): return g.character_key(member, minute))])
	var visiting_style: Array = g.citizen_style(int(id)) if id != "" else []
	if id == guest_key and guest_flat == flat and guest_mode == mode and family_signature == signature and guest_appearance == str(visiting_style): return
	guest_mode = mode
	family_signature = signature
	guest_flat = flat
	guest_key = id
	guest_appearance = str(visiting_style)
	if is_instance_valid(guest):
		guest.hide()
		guest.queue_free()
	guest = null
	for model in family_models:
		if is_instance_valid(model):
			model.hide()
			model.queue_free()
	family_models.clear()
	if mode != "live": return
	var occupied = []
	if id != "":
		var i = int(id)
		guest = g.person(Neighbours.citizen(i)[0], Neighbours.look(i), visiting_style, Neighbours.age(i))
		position_member(guest, occupied)
	if h:
		for member in [h.other] + h.children:
			var age := g.CharacterAppearance.years(member, int(g.latest.minutes)) as int
			var model = g.person(member.name, int(member.look), member.style, age)
			position_member(model, occupied)
			family_models.append(model)

func update_remote_players():
	# Player snapshots carry room and appearance, not the independent flat
	# viewport's local route. Show arrival/presence without inventing movement.
	var here := {}
	var minute := int(g.latest.get("minutes", 0))
	if mode == "live":
		for player in g.latest.get("players", []):
			var id = player.get("id")
			if id != null and id != g.me.id and player.get("place") == "home" and player.get("room") == n:
				here[id] = [g.character_key(player, minute), I.active_floor(player)]
	var signature := str(here)
	if remote_flat == flat and remote_signature == signature: return
	remote_signature = signature
	var occupied := []
	for id in remote_players.keys():
		var actor = remote_players[id]
		if is_instance_valid(actor) and remote_flat == flat and here.has(id) and actor.get_meta("appearance") == here[id]:
			actor.visible = actor.get_meta("flat_placed", false) and actor.get_meta("floor_level", 0) == flat.floor_index
			if actor.visible: occupied.append(Vector2i((Vector2(actor.position.x, actor.position.z) * 4).round()))
			continue
		if is_instance_valid(actor):
			actor.hide()
			actor.queue_free()
		remote_players.erase(id)
	remote_flat = flat
	var locals := family_models.duplicate()
	locals.append_array([guest, flat.actor])
	for actor in locals:
		if is_instance_valid(actor) and actor.visible:
			occupied.append(Vector2i((Vector2(actor.position.x, actor.position.z) * 4).round()))
	for player in g.latest.get("players", []):
		var id = player.get("id")
		if not here.has(id) or remote_players.has(id): continue
		var years: int = g.CharacterAppearance.years(player, minute)
		var actor = g.person(player.get("name", ""), player.get("look"), player.get("style"), years, str(player.get("work_uniform", "")))
		actor.set_meta("appearance", here[id])
		position_member(actor, occupied, int(here[id][1]))
		remote_players[id] = actor

func position_member(model, occupied, level: int = -1):
	model.reparent(flat.stage, false)
	if level < 0: level = flat.floor_index
	if not flat.physical_levels(): level = 0
	var physical = flat.floor_nav[level]
	var active_plan = flat.top_plan if level else flat.ground_plan
	var start = Vector2i((I.entry(active_plan) * 4).round())
	for delta in [Vector2i(4, -4), Vector2i(4, 0), Vector2i(0, -4), Vector2i(-4, 0), Vector2i(-4, -4), Vector2i(4, 4), Vector2i(0, 4), Vector2i(-4, 4), Vector2i(1, 0), Vector2i.ZERO]:
		var goal = start + delta
		if goal in occupied: continue
		if physical.region.has_point(goal) and not physical.is_point_solid(goal) and not physical.get_id_path(start, goal).is_empty():
			model.position = Vector3(goal.x * 0.25, 0.1 + level * I.FLOOR_HEIGHT, goal.y * 0.25)
			model.set_meta("flat_placed", true)
			model.set_meta("floor_level", level)
			model.visible = level == flat.floor_index
			if level == flat.floor_index: occupied.append(goal)
			return
	model.hide()

func _process(_dt):
	if g.me.is_empty() or g.me.room != n or g.me.place != "home":
		_release_hidden_city()
		queue_free()
		return
	# Modulate/material changes have no dedicated signal. The cheap constant-
	# time guard also releases the gate if a future overlay gains transparency.
	_refresh_hidden_city()
	if task_ready: flush_task()
	var upper = g.latest.get("estate", {}).get(str(n), {}).get("upper", false)
	if upper != last_upper and mode == "live" and not busy():
		last_upper = upper
		menu()
	var completed: bool = sequence >= 0 and (g.me.seq >= sequence or g.latest.get("rejected_seq") == sequence)
	if completed: sequence = -1
	# Compare only render inputs; needs, money and action records do not
	# invalidate the room. Keep cosmetic refreshes separate from topology.
	if not busy():
		var geometry := geometry_inputs()
		if last_geometry != geometry:
			var previous: String = tool
			var planned := I.design(g.me, I.active_address(g.me)) as Dictionary
			if planned.get("tiles", "") != flat.plan.get("tiles", "") or planned.get("compact", false) != flat.plan.get("compact", false): reset_camera()
			rebuild()
			if previous != "":
				var needed = "wall" if previous == "run" else Supplies.need("build:%s:h:0:0:%d" % [previous, color_index])
				if needed == "" or Supplies.count(g.me, needed) > 0:
					tool = previous
					menu()
		var appearance: String = g.character_key(g.me, int(g.latest.get("minutes", 0)))
		if last_look != appearance:
			flat.refresh_actor()
			last_look = appearance
		flat.refresh_room_state()
	if is_instance_valid(light_mode_button):
		var label: String = LIGHT_MODES[clampi(int(g.me.get("lighting", 0)), 0, 2)]
		if light_mode_button.text != label: light_mode_button.text = label
	if completed:
		var confirmed_level := I.active_floor(g.me)
		if flat.physical_levels() and flat.floor_index != confirmed_level:
			# A failed host save can reject a completed local movement.
			flat.set_floor_view(confirmed_level)
			var entry: Vector2 = I.entry(flat.plan)
			flat.actor.position = Vector3(entry.x, flat.floor_y() + 0.1, entry.y)
			center.y = flat.floor_y() + 0.64
			camera_update()
			menu()
		note.text = g.me.msg
	sync_floor_controls()
	update_guest()
	update_remote_players()
	move_family(_dt)
	var supplies = g.me.get("supplies", {})
	var furniture = g.me.get("furniture", {})
	if last_stock.is_empty() or supplies != last_stock[0] or furniture != last_stock[1]:
		last_stock = [supplies.duplicate(), furniture.duplicate()]
		if mode != "live" and sequence < 0:
			if stock_open: warehouse()
			else: menu()
	var cash = int(g.me.cash)
	var minute = int(g.latest.minutes)
	if last_clock.is_empty() or cash != last_clock[0] or minute != last_clock[1]:
		last_clock = [cash, minute]
		clock_label.text = "%d ₽  •  %02d:%02d" % [cash, int(minute / 60) % 24, minute % 60]
	advance_catalog_preview()

func change(next):
	if busy(): return
	var transition = (mode == "live") != (next == "live")
	mode = next
	if transition and flat.plan.has("tiles"): reset_camera()
	rebuild()
	if mode == "finish": choose("floor")

func toggle_walls():
	high = not high
	camera_update()
	var msg = note.text
	menu()
	note.text = msg

func turn(dir):
	stop_glide()
	angle += dir * (PI / 2 if in_plan() else PI / 4)
	camera_update()
	if in_plan() and tool in ["run", "wall", "shift"]: menu()

func double_scale():
	scale_view = 0.5
	camera_update()

func zoom(factor):
	stop_glide()
	scale_view = clampf(scale_view * factor, 0.28, 1.8)
	camera_update()

func choose(k):
	clear_marks()
	run_start = null
	source_edge = ""
	tool = "" if tool == k else k
	if tool in ["run", "door"] and not in_plan(): blueprint()
	menu()

func world_vertical():
	return vertical != (in_plan() and abs(sin(angle)) > 0.5)

func flip():
	vertical = not vertical
	menu()

func tint(i):
	color_index = i
	menu()

func mop():
	if busy(): return
	if I.Dream.dirt(g.me) == 0:
		note.text = "Пол чистый"
		return
	flat.doing = "mop"
	flat.target = ""
	flat.path.clear()
	pending = "flat:%d:%d:mop:floor" % [n, flat.floor_index]
	note.text = "Моем пол…"

func use_item(k, verb):
	if busy(): return
	if not flat.perform(0, verb, k):
		note.text = "Подход перекрыт"
		return
	pending = "flat:%d:%d:interact:%s.%s" % [n, flat.floor_index, k, verb]
	note.text = "Выполняется • " + I.title(verb)

func select(k):
	if busy(): return
	if mode == "live":
		clear(bottom)
		btn(bottom, "Назад" if flat.plan.has("tiles") else "Комнаты", rooms_menu)
		var wear = int(g.me.get("wear", {}).get(k, 0))
		if wear > 0: btn(bottom, "Ремонт • %d ₽" % I.repair_cost(k, wear), send.bind("flat:%d:%d:repair:%s" % [n, flat.floor_index, k]))
		for verb in ([] if wear >= 100 else I.USES[I.base(k)]):
			var title = I.title(verb)
			if verb == "lamp" and g.me.get("light", false): title = "Выключить свет"
			if verb in ["pasta", "oven"]: title += "\n%d ₽" % g.latest.prices.soup
			if verb in ["cook", "soup"]: title += "\n%d ₽" % g.latest.prices[verb]
			btn(bottom, title, use_item.bind(k, verb), verb == I.USES[I.base(k)][0])
		note.text = I.name_of(k) + (" • поломка" if wear >= 100 else " • износ %d%%" % wear)
		return
	item = k
	tool = ""
	candidate = flat.layout.get(k, [6.25, 3, 3] if I.kind(n) == 0 else [6, 1.25, 3]).duplicate()
	if flat.plan.has("tiles") and not flat.layout.has(k): candidate = [center.x, center.z, 0]
	menu()
	preview(Vector2(candidate[0], candidate[1]))

func snap():
	fine = not fine
	menu()
	preview(last_point)

func piece_menu():
	var owned = g.me.get("furniture", {}).has(item)
	var buy = not owned and I.product(item)
	btn(bottom, "Отмена", change.bind(mode))
	btn(bottom, "Повернуть", rotate_item)
	btn(bottom, "Без сетки" if fine else "Сетка 25 см", snap, fine)
	btn(bottom, "Купить • %d ₽" % I.price(item) if buy else "Поставить", commit, true)
	if flat.layout.has(item):
		btn(bottom, "Цвет", color_menu)
		btn(bottom, "Материал", finish_menu)
	if owned:
		if flat.layout.has(item): btn(bottom, "На склад", send.bind("flat:%d:%d:store:%s" % [n, flat.floor_index, item]))
		btn(bottom, "Продать • %d ₽" % int(I.price(item) * 0.8), confirm_sale)

func finish_menu():
	if busy(): return
	clear(bottom)
	btn(bottom, "Назад", menu)
	for j in range(3):
		btn(bottom, ["Матовый", "Металлик", "Под дерево"][j], send.bind("build:finish:%s:%d" % [item, j]), int(flat.plan.get("surface", {}).get(item, 0)) == j)
	note.text = "Смена покрытия • 1 эмаль • запас %d" % Supplies.count(g.me, "color")

func color_menu():
	if busy(): return
	clear(bottom)
	btn(bottom, "Отмена", change.bind(mode))
	for j in range(I.COLORS.size()):
		var b = btn(bottom, "", send.bind("build:color:%s:%d" % [item, j]))
		b.get_theme_stylebox("normal").bg_color = Color(I.COLORS[j])
	note.text = "Выберите цвет предмета • 1 эмаль • запас %d" % Supplies.count(g.me, "color")

func confirm_sale():
	if busy(): return
	var confirm = ConfirmationDialog.new()
	add_child(confirm)
	confirm.dialog_text = "Продать за %d ₽?" % int(I.price(item) * 0.8)
	confirm.ok_button_text = "Продать"
	confirm.cancel_button_text = "Отмена"
	confirm.confirmed.connect(send.bind("flat:%d:%d:sell:%s" % [n, flat.floor_index, item]))
	confirm.visibility_changed.connect( func():
		if not confirm.visible: confirm.queue_free())
	confirm.popup_centered(Vector2i(420, 180))

func preview(p):
	var point = (p * 100).round() / 100 if fine else (p * 4).round() / 4
	candidate[0] = point.x
	candidate[1] = point.y
	last_point = point
	var error = I.valid(n, flat.layout, item, candidate, flat.plan)
	allowed = error == ""
	flat.ghost(item, candidate, allowed)
	var dimensions = I.bounds(item, candidate, flat.plan).size
	var size_info = "  %s × %s м" % [snappedf(dimensions.x, 0.01), snappedf(dimensions.y, 0.01)] if flat.plan.has("tiles") else ""
	note.text = (I.name_of(item) + size_info) + "   •   " + (("Точно • 1 см" if fine else "Перетащите или коснитесь пола • шаг 25 см") if allowed else error)

func rotate_item():
	candidate[2] = (int(candidate[2]) + 1) % 4
	preview(last_point)

func commit():
	if not allowed or busy(): return
	var op = "buy" if I.product(item) and not g.me.get("furniture", {}).has(item) else "place"
	var factor = 100 if fine else 4
	if fine: op = "finebuy" if op == "buy" else "fine"
	var cmd = "flat:%d:%d:%s:%s:%d:%d:%d" % [n, flat.floor_index, op, item, roundi(candidate[0] * factor), roundi(candidate[1] * factor), candidate[2]]
	if op in ["buy", "finebuy"]:
		preload("res://purchase.gd").ask(self, g, I.name_of(item), I.price(item), send.bind(cmd))
	else: send(cmd)

func floor_point(pos):
	var eye = flat.camera.project_ray_origin(pos)
	var hit = Plane(Vector3.UP, flat.floor_y()).intersects_ray(eye, flat.camera.project_ray_normal(pos))
	return Vector2(hit.x, hit.z) if hit != null else Vector2.ZERO

func hit_segment(pos, p):
	var eye = flat.camera.project_ray_origin(pos)
	var ray = flat.camera.project_ray_normal(pos)
	var best = INF
	var hit_id = ""
	var snap = 0.38
	var near = ""
	var edges = I.L.outline(flat.plan).keys() if flat.plan.has("tiles") else flat.plan.edges.keys()
	for z in range(-4, -4 if flat.plan.has("tiles") else (1 if flat.plan.get("short_bath", false) else 2)):
		if flat.plan.get("bath", {}).get(str(z), "wall") != "remove": edges.append("v,3,%d" % z)
	for id in edges:
		var r = I.segment(id)
		if not flat.plan.has("tiles") and id.begins_with("v,3,") and r.position.y < 2: r.position.x = 2.58
		var point = p.clamp(r.position, r.end)
		if point.distance_to(p) < snap:
			snap = point.distance_to(p)
			near = id
		var h = 2.4 if high else 0.32
		var hit = AABB(Vector3(r.position.x, flat.floor_y(), r.position.y), Vector3(r.size.x, h, r.size.y)).intersects_ray(eye, ray)
		if hit != null and hit.distance_to(eye) < best:
			best = hit.distance_to(eye)
			hit_id = id
	return hit_id if hit_id != "" else near

func tap(pos):
	if busy(): return
	if mode == "live" and guest_key != "" and is_instance_valid(guest) and flat.camera.unproject_position(guest.position + Vector3.UP).distance_to(pos) < 42:
		g.residents(int(guest_key))
		return
	if mode == "live":
		for model in family_models:
			if is_instance_valid(model) and model.visible and flat.camera.unproject_position(model.position + Vector3.UP * model.scale.y).distance_to(pos) < 42:
				g.open_mobile()
				if model == family_models[0]: g.mobile.house()
				else: g.mobile.select_child(family_models.find(model) - 1)
				return
	var p = floor_point(pos)
	if item != "":
		preview(p)
		return
	if tool != "":
		if tool == "run":
			run_start = p
			show_run()
			return
		var v = world_vertical()
		if tool == "shift":
			var hit = hit_segment(pos, p)
			if source_edge == "":
				source_edge = hit
				menu()
				return
			if I.section(flat.plan, source_edge) == "wall":
				hit = "v,%d,%d" % [roundi(p.x), floori(p.y)] if v else "h,%d,%d" % [floori(p.x), roundi(p.y)]
			if hit == "":
				note.text = "Выберите свободную стену"
				return
			send("build:shift:" + source_edge + ":" + hit)
			source_edge = ""
			return
		if tool == "door" and flat.plan.has("tiles") and in_plan():
			var edge = "v:%d:%d" % [roundi(p.x), floori(p.y)] if abs(p.x - roundf(p.x)) < abs(p.y - roundf(p.y)) else "h:%d:%d" % [floori(p.x), roundi(p.y)]
			send("build:door:" + edge + ":" + str(trim_index))
			return
		if tool in ["paint", "door", "window", "remove"]:
			var segment = hit_segment(pos, p)
			if segment == "":
				note.text = "Нажмите на участок стены"
				return
			send("build:" + tool + ":" + segment.replace(",", ":") + ":" + str(trim_index if tool in ["door", "window"] else color_index))
			return
		if tool == "floor": v = false
		var x = roundi(p.x) if v else floori(p.x)
		var z = floori(p.y) if v or tool == "floor" else roundi(p.y)
		send("build:%s:%s:%d:%d:%d" % [tool, "v" if v else "h", x, z, color_index])
		return
	var eye = flat.camera.project_ray_origin(pos)
	var ray = flat.camera.project_ray_normal(pos)
	var distance = INF
	var found = ""
	for k in flat.layout:
		var r = I.bounds(k, flat.layout[k], flat.plan)
		var height = {"runner": 0.06, "plant": 1.5, "bath": 1.1, "switcher": 1.5, "mirror": 2, "pc": 1.65, "art": 2, "hood": 2.4, "pendant": 2.48, "vacuum": 0.31, "fridge": 2.0, "shower": 2.36, "rug": 0.044, "mat": 0.045, "wc": 1.05, "stove": 1.08, "sink": 1.11, "bed": 0.85, "desk": 1.95, "shelf": 1.9, "lamp": 1.94, "low": 0.8, "table": 0.8}.get(I.base(k), 1.2)
		var hit = AABB(Vector3(r.position.x, flat.floor_y() + (1.72 if I.base(k) == "pendant" else 0.0), r.position.y), Vector3(r.size.x, 0.76 if I.base(k) == "pendant" else height, r.size.y)).intersects_ray(eye, ray)
		if hit != null and (found == "" or I.base(found) in I.MATS or (I.base(k) not in I.MATS and eye.distance_to(hit) < distance)):
			distance = eye.distance_to(hit)
			found = k
	if found != "":
		select(found)
	elif mode == "live":
		if p.x < 0 or p.x > I.span(n, flat.plan) or p.y < -4 or p.y > I.depth(n, flat.plan) - 4: return
		if flat.plan.has("tiles"):
			flat.route((p * 4).round() / 4)
			return
		var selected = I.area(p, n, flat.plan)
		if selected != -2: actions(selected)
		if not flat.route((p * 4).round() / 4) and selected != -2: go_room(selected)

func pointer(e):
	if e is InputEventScreenTouch:
		if e.pressed:
			contacts[e.index] = e.position
			if contacts.size() > 1: multitouch = true
		else:
			contacts.erase(e.index)
			if contacts.is_empty() and multitouch:
				origin = null
				multitouch = false
	if e is InputEventScreenDrag and contacts.has(e.index):
		var old = contacts[e.index]
		contacts[e.index] = e.position
		if contacts.size() == 2:
			var other = contacts.values()[1 if contacts.keys()[0] == e.index else 0]
			if e.position.distance_to(other) > 20: zoom(old.distance_to(other) / e.position.distance_to(other))
			center += Vector3( - e.relative.x, 0, - e.relative.y / sin(tilt)).rotated(Vector3.UP, angle) * flat.camera.size * 0.5 / surface.size.x
			center.x = clampf(center.x, 0, I.span(n, flat.plan))
			center.z = clampf(center.z, -4, I.depth(n, flat.plan) - 4)
			camera_update()
	if multitouch: return
	if e is InputEventMouseButton:
		if e.button_index == 4 and e.pressed: zoom(0.9)
		if e.button_index == 5 and e.pressed: zoom(1.1)
		if e.button_index != 1: return
		if e.pressed:
			origin = e.position
			last = e.position
		elif origin != null:
			if origin.distance_to(e.position) < 10: tap(e.position)
			origin = null
	if e is InputEventMouseMotion and origin != null and e.button_mask & 1:
		if item != "" and not busy():
			var p = floor_point(e.position)
			if fine or (p * 4).round() / 4 != last_point: preview(p)
		elif origin.distance_to(e.position) > 9 and in_plan():
			var delta = e.position - last
			center += Vector3( - delta.x, 0, - delta.y).rotated(Vector3.UP, angle) * flat.camera.size / surface.size.x
			var box = I.L.bounds(flat.plan)
			center.x = clampf(center.x, box.position.x, box.end.x)
			center.z = clampf(center.z, box.position.y, box.end.y)
			camera_update()
		elif origin.distance_to(e.position) > 9:
			angle -= (e.position.x - last.x) * 0.008
			tilt = clampf(tilt + (e.position.y - last.y) * 0.006, 0.33, 1.55)
			camera_update()
		last = e.position

func renew():
	stop_glide()
	if busy(): return
	var box = ConfirmationDialog.new()
	add_child(box)
	box.title = "Новая планировка"
	box.dialog_text = "Вернуть базовую расстановку и заменить перегородки и отделку?\nКупленные вещи останутся на складе. Отмена доступна в строительстве."
	box.ok_button_text = "Применить"
	box.cancel_button_text = "Отмена"
	box.confirmed.connect(send.bind("build:renew"))
	box.visibility_changed.connect( func():
		if not box.visible: box.queue_free())
	box.popup_centered(Vector2i(800, 215))


func all_items():
	clear(bottom)
	btn(bottom, "Назад", menu)
	for k in flat.layout:
		btn(bottom, I.name_of(k), select.bind(k))
	note.text = "Нажмите на предмет или прокрутите список вправо"


func move_family(dt):
	if mode != "live" or family_models.is_empty(): return
	var h = g.me.household
	var slot = int(g.latest.minutes / 24)
	var used = [flat.target]
	for j in range(family_models.size()):
		var actor = family_models[j]
		if not actor.get_meta("flat_placed", false): continue
		var origin: Vector3 = actor.position
		var task = {"Спит": "bed", "Готовит еду": "stove", "Умывается": "shower", "Убирает квартиру": "rug", "Кормит детей": "table"}.get(h.activity, "sofa") if j == 0 else ["desk", "table", "rug", "bed"][(slot + j) % 4]
		var token = str([slot, task])
		if actor.get_meta("task", "") != token and absf(actor.position.y - (int(actor.get_meta("floor_level", 0)) * I.FLOOR_HEIGHT + 0.1)) < 0.05:
			actor.set_meta("task", token)
			var keys = flat.ground_layout.keys() + flat.top_layout.keys()
			var choices = []
			for k in keys:
				if I.base(k) == task: choices.append(k)
			if keys:
				for offset in range(mini(5, keys.size())): choices.append(keys[(slot + j + offset) % keys.size()])
			for k in choices:
				if k in used: continue
				var level := int(flat.top_layout.has(k))
				var level_layout: Dictionary = flat.top_layout if level else flat.ground_layout
				var point = I.approach(flat.floor_nav[level], k, level_layout[k])
				if point == null: continue
				var path = flat.route_for(actor.position, int(actor.get_meta("floor_level", 0)), point, level)
				if path.is_empty(): continue
				actor.set_meta("item", k)
				actor.set_meta("route_floor", level)
				actor.set_meta("route", path)
				break
		var item = actor.get_meta("item", "")
		if item in used:
			g.publish_character_motion(actor, origin, dt)
			continue
		used.append(item)
		var route = actor.get_meta("route", [])
		if not route.is_empty():
			var goal: Vector3 = route[0]
			var delta = goal - actor.position
			if delta.length() < 0.02:
				route.pop_front()
				if route.is_empty(): actor.set_meta("floor_level", actor.get_meta("route_floor", 0))
			else:
				actor.rotation.y = atan2(delta.x, delta.z)
				actor.position = actor.position.move_toward(goal, dt * 1.6)
			actor.visible = absf(actor.position.y - (flat.floor_y() + 0.1)) <= I.FLOOR_HEIGHT * 0.52
		elif flat.models.has(item):
			var delta = flat.models[item].position - actor.position
			actor.rotation.y = atan2(delta.x, delta.z)
		g.publish_character_motion(actor, origin, dt)
