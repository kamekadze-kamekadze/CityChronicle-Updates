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
var undo_button: Button
var redo_button: Button
var preview: Control
var camera_row: HFlowContainer
var switching: Button

func configure(lower_plan: Dictionary, layout: Dictionary, budget: int, paid: String = "", staircase: String = "") -> void:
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
	_action(header, "1 • Лестница", mode.bind(true))
	_action(header, "2 • Перекрытие", mode.bind(false))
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
	preview = Preview.new()
	add_child(preview)
	preview.hide()
	preview.set_floor(0 if stairs_mode else 1)
	camera_row = HFlowContainer.new()
	add_child(camera_row)
	camera_row.hide()
	_action(camera_row, "Сверху", preview.set_top.bind(true))
	_action(camera_row, "Перспектива", preview.set_top.bind(false))
	_action(camera_row, "По центру", preview.reset_view)
	_action(camera_row, "Осмотр", func(): preview.set_inspection(not preview.inspecting))
	_action(camera_row, "↶", preview.rotate.bind(-0.35))
	_action(camera_row, "↷", preview.rotate.bind(0.35))
	var history := HFlowContainer.new()
	add_child(history)
	undo_button = _action(history, "Отменить", undo)
	redo_button = _action(history, "Повторить", redo)
	_action(history, "Сбросить лестницу", reset_stair).disabled = stair_locked
	project_cost = _line(18)
	status = _line(15)
	commit_button = _action(self, "Подтвердить проект", confirm)
	repaint()

func _line(font_size: int) -> Label:
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", font_size)
	add_child(line)
	return line

func _action(parent: Control, caption: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	if parent != grid: button.custom_minimum_size.y = 42
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func mode(stairs: bool) -> void:
	stairs_mode = stairs
	preview.set_floor(0 if stairs else 1)
	repaint()

func toggle_preview() -> void:
	preview.visible = not preview.visible
	grid.visible = not preview.visible
	camera_row.visible = preview.visible
	switching.text = "К сетке" if preview.visible else "3D-вид"

func choose(index: int) -> void:
	if stairs_mode: step(index)
	else: toggle(index)

func reset_stair() -> void:
	if stair_locked or route.is_empty(): return
	_snapshot()
	route.clear()
	mask = "0".repeat(CELL_COUNT)
	repaint()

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
	undo_states.append([mask, route.duplicate()])
	if undo_states.size() > HISTORY_MAX: undo_states.pop_front()
	redo_states.clear()

func undo() -> void:
	if undo_states.is_empty(): return
	redo_states.append([mask, route.duplicate()])
	var saved: Array = undo_states.pop_back()
	mask = saved[0]
	route.assign(saved[1])
	repaint()

func redo() -> void:
	if redo_states.is_empty(): return
	undo_states.append([mask, route.duplicate()])
	var saved: Array = redo_states.pop_back()
	mask = saved[0]
	route.assign(saved[1])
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
	var path_cells: Array = []
	for cell in route: path_cells.append(Lots.cell(cell))
	for i in cells.size():
		var button := cells[i]
		var pos := route.find(i)
		var support := ground.length() == CELL_COUNT and ground[i] == "1"
		var selected := mask[i] == "1"
		var label_text := str(pos + 1) if pos >= 0 else ""
		button.text = label_text
		button.disabled = not support or (stairs_mode and (stair_locked or i == Lots.GATE)) or (not stairs_mode and (route.size() != Build.STEPS or pos > 0 or (stair_locked and paid_mask[i] == "1")))
		var tint := "1c333e"
		if support: tint = "466479"
		if not stairs_mode and selected:
			tint = "547a99" if stair_locked and paid_mask[i] == "1" else ("319d82" if geometry_valid else "a55d58")
		if pos >= 0: tint = "996b43" if pos > 0 and pos < route.size() - 1 else "a67d47"
		for style in ["normal", "hover", "focus", "pressed", "disabled"]:
			button.add_theme_stylebox_override(style, _skin(tint))
	entrance.text = ("Этаж 1: отметьте 5 соседних клеток. Можно сделать один поворот." if stairs_mode
		else "Этаж 2: выберите перекрытия. Золотые клетки обозначают лестницу и её выход.")
	if geometry_valid and cash < amount: error = "Не хватает %d ₽" % (amount - cash)
	project_cost.text = "Площадь %d м² • Наличные %d ₽ • Смета %d ₽" % [mask.count("1"), cash, amount]
	status.text = "Проект готов к подтверждению" if error.is_empty() else error
	status.modulate = Color("9ee8cc") if error.is_empty() else Color("ffd39a")
	commit_button.disabled = not error.is_empty()
	undo_button.disabled = undo_states.is_empty()
	redo_button.disabled = redo_states.is_empty()
	preview.set_plan(ground, mask, path_cells, geometry_valid)

func confirm() -> void:
	if commit_button.disabled: return
	var checked_mask := mask
	var checked_route := csv()
	var dialog := ConfirmationDialog.new()
	add_child(dialog)
	dialog.title = "Второй этаж"
	dialog.dialog_text = ("Расширить второй этаж на %d м² за %d ₽?" % [checked_mask.count("1") - paid_mask.count("1"), Build.price(checked_mask, paid_mask)] if stair_locked
		else "Построить %d м² и лестницу за %d ₽?" % [checked_mask.count("1"), Build.price(checked_mask)])
	dialog.ok_button_text = "Построить"
	dialog.cancel_button_text = "Отмена"
	dialog.confirmed.connect(func(): requested.emit(checked_mask, checked_route); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(340, 150))
