extends Window
const City = preload("res://city.gd")
const Interface = preload("res://interface_theme.gd")
const Residents = preload("res://residents.gd")
var game
var hud_visibility = {}
var body = VBoxContainer.new()
func launch(g, id):
	game = g
	for widget in [g.actions, g.panel, g.extra]:
		hud_visibility[widget] = widget.visible
		widget.hide()
	g.ui.add_child(self)
	borderless = true
	exclusive = true
	transparent = true
	transparent_bg = true
	var bg := PanelContainer.new()
	add_child(bg)
	bg.theme = g.interface_theme
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bg.add_child(scroll)
	scroll.add_child(body)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	close_requested.connect(hide)
	visibility_changed.connect( func():
		if not visible:
			end_street()
			restore_hud()
			queue_free())
	fit_to_host()
	show()
	g.get_viewport().size_changed.connect(fit_to_host)
	street_dialog(id)

func fit_to_host():
	if not is_instance_valid(game): return
	var safe := Interface.safe_region(game.get_viewport())
	size = Vector2i(minf(370.0, safe.size.x - 20.0), minf(505.0, safe.size.y - 20.0))
	position = Vector2i(safe.end.x - size.x - 10, safe.position.y + (safe.size.y - size.y) * 0.5)

func restore_hud():
	if is_instance_valid(game) and not game.me.is_empty() and not game.menu.visible:
		for widget in hud_visibility:
			if is_instance_valid(widget): widget.visible = hud_visibility[widget]
	hud_visibility.clear()

func profile(i):
	hide()
	game.residents(i)

func key(parent, text, callback, color = "244c60"):
	var b = Button.new()
	parent.add_child(b)
	b.text = text
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var skin = StyleBoxFlat.new()
		skin.bg_color = Color(color).lightened(0.12 if state in ["hover", "pressed"] else 0.0)
		skin.set_corner_radius_all(12)
		b.add_theme_stylebox_override(state, skin)
	b.pressed.connect(callback)
	return b

func line(text, font):
	var label = Label.new()
	body.add_child(label)
	label.text = text
	label.add_theme_font_size_override("font_size", font)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _process(_dt):
	if not visible or game == null or game.me.is_empty(): return
	if street_id != -999:
		if not approaching and game.people.has(game.me.id):
			var hero = game.people[game.me.id]
			var direction = game.boulevard.crowd.spot - hero.position
			hero.rotation.y = atan2(direction.x, direction.z)
		if chat_seq >= 0 and game.me.seq >= chat_seq:
			chat_seq = -1
			speech.text = game.me.msg
			if introducing:
				introducing = false
				if game.me.get("friends", {}).has(str(street_id + 8)):
					profile(street_id + 8)
					return
		elif approaching and not game.moving() and game.queue.is_empty():
			approaching = false
			speech.text = "Снова встретились! Как дела?" if game.me.get("street_talk", {}).has(str(street_id)) else "Привет! О чём поговорим?"
			for button in topics: button.disabled = false
			if introduce_button: introduce_button.disabled = false
const Street = preload("res://street_chat.gd")
var street_id = -999
var speech
var topics = []
var chat_seq = -1
var approaching = false
var introduce_button
var introducing = false

func end_street():
	if street_id != -999:
		game.boulevard.crowd.resume_person()
		street_id = -999
		chat_seq = -1
		approaching = false

func street_dialog(id):
	end_street()
	var crowd = game.boulevard.crowd
	var j = crowd.visible_ids.find(id)
	if id >= 0 and j < 0:
		hide()
		return
	var point = crowd.visible_positions[j] if id >= 0 else game.boulevard.walkers[ - id - 1].position
	var actor = game.people[game.me.id]
	var diff = actor.position - point
	if not game.queue.is_empty() or game.riding or game.domestic.action != "":
		line("Сначала закончите текущее действие.", 18)
		key(body, "Закрыть", hide)
		return
	var cell = game.roads.nearest(Vector2(point.x, point.z))
	if diff.length() > 2.6 or game.moving() or not game.me.has("tx") and game.me.place not in City.PLACES:
		var direction = Vector2(diff.x, diff.z).normalized()
		for angle in [0.0, 1.57, -1.57, PI]:
			var goal = cell + Vector2i((direction.rotated(angle) * 5).round())
			if game.roads.grid.region.has_point(goal) and not game.roads.grid.is_point_solid(goal) and not game.roads.grid.get_id_path(cell, goal).is_empty():
				cell = goal
				break
		game.command("go:%d:%d" % [cell.x, cell.y])
		approaching = true
	game.tracking = true
	crowd.pause_person(id, point)
	street_id = id
	var identity := HBoxContainer.new()
	body.add_child(identity)
	var avatar = preload("res://portrait.gd").new()
	avatar.custom_minimum_size = Vector2(60, 56)
	identity.add_child(avatar)
	var resident: int = -id - 1 if id < 0 else id + 8
	avatar.configure({"look": Residents.look(resident), "style": game.citizen_style(resident), "age": Residents.age(resident)}, game.palette)
	var heading := Label.new()
	heading.text = Street.title(id)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("font_size", 23)
	heading.add_theme_color_override("font_color", Interface.GOLD)
	identity.add_child(heading)
	var known = game.me.get("street_talk", {}).has(str(id))
	speech = line("Подходим к собеседнику…" if approaching else ("Снова встретились! Как дела?" if known else "Привет! О чём поговорим?"), 17)
	speech.custom_minimum_size.y = 84
	topics.clear()
	for index in range(Street.QUESTIONS.size()):
		var text = Street.QUESTIONS[index]
		if index == 0 and (int(game.latest.minutes) % 1440 < 360 or int(game.latest.minutes) % 1440 >= 1320): text = "Почему не спишь?"
		var btn = key(body, text, ask_street.bind(index))
		btn.disabled = approaching
		topics.append(btn)
	if id < 0:
		var more = key(body, "Знакомство и отношения", profile.bind( - id - 1), "127563")
		more.disabled = approaching
		topics.append(more)
	else:
		introduce_button = key(body, "Знакомство и отношения", introduce, "127563")
		introduce_button.disabled = approaching
	key(body, "Попрощаться", hide, "186e65")

func introduce():
	if chat_seq >= 0 or approaching or street_id < 0 or game.moving() or not game.queue.is_empty(): return
	var spot = game.boulevard.crowd.spot
	chat_seq = int(game.me.seq) + 1
	introducing = true
	game.command("introduce:%d:%d:%d" % [street_id, roundi(spot.x * 4), roundi(spot.z * 4)])

func ask_street(index):
	if chat_seq >= 0 or approaching or street_id == -999 or not game.queue.is_empty() or game.moving(): return
	var spot = game.boulevard.crowd.spot
	chat_seq = int(game.me.seq) + 1
	game.command("smalltalk:%d:%d:%d:%d" % [street_id, index, roundi(spot.x * 4), roundi(spot.z * 4)])
