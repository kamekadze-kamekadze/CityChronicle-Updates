extends SubViewportContainer
## Persistent, on-demand mockup of the selected live property. Drafts never
## modify the authoritative record or change the camera.
const Cottages = preload("res://cottages.gd")
const Shell = preload("res://cottage_shell_046.gd")
const Market = preload("res://property_market.gd")
const COLORS := ["c77b59", "579797", "cf9750", "899dc0"]
const ANGLES := [2.66, -2.61, PI, 0.62]
const ELEVATIONS := [0.45, 0.48, 1.39, 0.49]

var viewport := SubViewport.new()
var camera := Camera3D.new()
var house: Node3D
var index := -1
var geometry_stamp: Array = []
var roof_selection := ""
var yaw := float(ANGLES[0])
var elevation := float(ELEVATIONS[0])
var distance := 14.3
var fingers: Dictionary = {}
var pointer_drag := false
var original_quality_signature:=""

func _ready() -> void:
	stretch = true
	stretch_shrink = 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	viewport.gui_disable_input = true
	viewport.own_world_3d = true
	add_child(viewport)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.1
	camera.far = 65.0
	viewport.add_child(camera)
	camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("244453")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.68
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 155, 0)
	viewport.add_child(sun)
	visibility_changed.connect(_visibility)
	resized.connect(_request_frame)
	_sync_camera()

func _visibility() -> void:
	fingers.clear()
	pointer_drag = false
	if is_visible_in_tree(): _request_frame()
	else: viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _request_frame() -> void:
	if camera.is_inside_tree() and is_visible_in_tree():
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func show_house(game, lot: int, record: Dictionary, draft: String = "") -> void:
	var model := record.duplicate(true)
	var extras: Dictionary = model.get("extras", {})
	model.extras = extras
	if draft == "upper": model.upper = true
	elif Market.PRICES.has(draft): Market.replace_extra(extras, draft)
	var facade := Shell.facade_style(extras)
	var geometry_extras := extras.duplicate()
	for style in Market.FACADES + Market.ROOFS: geometry_extras.erase(style)
	var roof := "roof_shed" if extras.has("roof_shed") else "roof" if extras.has("roof") else ""
	var shell: Node3D = house.get_node_or_null("FootprintShell") if is_instance_valid(house) else null
	var stamp := [lot, model.get("tiles", ""), model.get("upper", false), model.get("upper_tiles", ""),
		model.get("stair", ""), model.get("facade_openings", {}), model.get("upper_facade_openings", {}),
		model.get("lease", {}).get("tenant", ""), geometry_extras]
	if index != lot:
		index = lot
		distance = 14.3
		view_angle(0)
	if stamp != geometry_stamp or not is_instance_valid(house) or (roof != roof_selection and shell == null):
		geometry_stamp = stamp
		# Construct the complete new geometric variant before removing the prior
		# one in the same frame. Never replace the camera, world, or texture.
		var old := house
		house = Cottages.create(game, viewport, lot, model)
		if is_instance_valid(old):
			viewport.remove_child(old)
			old.queue_free()
		_request_frame()
	elif shell != null:
		if roof != roof_selection:
			# The selected roof changes the slope and gable fills, so replace
			# the generated shell batches, not the house or preview world.
			Shell.add(house,model,COLORS[lot],shell,game.original_street_049.enabled(),game.original_street_049.main_quality(game.graphics_settings.values))
			_request_frame()
		elif Shell.update_facade(shell, facade, COLORS[lot]):
			_request_frame()
	roof_selection = roof
	apply_original_quality(game)

func apply_original_quality(game):
	if not is_instance_valid(house) or not game.original_street_049.enabled():return
	var q:Dictionary=game.original_street_049.main_quality(game.graphics_settings.values)
	var signature:=JSON.stringify([q,house.get_instance_id()])
	if signature==original_quality_signature:return
	original_quality_signature=signature
	preload("res://original_furniture_049.gd").apply_surface_quality(q)
	for garden in house.find_children("OriginalGarden049","Node3D",true,false):preload("res://original_garden_049.gd").apply_quality(garden,q)
	var shell:=house.get_node_or_null("FootprintShell")
	if shell and shell.get_meta("original_049_facade",false):shell.set_meta("original_049_quality",q.duplicate())
	_request_frame()

func view_angle(angle: int) -> void:
	yaw = ANGLES[angle]
	elevation = ELEVATIONS[angle]
	_sync_camera()

func _sync_camera() -> void:
	if not camera.is_inside_tree(): return
	var target := Vector3(0, 2.3, 0)
	var radius := 22.0 * cos(elevation)
	camera.position = target + Vector3(sin(yaw) * radius, 22.0 * sin(elevation), cos(yaw) * radius)
	camera.look_at(target)
	camera.size = distance
	_request_frame()

func zoom(factor: float) -> void:
	distance = clampf(distance * factor, 6.0, 25.0)
	_sync_camera()

func rotate(delta: float) -> void:
	yaw = wrapf(yaw + delta, -PI, PI)
	_sync_camera()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed: fingers.erase(event.index)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		pointer_drag = false

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed: fingers[event.index] = event.position
		else: fingers.erase(event.index)
		accept_event()
	elif event is InputEventScreenDrag and fingers.has(event.index):
		var previous: Vector2 = fingers[event.index]
		if fingers.size() == 1:
			rotate(-event.relative.x * 0.011)
		elif fingers.size() == 2:
			var keys := fingers.keys()
			var anchor: Vector2 = fingers[keys[1] if keys[0] == event.index else keys[0]]
			var old_offset := previous - anchor
			var new_offset: Vector2 = event.position - anchor
			if old_offset.length() > 12.0 and new_offset.length() > 12.0:
				distance = clampf(distance * old_offset.length() / new_offset.length(), 6.0, 25.0)
				rotate(old_offset.angle_to(new_offset))
		fingers[event.index] = event.position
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
		rotate(-event.relative.x * 0.011)
		accept_event()
