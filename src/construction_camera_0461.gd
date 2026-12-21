extends SubViewportContainer
## Local building preview; pointer gestures never emit a purchase or an edit.

const Lots = preload("res://lots.gd")
const FLOOR_HEIGHT := 2.6
const MIN_DISTANCE := 4.0
const MAX_DISTANCE := 30.0
const CENTER := Vector3(7.5, 0.0, 1.0)

var target := CENTER
var yaw := 0.65
var distance := 16.0
var floor_index := 0
var top := false
var inspecting := false
var camera := Camera3D.new()
var viewport := SubViewport.new()
var blocks := MultiMeshInstance3D.new()
var fingers: Dictionary = {}
var pointer_drag := false
var ground_mask := ""
var upper_mask := ""
var stair_cells: Array = []
var draft_ok := true

func _ready() -> void:
	custom_minimum_size = Vector2(220, 196)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	stretch = true
	stretch_shrink = 2
	# The editor owns all gestures; the SubViewport is only a drawing surface.
	viewport.gui_disable_input = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var backdrop := WorldEnvironment.new()
	backdrop.environment = Environment.new()
	backdrop.environment.background_mode = Environment.BG_COLOR
	backdrop.environment.background_color = Color("142935")
	viewport.add_child(backdrop)
	viewport.add_child(camera)
	camera.near = 0.2
	camera.far = 85.0
	camera.current = true
	viewport.add_child(blocks)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	mm.mesh = box
	blocks.multimesh = mm
	visibility_changed.connect(_preview_visibility)
	_rebuild()
	_sync()

func _preview_visibility() -> void:
	if not is_visible_in_tree():
		fingers.clear()
		pointer_drag = false
	else:
		_sync()

func set_floor(value: int) -> void:
	floor_index = clampi(value, 0, 1)
	target.y = FLOOR_HEIGHT * floor_index
	_rebuild()
	_sync()

func set_top(value: bool) -> void:
	if top == value: return
	top = value
	_rebuild()
	_sync()

func set_inspection(value: bool) -> void:
	inspecting = value
	_rebuild()
	_sync()

func reset_view() -> void:
	target = CENTER
	target.y = FLOOR_HEIGHT * floor_index
	yaw = 0.65
	distance = 16.0
	_sync()

func pan(delta: Vector2) -> void:
	var across := Vector3(cos(yaw), 0, -sin(yaw)) if not top else Vector3.RIGHT
	var along := Vector3(sin(yaw), 0, cos(yaw)) if not top else Vector3.BACK
	target += (-across * delta.x - along * delta.y) * distance * 0.0017
	target.x = clampf(target.x, -1.0, 16.0)
	target.z = clampf(target.z, -5.0, 7.0)
	_sync()

func rotate(delta: float) -> void:
	yaw = wrapf(yaw + delta, -PI, PI)
	_sync()

func zoom(factor: float) -> void:
	distance = clampf(distance * factor, MIN_DISTANCE, MAX_DISTANCE)
	_sync()

func touch_down(index: int, where: Vector2) -> void:
	fingers[index] = where

func touch_motion(index: int, where: Vector2) -> void:
	if not fingers.has(index): return
	if fingers.size() == 1:
		pan(where - Vector2(fingers[index]))
	elif fingers.size() == 2:
		var ids := fingers.keys()
		var old_a: Vector2 = fingers[ids[0]]
		var old_b: Vector2 = fingers[ids[1]]
		var old_delta := old_b - old_a
		var new_a := where if ids[0] == index else old_a
		var new_b := where if ids[1] == index else old_b
		var new_delta := new_b - new_a
		if old_delta.length() >= 12.0 and new_delta.length() >= 12.0:
			zoom(old_delta.length() / new_delta.length())
			if not top: rotate(old_delta.angle_to(new_delta))
		pan((new_a + new_b - old_a - old_b) * 0.5)
	fingers[index] = where

func touch_up(index: int) -> void:
	fingers.erase(index)

func _input(event: InputEvent) -> void:
	# A finger or pointer can leave the drawing rectangle before release.
	if event is InputEventScreenTouch and not event.pressed: touch_up(event.index)
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pointer_drag = false

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed: touch_down(event.index, event.position)
		else: touch_up(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		touch_motion(event.index, event.position)
		accept_event()
	elif event is InputEventMouseButton and fingers.is_empty() and event.device != InputEvent.DEVICE_ID_EMULATION:
		match event.button_index:
			MOUSE_BUTTON_LEFT: pointer_drag = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: zoom(0.88)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: zoom(1.14)
		accept_event()
	elif event is InputEventMouseMotion and pointer_drag and fingers.is_empty() and event.device != InputEvent.DEVICE_ID_EMULATION:
		pan(event.relative)
		accept_event()

func set_plan(ground: String, upper: String = "", stairs: Array = [], allowed: bool = true) -> void:
	if ground_mask == ground and upper_mask == upper and stair_cells == stairs and draft_ok == allowed: return
	ground_mask = ground
	upper_mask = upper
	stair_cells = stairs.duplicate()
	draft_ok = allowed
	_rebuild()

func _box(items: Array, at: Vector3, scale: Vector3, tint: Color) -> void:
	items.append([Transform3D(Basis.from_scale(scale), at), tint])

func _rebuild() -> void:
	if blocks.multimesh == null: return
	var items: Array = []
	_box(items, Vector3(7.5, -0.17, 1.0), Vector3(15.2, 0.15, 10.2), Color("304854"))
	var masks: Array[String] = [ground_mask, upper_mask]
	for level in 2:
		var mask := masks[level]
		if mask.length() != Lots.W * Lots.D or (level > floor_index and not inspecting): continue
		var y := float(level) * FLOOR_HEIGHT
		for i in mask.length():
			if mask[i] != "1": continue
			var cell: Vector2i = Lots.cell(i)
			var x := float(cell.x) + 0.5
			var z := float(cell.y) + 0.5
			var tint := Color("698ea0") if level != floor_index else Color("5bb49a") if draft_ok else Color("bc7170")
			_box(items, Vector3(x, y - 0.025, z), Vector3(0.93, 0.10, 0.93), tint)
			if not inspecting: continue
			var has_above := level == 0 and upper_mask.length() == mask.length() and upper_mask[i] == "1"
			if not has_above and not top:
				_box(items, Vector3(x, y + 2.38, z), Vector3(1.0, 0.12, 1.0), Color("435c71"))
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var side: Vector2i = cell + d
				var j: int = Lots.index(side.x, side.y)
				if j >= 0 and mask[j] == "1": continue
				_box(items, Vector3(x + float(d.x) * 0.46, y + 0.16, z + float(d.y) * 0.46),
					Vector3(0.11 if d.x != 0 else 0.93, 0.36, 0.11 if d.y != 0 else 0.93), Color("9cb1ad"))
	for i in stair_cells.size():
		var cell: Vector2i = stair_cells[i]
		var elevation := float(i) / float(maxi(1, stair_cells.size() - 1)) * FLOOR_HEIGHT
		_box(items, Vector3(float(cell.x) + 0.5, elevation + 0.07, float(cell.y) + 0.5), Vector3(0.72, 0.13, 0.72), Color("e2ac66"))
	var mesh := blocks.multimesh
	mesh.instance_count = items.size()
	for i in items.size():
		mesh.set_instance_transform(i, items[i][0])
		mesh.set_instance_color(i, items[i][1])
	_request_frame()

func _request_frame() -> void:
	if is_inside_tree() and is_visible_in_tree(): viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _sync() -> void:
	if not camera.is_inside_tree(): return
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if top else Camera3D.PROJECTION_PERSPECTIVE
	camera.size = distance
	var offset := Vector3(0.0, distance, 0.0) if top else Vector3(sin(yaw) * 0.72, 0.69, cos(yaw) * 0.72) * distance
	camera.position = target + offset
	camera.look_at(target, Vector3.FORWARD if top else Vector3.UP)
	_request_frame()
