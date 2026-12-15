extends HBoxContainer

var scroll = ScrollContainer.new()
var touch = Control.new()
var cards
var left = Button.new()
var right = Button.new()
var pointer = -2
var start = Vector2.ZERO
var initial = 0
var dragged = false
var selected

func setup(row):
	cards = row
	custom_minimum_size.y = 91
	add_child(left)
	var area = Control.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(area)
	add_child(right)
	area.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(row)
	area.add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch.gui_input.connect(gesture)
	for b in [left, right]:
		b.custom_minimum_size.x = 54
		b.add_theme_font_size_override("font_size", 32)
		b.text = "‹" if b == left else "›"
		b.pressed.connect(page.bind(-1 if b == left else 1))
	row.minimum_size_changed.connect(refresh)
	resized.connect(refresh)
	scroll.get_h_scroll_bar().changed.connect(refresh)
	scroll.get_h_scroll_bar().value_changed.connect(update_arrows)
	refresh()

func refresh():
	var overflow = cards.get_combined_minimum_size().x > size.x and size.x > 0
	left.visible = overflow
	right.visible = overflow
	touch.visible = overflow
	touch.offset_bottom = - maxf(12, scroll.get_h_scroll_bar().get_combined_minimum_size().y)
	if not overflow: pointer = -2
	update_arrows(scroll.scroll_horizontal)

func update_arrows(value):
	var bar = scroll.get_h_scroll_bar()
	left.disabled = value <= 0
	right.disabled = value >= bar.max_value - bar.page - 1

func page(direction):
	scroll.scroll_horizontal += roundi(direction * scroll.size.x * 0.72)

func gesture(e):
	var finger = e is InputEventScreenTouch or e is InputEventScreenDrag
	if not finger and not (e is InputEventMouseButton or e is InputEventMouseMotion): return
	if not finger and e.device == InputEvent.DEVICE_ID_EMULATION: return
	var id = e.index if finger else -1
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		if e.pressed and e.button_index in [4, 5, 6, 7]: page(-1 if e.button_index in [4, 6] else 1)
		return
	if e is InputEventMouseButton or e is InputEventScreenTouch:
		if e.pressed:
			if pointer != -2: return
			pointer = id
			start = e.position
			initial = scroll.scroll_horizontal
			dragged = false
			selected = null
			for child in cards.get_children():
				if child is Button and child.get_global_rect().has_point(touch.global_position + start):
					selected = child
					break
		elif id == pointer:
			pointer = -2
			if not e.canceled and not dragged and e.position.distance_to(start) < 10 and is_instance_valid(selected) and selected.get_parent() == cards and not selected.disabled and selected.get_global_rect().has_point(touch.global_position + e.position):
				selected.pressed.emit()
	elif id == pointer:
		if start.distance_to(e.position) >= 10: dragged = true
		if dragged: scroll.scroll_horizontal = initial + roundi(start.x - e.position.x)
