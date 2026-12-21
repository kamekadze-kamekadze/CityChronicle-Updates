extends VBoxContainer
## Local second-floor draft. Only the explicit confirmation emits requested.

signal back
signal requested(mask: String, staircase: String)

const Lots = preload("res://lots.gd")
const Build = preload("res://construction_0461.gd")
const Preview = preload("res://construction_camera_0461.gd")
const CELL_COUNT := Lots.W * Lots.D
const HISTORY_MAX := 64

var lower: Dictionary = {}
var lower_objects: Dictionary = {}
var cash := 0
var mask := ""
var paid_mask := ""
var stair_locked := false
var route: Array[int] = []
var stairs_mode := true
var undo_states: Array = []
var redo_states: Array = []
var skins: Dictionary = {}
var cells: Array[Button] = []
var grid: GridContainer
var entrance: Label
var status: Label
var project_cost: Label
var commit_button: Button
var confirm_dialog: ConfirmationDialog
var undo_button: Button
var redo_button: Button
var preview: Control
var camera_row: HFlowContainer
var stair_action_row: HFlowContainer
var rotate_left_button: Button
var rotate_right_button: Button
var stair_confirm_button: Button
var stair_cancel_button: Button
var switching: Button
var stair_panel: ScrollContainer
var stair_tools: HFlowContainer
var stair_catalog: HFlowContainer
var stair_hint: Label
var straight_card: Button
var corner_card: Button
var move_button: Button
var anchor := Vector2i(-1, -5)
var heading := Vector2i.UP
var angled := false
var bend_right := true
var placing := true
var projected: Array[Vector2i] = []


func configure(lower_plan: Dictionary, layout: Dictionary, budget: int, paid: String = "", staircase: String = "", fixed_actions: Control = null) -> void:
	lower = lower_plan.duplicate(true)
	lower_objects = layout.duplicate(true)
	cash = budget
	paid_mask = paid if Build.mask_valid(paid) else ""
	stair_locked = not paid_mask.is_empty()
	mask = paid_mask if stair_locked else "0".repeat(CELL_COUNT)
	if stair_locked:
		stairs_mode = false
		for point in Build.route(staircase): route.append(Lots.index(point.x, point.y))
	add_theme_constant_override("separation", 6)
	var header := HFlowContainer.new()
	add_child(header)
	_action(header, "‹ Назад", func(): back.emit())
	_action(header, "Лестница", mode.bind(true))
	_action(header, "Перекрытие", mode.bind(false))
	switching = _action(header, "3D-вид", toggle_preview)
	entrance = _line(15)
	var row := HFlowContainer.new()
	add_child(row)
	grid = GridContainer.new()
	grid.columns = Lots.W
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	row.add_child(grid)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for i in CELL_COUNT:
		var button := _action(grid, "", choose.bind(i))
		button.custom_minimum_size = Vector2(18, 19)
		button.add_theme_font_size_override("font_size", 13)
		button.focus_mode = Control.FOCUS_NONE
		cells.append(button)
	var workspace := HBoxContainer.new()
	workspace.add_theme_constant_override("separation", 8)
	add_child(workspace)
	preview = Preview.new()
	preview.high_detail = true
	workspace.add_child(preview)
	stair_panel = ScrollContainer.new()
	stair_panel.custom_minimum_size = Vector2(246, 225)
	stair_panel.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	workspace.add_child(stair_panel)
	var sidebar := VBoxContainer.new()
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stair_panel.add_child(sidebar)
	preview.set_floor(0 if stairs_mode else 1)
	# The estate window pins these outside its outer scroll; standalone editors keep
	# the row directly below the workspace, outside the independently scrolling catalog.
	stair_action_row = HFlowContainer.new()
	stair_action_row.name = "StairPlacementActions"
	stair_action_row.add_theme_constant_override("h_separation", 8)
	var action_parent := fixed_actions if is_instance_valid(fixed_actions) else self
	action_parent.add_child(stair_action_row)
	if action_parent != self:
		tree_exiting.connect(_remove_external_stair_actions)
	rotate_left_button = _stair_rotation_button(false)
	rotate_right_button = _stair_rotation_button(true)
	stair_confirm_button = _action(stair_action_row, "Подтвердить установку", confirm)
	stair_cancel_button = _action(stair_action_row, "Отменить установку", cancel_stair_installation)
	var tools_row := HBoxContainer.new()
	add_child(tools_row)
	camera_row = HFlowContainer.new()
	camera_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools_row.add_child(camera_row)
	_action(camera_row, "Сверху", preview.set_top.bind(true))
	_action(camera_row, "Перспектива", preview.set_top.bind(false))
	_action(camera_row, "По центру", preview.reset_view)
	_action(camera_row, "Осмотр", func(): preview.set_inspection(not preview.inspecting))
	_action(camera_row, "↶", preview.rotate.bind(-0.35))
	_action(camera_row, "↷", preview.rotate.bind(0.35))
	stair_catalog = HFlowContainer.new()
	sidebar.add_child(stair_catalog)
	straight_card = _stair_card(false, "Прямая", "Подъём без поворота")
	corner_card = _stair_card(true, "Угловая", "Поворот на 90°")
	stair_tools = HFlowContainer.new()
	sidebar.add_child(stair_tools)
	_action(stair_tools, "Изменить направление", reverse_stair)
	_action(stair_tools, "Сменить угол", flip_corner)
	move_button = _action(stair_tools, "Переместить", begin_move)
	stair_hint = _line(15, sidebar)
	preview.cell_selected.connect(place_anchor)
	var history := HBoxContainer.new()
	tools_row.add_child(history)
	undo_button = _action(history, "Шаг назад", undo)
	redo_button = _action(history, "Повторить", redo)
	project_cost = _line(18)
	status = _line(15)
	commit_button = _action(self, "Подтвердить проект", confirm)
	preview.visible = stairs_mode and not stair_locked
	preview.set_context(lower, lower_objects)
	if not stair_locked: preview.zoom(0.9)
	_layout_mode()
	repaint()

func _remove_external_stair_actions() -> void:
	if not is_instance_valid(stair_action_row):
		return
	stair_action_row.hide()
	stair_action_row.queue_free()

func _line(font_size: int, parent: Control = self) -> Label:
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", font_size)
	parent.add_child(line)
	return line

func _action(parent: Control, caption: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	if parent != grid: button.custom_minimum_size.y = 48
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func _stair_rotation_button(right: bool) -> Button:
	var label := "Вправо" if right else "Влево"
	var button := _action(stair_action_row, label, rotate_stair.bind(1 if right else -1))
	button.tooltip_text = "Повернуть лестницу %s на 90°" % label.to_lower()
	var image := Image.new()
	var transform := "" if right else ' transform="translate(24 0) scale(-1 1)"'
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path%s d="M4 18a8 8 0 1 1 15.5-4M14 13l5.5 2 1.5-5.5" fill="none" stroke="#8fe0ca" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>' % transform)
	button.icon = ImageTexture.create_from_image(image)
	return button

func _stair_card(corner: bool, title: String, description: String) -> Button:
	var card := _action(stair_catalog, "%s\n%d ₽ • %d м²" % [title, Build.STEP_COST, Build.STEPS], select_shape.bind(corner))
	card.custom_minimum_size = Vector2(190, 64)
	card.tooltip_text = description
	card.toggle_mode = true
	var segments := "M6 35H18V25H29V15H42V5H53" if not corner else "M7 37H28V22H45V7"
	var icon := Image.new()
	icon.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="56" height="44"><path d="%s" fill="none" stroke="#8fe0ca" stroke-width="4" stroke-linejoin="round"/></svg>' % segments)
	card.icon = ImageTexture.create_from_image(icon)
	return card

func _layout_mode() -> void:
	var edit_stair := stairs_mode and not stair_locked
	grid.visible = not preview.visible
	camera_row.visible = preview.visible
	switching.text = "К сетке" if preview.visible else "3D-вид"
	stair_action_row.visible = edit_stair
	commit_button.visible = not edit_stair
	stair_panel.visible = edit_stair
	stair_catalog.visible = edit_stair
	stair_tools.visible = edit_stair
	stair_hint.visible = edit_stair
	preview.placement_enabled = edit_stair and placing

func mode(stairs: bool) -> void:
	stairs_mode = stairs
	if stairs and not stair_locked: preview.visible = true
	if not stairs: preview.visible = false
	preview.set_floor(0 if stairs else 1)
	_layout_mode()
	repaint()

func toggle_preview() -> void:
	preview.visible = not preview.visible
	_layout_mode()

func choose(index: int) -> void:
	if stairs_mode: place_anchor(Lots.cell(index))
	else: toggle(index)

func select_shape(corner: bool) -> void:
	if stair_locked: return
	_snapshot()
	angled = corner
	_reproject()

func place_anchor(cell: Vector2i) -> void:
	if stair_locked or not stairs_mode or not placing: return
	_snapshot()
	anchor = cell
	placing = false
	_reproject()

func begin_move() -> void:
	if stair_locked: return
	placing = true
	_layout_mode()
	repaint()

func rotate_stair(turn: int) -> void:
	if stair_locked: return
	_snapshot()
	heading = Vector2i(-heading.y, heading.x) * turn
	_reproject()

func reverse_stair() -> void:
	if stair_locked: return
	_snapshot()
	if projected.size() == Build.STEPS:
		heading = projected[-2] - projected[-1]
		anchor = projected.back()
		if angled: bend_right = not bend_right
	else:
		heading = -heading
	_reproject()

func flip_corner() -> void:
	if stair_locked or not angled: return
	_snapshot()
	bend_right = not bend_right
	_reproject()

func _reproject() -> void:
	projected.clear()
	route.clear()
	mask = "0".repeat(CELL_COUNT)
	if anchor != Vector2i(-1, -5):
		var cursor := anchor
		var direction := heading
		var supported := true
		var ground: String = lower.get("tiles", "")
		for i in Build.STEPS:
			projected.append(cursor)
			var idx: int = Lots.index(cursor.x, cursor.y)
			if idx >= 0: route.append(idx)
			if idx < 0 or not Build.mask_valid(ground) or ground[idx] != "1": supported = false
			if i == 2 and angled:
				direction = Vector2i(-heading.y, heading.x) * (1 if bend_right else -1)
			cursor += direction
		if route.size() < Build.STEPS: route.clear()
		if supported:
			mask = ground
			for i in range(1, route.size() - 1): mask[route[i]] = "0"
	_layout_mode()
	repaint()

func cancel_stair_installation() -> void:
	if stair_locked or not stairs_mode or is_instance_valid(confirm_dialog):
		return
	reset_stair()
	# Return to the property construction screen, without dispatching a command.
	back.emit()

func reset_stair() -> void:
	if stair_locked or (route.is_empty() and projected.is_empty()): return
	_snapshot()
	anchor = Vector2i(-1, -5)
	heading = Vector2i.UP
	bend_right = true
	placing = true
	_reproject()

func step(index: int) -> void:
	var ground: String = lower.get("tiles", "")
	if stair_locked or index < 0 or index >= CELL_COUNT or index == Lots.GATE or ground.length() != CELL_COUNT or ground[index] != "1" or index in route or route.size() >= Build.STEPS: return
	if not route.is_empty():
		var delta: Vector2i = Lots.cell(index) - Lots.cell(route[-1])
		if abs(delta.x) + abs(delta.y) != 1: return
		if route.size() >= 3:
			var turns := 0
			var prev: Vector2i = Lots.cell(route[1]) - Lots.cell(route[0])
			for k in range(2, route.size()):
				var here: Vector2i = Lots.cell(route[k]) - Lots.cell(route[k - 1])
				if here != prev: turns += 1
				prev = here
			if delta != prev: turns += 1
			if turns > 1: return
	_snapshot()
	route.append(index)
	if route.size() == Build.STEPS:
		placing = false
		mask = ground
		for i in range(1, route.size() - 1): mask[route[i]] = "0"
	repaint()

func toggle(index: int) -> void:
	var ground: String = lower.get("tiles", "")
	if index < 0 or index >= CELL_COUNT or route.size() != Build.STEPS or ground.length() != CELL_COUNT or ground[index] != "1": return
	if index in route.slice(1) or (stair_locked and paid_mask[index] == "1"): return
	_snapshot()
	mask[index] = "0" if mask[index] == "1" else "1"
	repaint()

func _snapshot() -> void:
	undo_states.append(_draft_state())
	if undo_states.size() > HISTORY_MAX: undo_states.pop_front()
	redo_states.clear()

func undo() -> void:
	if undo_states.is_empty(): return
	redo_states.append(_draft_state())
	var saved: Array = undo_states.pop_back()
	_restore_state(saved)

func redo() -> void:
	if redo_states.is_empty(): return
	undo_states.append(_draft_state())
	var saved: Array = redo_states.pop_back()
	_restore_state(saved)

func _draft_state() -> Array:
	return [mask, route.duplicate(), projected.duplicate(), anchor, heading, angled, bend_right, placing]

func _restore_state(saved: Array) -> void:
	mask = saved[0]
	route.assign(saved[1])
	projected.assign(saved[2])
	anchor = saved[3]
	heading = saved[4]
	angled = saved[5]
	bend_right = saved[6]
	placing = saved[7]
	_layout_mode()
	repaint()

func csv() -> String:
	var values := PackedStringArray()
	for cell in route: values.append(str(cell))
	return ",".join(values)

func _skin(color: String) -> StyleBoxFlat:
	if not skins.has(color):
		var box := StyleBoxFlat.new()
		box.bg_color = Color(color)
		box.set_corner_radius_all(4)
		skins[color] = box
	return skins[color]

func repaint() -> void:
	var ground: String = lower.get("tiles", "")
	var error: String = Build.check(lower, mask, csv(), lower_objects, {})
	var geometry_valid := error.is_empty()
	var amount: int = Build.price(mask, paid_mask) if route.size() == Build.STEPS else 0
	if geometry_valid and stair_locked and mask == paid_mask: error = "Добавьте площадь"
	if not projected.is_empty() and route.size() < Build.STEPS:
		error = "Недостаточно места: лестница выходит за границу участка."
	var path_cells: Array = []
	for cell in route: path_cells.append(Lots.cell(cell))
	if geometry_valid and cash < amount: error = "Не хватает %d ₽" % (amount - cash)
	var selecting_position := stairs_mode and placing and not stair_locked
	if not projected.is_empty(): path_cells.assign(projected)
	var stair_tint := Color("66e7ac") if error.is_empty() else (Color("ffcf71") if path_cells.is_empty() or geometry_valid else Color("ff716c"))
	if selecting_position and not path_cells.is_empty(): stair_tint = Color("ffcf71")
	for i in cells.size():
		var button := cells[i]
		var pos := route.find(i)
		var support := ground.length() == CELL_COUNT and ground[i] == "1"
		var selected := mask[i] == "1"
		var label_text := "↗" if pos == 0 else ("↑" if pos == Build.STEPS - 1 else ("•" if pos > 0 else ""))
		button.text = label_text
		button.disabled = not support or (stairs_mode and (stair_locked or i == Lots.GATE)) or (not stairs_mode and (route.size() != Build.STEPS or pos > 0 or (stair_locked and paid_mask[i] == "1")))
		var tint := "1c333e"
		if support: tint = "466479"
		if not stairs_mode and selected:
			tint = "547a99" if stair_locked and paid_mask[i] == "1" else ("319d82" if geometry_valid else "a55d58")
		if pos >= 0: tint = stair_tint.darkened(0.42 if pos > 0 and pos < route.size() - 1 else 0.24).to_html(false)
		for style in ["normal", "hover", "focus", "pressed", "disabled"]:
			button.add_theme_stylebox_override(style, _skin(tint))
	entrance.text = ("Этаж 1 • Проект лестницы" if stairs_mode else "Этаж 2 • Выберите перекрытия вокруг верхней площадки")
	straight_card.set_pressed_no_signal(not angled)
	corner_card.set_pressed_no_signal(angled)
	move_button.disabled = placing
	stair_hint.text = ("Коснитесь пола там, где начнётся подъём. Для осмотра проведите пальцем, для масштаба используйте два пальца." if placing
		else ("Угловая: поворот на 90°. " if angled else "Прямая: подъём без поворота. ") + "Проверьте верхний выход и три клетки проёма.")
	project_cost.text = "Площадь %d м² • Наличные %d ₽ • Смета %d ₽" % [mask.count("1"), cash, amount]
	status.text = "Проект готов к подтверждению" if error.is_empty() else error
	if stairs_mode and route.is_empty() and projected.is_empty(): status.text = "Выберите место начала лестницы."
	if selecting_position and not route.is_empty(): status.text = "Выберите новое место для начала лестницы."
	status.modulate = Color("9ee8cc") if error.is_empty() and not selecting_position else Color("ffd39a")
	commit_button.disabled = not error.is_empty() or selecting_position
	stair_confirm_button.disabled = commit_button.disabled
	undo_button.disabled = undo_states.is_empty()
	redo_button.disabled = redo_states.is_empty()
	preview.set_plan(ground, mask, path_cells, geometry_valid, stair_tint)

func confirm() -> void:
	if commit_button.disabled or is_instance_valid(confirm_dialog): return
	var checked_mask := mask
	var checked_route := csv()
	var dialog := ConfirmationDialog.new()
	confirm_dialog = dialog
	add_child(dialog)
	dialog.title = "Второй этаж"
	dialog.dialog_text = ("Расширить второй этаж на %d м² за %d ₽?" % [checked_mask.count("1") - paid_mask.count("1"), Build.price(checked_mask, paid_mask)] if stair_locked
		else "Построить %d м² и лестницу за %d ₽?" % [checked_mask.count("1"), Build.price(checked_mask)])
	dialog.ok_button_text = "Построить"
	dialog.cancel_button_text = "Отмена"
	dialog.confirmed.connect(func():
		requested.emit(checked_mask, checked_route)
		dialog.queue_free()
	, CONNECT_ONE_SHOT)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(340, 150))
