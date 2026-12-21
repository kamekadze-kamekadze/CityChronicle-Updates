extends Control
## Local building preview; pointer gestures never emit a purchase or an edit.

signal cell_selected(cell: Vector2i)

const Lots = preload("res://lots.gd")
const FLOOR_HEIGHT := 2.6
const MIN_DISTANCE := 4.0
const MAX_DISTANCE := 30.0
const CENTER := Vector3(7.5, 0.0, 1.0)
const GRID_SHADER := preload("res://stair_grid_0463.gdshader")
# A continuous cap avoids the old 768 → 384 pixel cliff on a 1 px resize.
const MAX_GRID_SIZE := Vector2(1024, 640)
const MAX_LOT_GRID_SIZE := Vector2(768, 512)
const GRID_TILE_TOP := 0.025
const LOT_TOP := -0.095

var high_detail := false
var target := CENTER
var yaw := 0.65
var distance := 16.0
var floor_index := 0
var top := false
var inspecting := false
var camera := Camera3D.new()
var viewport := SubViewport.new()
var surface := TextureRect.new()
var blocks := MultiMeshInstance3D.new()
var fingers: Dictionary = {}
var pointer_drag := false
var ground_mask := ""
var upper_mask := ""
var stair_cells: Array = []
var draft_ok := true
var placement_enabled := false
var tap_finger := -1
var tap_origin := Vector2.ZERO
var tap_mouse := false
var tap_possible := false
var stair_color := Color("e2ac66")
var stair_overlay := MultiMeshInstance3D.new()
var context_walls: Dictionary = {}
var context_items: Array[Rect2] = []


func _ready() -> void:
	custom_minimum_size = Vector2(220, 196)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# The editor owns all gestures; the SubViewport is only a drawing surface.
	viewport.gui_disable_input = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.msaa_3d = Viewport.MSAA_2X if high_detail else Viewport.MSAA_DISABLED
	add_child(viewport)
	surface.name = "PreviewImage"
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.stretch_mode = TextureRect.STRETCH_SCALE
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(surface)
	surface.texture = viewport.get_texture()
	var backdrop := WorldEnvironment.new()
	backdrop.environment = Environment.new()
	backdrop.environment.background_mode = Environment.BG_COLOR
	backdrop.environment.background_color = Color("142935")
	viewport.add_child(backdrop)
	viewport.add_child(camera)
	camera.near = 0.2
	camera.far = 85.0
	camera.current = true
	blocks.name = "GridAndStructure"
	viewport.add_child(blocks)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var box := BoxMesh.new()
	var material := ShaderMaterial.new()
	material.shader = GRID_SHADER
	box.material = material
	mm.mesh = box
	blocks.multimesh = mm
	viewport.add_child(stair_overlay)
	var overlay := MultiMesh.new()
	overlay.transform_format = MultiMesh.TRANSFORM_3D
	overlay.use_colors = true
	var overlay_mesh := BoxMesh.new()
	var ghost := StandardMaterial3D.new()
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.vertex_color_use_as_albedo = true
	overlay_mesh.material = ghost
	overlay.mesh = overlay_mesh
	stair_overlay.multimesh = overlay
	visibility_changed.connect(_preview_visibility)
	resized.connect(_fit_render_target)
	get_viewport().size_changed.connect(_fit_render_target)
	_fit_render_target()
	_rebuild()
	_sync()

func _fit_render_target() -> void:
	# Window/container layout can finish after the preview begins leaving the tree.
	var parent_viewport := get_viewport()
	if not is_inside_tree() or not is_instance_valid(parent_viewport):
		return
	var transform := parent_viewport.get_final_transform() * get_global_transform_with_canvas()
	var physical := size * transform.get_scale().abs().max(Vector2.ONE)
	var limit := MAX_GRID_SIZE if high_detail else MAX_LOT_GRID_SIZE
	var ratio := maxf(1.0, maxf(physical.x / limit.x, physical.y / limit.y))
	var desired := Vector2i((physical / ratio).round()).max(Vector2i(2, 2))
	if viewport.size != desired:
		viewport.size = desired
	_request_frame()


func _preview_visibility() -> void:
	if not is_visible_in_tree():
		fingers.clear()
		pointer_drag = false
		tap_possible = false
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
	# Releases reach us even if the finger leaves the preview.
	if event is InputEventScreenTouch and not event.pressed and fingers.has(event.index):
		if event.index == tap_finger and not event.canceled:
			_finish_tap(get_global_transform_with_canvas().affine_inverse() * event.position)
		touch_up(event.index)
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and pointer_drag:
		pointer_drag = false
		if tap_mouse: _finish_tap(get_global_transform_with_canvas().affine_inverse() * event.position)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_down(event.index, event.position)
			tap_possible = fingers.size() == 1
			tap_finger = event.index
			tap_origin = event.position
		else: touch_up(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		if tap_origin.distance_to(event.position) > 9.0: tap_possible = false
		if not tap_possible or not placement_enabled: touch_motion(event.index, event.position)
		accept_event()
	elif event is InputEventMouseButton and fingers.is_empty() and event.device != InputEvent.DEVICE_ID_EMULATION:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				pointer_drag = event.pressed
				if event.pressed:
					tap_mouse = true
					tap_possible = true
					tap_origin = event.position
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: zoom(0.88)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: zoom(1.14)
		accept_event()
	elif event is InputEventMouseMotion and pointer_drag and fingers.is_empty() and event.device != InputEvent.DEVICE_ID_EMULATION:
		if tap_origin.distance_to(event.position) > 9.0: tap_possible = false
		if not tap_possible or not placement_enabled: pan(event.relative)
		accept_event()

func _finish_tap(position: Vector2) -> void:
	var select := tap_possible and placement_enabled and is_visible_in_tree() and tap_origin.distance_to(position) <= 9.0
	tap_possible = false
	if not select or not Rect2(Vector2.ZERO, size).has_point(position) or viewport.size.x <= 1 or viewport.size.y <= 1: return
	var point := position * Vector2(viewport.size) / size
	var hit = Plane(Vector3.UP, GRID_TILE_TOP).intersects_ray(camera.project_ray_origin(point), camera.project_ray_normal(point))
	if hit is Vector3:
		var cell := Vector2i(floori(hit.x), floori(hit.z))
		if Lots.index(cell.x, cell.y) >= 0: cell_selected.emit(cell)

func set_context(plan: Dictionary, layout: Dictionary) -> void:
	context_walls = Lots.outline(plan) if plan.has("edges") and plan.has("tiles") else {}
	context_items.clear()
	if not layout.is_empty():
		var interior = load("res://interior.gd")
		for item in layout:
			var placement: Variant = layout[item]
			if placement is Array and placement.size() == 3 and interior.product(item):
				context_items.append(interior.bounds(item, placement, plan))
	_rebuild()

func set_stair_tint(color: Color) -> void:
	if stair_color == color: return
	stair_color = color
	_rebuild()

func set_plan(ground: String, upper: String = "", stairs: Array = [], allowed: bool = true, tint: Color = Color.TRANSPARENT) -> void:
	var color := stair_color if tint.a == 0.0 else tint
	if ground_mask == ground and upper_mask == upper and stair_cells == stairs and draft_ok == allowed and stair_color == color: return
	stair_color = color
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
	if floor_index == 0:
		for key: String in context_walls:
			if context_walls[key] not in ["wall", "window", "door"]: continue
			var axis := key.split(",")
			if axis.size() != 3: continue
			var horizontal := axis[0] == "h"
			var point := Vector3(float(axis[1]) + (0.5 if horizontal else 0.0), 0.32, float(axis[2]) + (0.0 if horizontal else 0.5))
			_box(items, point, Vector3(0.94 if horizontal else 0.09, 0.64, 0.09 if horizontal else 0.94), Color("65919d"))
		for box in context_items:
			var point := box.get_center()
			_box(items, Vector3(point.x, 0.25, point.y), Vector3(box.size.x, 0.5, box.size.y), Color("a57259"))
	items.append_array(_grid_draw_items())
	_apply_mesh(blocks.multimesh, items)
	_update_stairs()
	_request_frame()

func _grid_tile(items: Array, cell: Vector2i, height: float, thickness: float, tint: Color) -> void:
	var shape := Transform3D(Basis.from_scale(Vector3(0.998, thickness, 0.998)),
		Vector3(cell.x + 0.5, height - thickness * 0.5, cell.y + 0.5))
	items.append([shape, Color(tint, 1.0), 0.5 if tint.a >= 0.5 else 1.0])


func _grid_draw_items() -> Array:
	var items: Array = []
	var selected := {}
	for cell in stair_cells:
		selected[cell] = true
	var masks: Array[String] = [ground_mask, upper_mask]
	for level in 2:
		var mask := masks[level]
		if level > floor_index and not inspecting: continue
		if mask.length() != Lots.W * Lots.D: continue
		var top_y := float(level) * FLOOR_HEIGHT + GRID_TILE_TOP
		for i in mask.length():
			if mask[i] != "1": continue
			var cell: Vector2i = Lots.cell(i)
			var tint := Color("698ea0") if level != floor_index else Color("5bb49a") if draft_ok else Color("bc7170")
			if level == 0 and selected.has(cell): tint = stair_color
			_grid_tile(items, cell, top_y, 0.10, tint)
	# Unsupported cells stay visible, without drawing a second coplanar face over a floor tile.
	for location: Vector2i in selected:
		var i: int = Lots.index(location.x, location.y)
		if i >= 0 and ground_mask.length() == Lots.W * Lots.D and ground_mask[i] == "1": continue
		_grid_tile(items, location, LOT_TOP + 0.025, 0.018, stair_color)
	# The opening outline only appears in an actual hole on the visible upper floor.
	if floor_index == 1 or inspecting:
		for i in range(1, stair_cells.size() - 1):
			var cell: Vector2i = stair_cells[i]
			var j: int = Lots.index(cell.x, cell.y)
			if j >= 0 and upper_mask.length() == Lots.W * Lots.D and upper_mask[j] == "1": continue
			_grid_tile(items, cell, FLOOR_HEIGHT + GRID_TILE_TOP, 0.018, Color(stair_color, 0.0))
	return items


func _apply_mesh(mesh: MultiMesh, items: Array) -> void:
	mesh.instance_count = items.size()
	for i in items.size():
		mesh.set_instance_transform(i, items[i][0])
		mesh.set_instance_color(i, items[i][1])
		if mesh.use_custom_data:
			var kind: float = items[i][2] if items[i].size() > 2 else 0.0
			mesh.set_instance_custom_data(i, Color(kind, 0.0, 0.0, 0.0))

func _beam(items: Array, a: Vector3, b: Vector3, thickness: float, tint: Color) -> void:
	var delta := b - a
	if delta.length_squared() < 0.00001: return
	var direction := delta.normalized()
	var basis := Basis.looking_at(direction, Vector3.RIGHT if absf(direction.y) > 0.999 else Vector3.UP)
	items.append([Transform3D(basis.scaled_local(Vector3(thickness, thickness, delta.length())), (a + b) * 0.5), tint])

func _update_stairs() -> void:
	if stair_overlay.multimesh == null: return
	var items: Array = []
	var route: Array[Vector3] = []
	for i in stair_cells.size():
		var cell: Vector2i = stair_cells[i]
		var y := float(i) / float(maxi(1, stair_cells.size() - 1)) * FLOOR_HEIGHT
		route.append(Vector3(float(cell.x) + 0.5, y + 0.07, float(cell.y) + 0.5))
	var body := stair_color.darkened(0.10)
	var rails := stair_color.lightened(0.32)
	for i in range(route.size() - 1):
		var a := route[i]
		var b := route[i + 1]
		var flat := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		var perpendicular := Vector3(-flat.z, 0.0, flat.x)
		for step in 4:
			var at := a.lerp(b, float(step) / 4.0)
			_box(items, at, Vector3(0.28, 0.15, 0.72) if absf(flat.x) > 0.5 else Vector3(0.72, 0.15, 0.28), body)
		for side in [-0.39, 0.39]:
			var base := perpendicular * float(side)
			var post := Vector3.UP * 0.78
			_beam(items, a + base, a + base + post, 0.045, rails)
			_beam(items, a + base + post, b + base + post, 0.052, rails)
		var arrow := a.lerp(b, 0.73) + Vector3.UP * 0.2
		var arrow_color := Color("e4fff0")
		_beam(items, arrow - flat * 0.32, arrow, 0.046, arrow_color)
		for side in [-0.13, 0.13]:
			_beam(items, arrow, arrow - flat * 0.15 + perpendicular * float(side), 0.046, arrow_color)
	if not route.is_empty():
		_box(items, route.front(), Vector3(0.86, 0.08, 0.86), Color("ffce70"))
		_box(items, route.back(), Vector3(0.86, 0.10, 0.86), rails)
	_apply_mesh(stair_overlay.multimesh, items)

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
