extends SubViewportContainer
const Housing = preload("res://housing.gd")
var view = SubViewport.new()
var camera = Camera3D.new()
var stage = Node3D.new()
var rooms = []
var actor
var path = []
var phase = 0.0
var selected = 0
var game
var visiting = false
var room_no
var focus_item
var doing = ""
var return_spot = null
var timer = 0.0
var dust_root: Node3D
var fixture_lights: Node3D
var dust_count := -1
var last_lighting := []
var sun: DirectionalLight3D
signal used
signal arrived(index)

func block(x, y, z, w, h, d, color):
	return game.block(stage, Vector3(x, y, z), Vector3(w, h, d), color)

func setup(g, n, finish, live):
	game = g
	room_no = n
	visiting = live
	if not is_instance_valid(sun):
		custom_minimum_size = Vector2(530, 316)
		stretch = true
		view.own_world_3d = true
		add_child(view)
		view.add_child(stage)
		stage.add_child(camera)
		camera.make_current()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("132d3a")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = 0.62
		camera.environment = env
		sun = DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55, -35, 0)
		sun.light_energy = 0.73
		sun.light_color = Color("fff1d7")
		sun.directional_shadow_max_distance = 68
		sun.shadow_opacity = 0.48
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		stage.add_child(sun)
	else:
		# A real layout change replaces geometry inside the existing render
		# target, not the viewport/camera that are displayed by the client.
		if is_instance_valid(actor): reset_task_pose()
		for child in stage.get_children():
			if child != camera and child != sun and child != actor: child.free()
		solid_walls = Node3D.new()
		cut_walls = Node3D.new()
		rear = Node3D.new()
		west = Node3D.new()
		east = Node3D.new()
		cut_rear = Node3D.new()
		cut_west = Node3D.new()
		cut_east = Node3D.new()
		leaves.clear()
		models.clear()
		path.clear()
		focus_item = null
		editing = ""
		doing = ""
		target = ""
		timer = 0.0
	last_lighting = []
	dust_count = -1
	scoped_shadows()
	var kind = I.kind(n)
	rooms = ["Кухня", "Спальня", "Зал", "Кабинет"].slice(0, kind + 1)
	if kind == 0: rooms[0] = "Студия"
	plan = I.design(g.me if g.me.room == n else {}, n)
	var rec = g.latest.get("estate", {}).get(str(int(n)), {})
	if rec.has("tiles") and g.me.room != n:
		plan = g.me.get("plans", {}).get(str(int(n)), I.L.plan(rec.tiles)) if rec.owner == g.me.id else I.L.plan(rec.tiles)
	var width = I.span(n, plan)
	var depth = I.depth(n, plan)
	var mid = depth * 0.5 - 4
	camera.size = maxf(width + 1, depth * 1.83 if live else depth * 1.52)
	camera.position = Vector3(width * 0.5, 14, 9.5 + mid)
	camera.look_at(Vector3(width * 0.5, 0, mid - 0.85))
	if plan.has("tiles"):
		var box = I.L.bounds(plan)
		var focus = Vector3(box.get_center().x, 0.55, box.get_center().y)
		camera.size = maxf(box.size.x + 1, (box.size.y + 1.75) * 1.8)
		camera.position = focus + Vector3(0, 16, 8)
		camera.look_at(focus)
	var paint = Housing.PAINT[int(finish)]
	if not plan.has("tiles"): block(width * 0.5, - 0.22, mid, width + 0.24, 0.44, depth + 0.24, "705648")
	if not plan.has("tiles"): block(width * 0.5, - 0.33, mid, width + 0.42, 0.17, depth + 0.42, "d4c6ab")
	construct(width, paint, finish)
	var level = int(g.me.get("lighting", 0)) if live else 0
	for x in ([] if plan.has("tiles") else [1.3, width - 1.4]):
		panel(rear, x, 1.81, -3.86, 0.24, 0.48, 0.08, "674631")
		panel(rear, x, 1.88, -3.75, 0.39, 0.27, 0.23, "fff0bc" if level else "d5b690")
		if level: glow(Vector3(x, 1.85, -3.3), 3.8, 0.85)
	for x in ([] if plan.has("tiles") else [width * 0.28, width * 0.74]):
		var z = mid + 0.75
		game.block(solid_walls, Vector3(x, 2.42, z), Vector3(0.15, 0.12, 0.15), "473633", true)
		game.block(solid_walls, Vector3(x, 2.27, z), Vector3(0.045, 0.25, 0.045), "8c6742", true)
		game.block(solid_walls, Vector3(x, 2.12, z), Vector3(0.85, 0.18, 0.85), "bf895a", true)
		game.block(solid_walls, Vector3(x, 2.01, z), Vector3(0.74, 0.07, 0.74), "fff4c9" if level == 2 else "d2beab", true)
		if level == 2: glow(Vector3(x, 1.94, z), 5.8, 0.85)
	if external and not plan.has("tiles"):
		preload("res://decor.gd").new().garden(self, width, depth)
	for group in [stage, solid_walls, cut_walls, rear, west, east, cut_rear, cut_west, cut_east]:
		preload("res://decor.gd").batch(group)
	layout = I.layout(g.me if g.me.room == n else {}, n)
	if plan.has("tiles") and g.me.room != n: layout = I.layout(g.me, n) if rec.owner == g.me.id else {}
	for k in layout: furniture(k, layout[k])
	dust_root = Node3D.new()
	stage.add_child(dust_root)
	fixture_lights = Node3D.new()
	stage.add_child(fixture_lights)
	if live:
		nav = I.grid(n, layout, plan)
		if not is_instance_valid(actor): refresh_actor()
		refresh_room_state()
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else: view.render_target_update_mode = SubViewport.UPDATE_ONCE

func scoped_shadows():
	if is_instance_valid(sun):
		sun.shadow_enabled = external and (not game.has_node("Sun") or game.get_node("Sun").shadow_enabled)

func refresh_actor():
	var old = actor
	var pose: Transform3D = old.transform if is_instance_valid(old) else Transform3D(Basis.IDENTITY,Vector3(I.entry(plan).x,0.1,I.entry(plan).y))
	var years: int = game.CharacterAppearance.years(game.me, int(game.latest.get("minutes", 0)))
	actor = game.person("", game.me.get("look"), game.me.get("style"), years, str(game.me.get("work_uniform", "")))
	actor.reparent(stage, false)
	actor.position = pose.origin
	actor.rotation = pose.basis.get_rotation_quaternion().get_euler()
	if is_instance_valid(old):
		actor.visible = old.visible
		var prior = old.get_node_or_null("CharacterVisual")
		var fresh = actor.get_node_or_null("CharacterVisual")
		if prior and fresh and prior.clip in ["walk", "run"] and prior.animation and prior.animation.current_animation_length > 0.0:
			fresh.explicit_phase = prior.animation.current_animation_position / prior.animation.current_animation_length
		old.free()

func cancel_task():
	path.clear()
	timer = 0.0
	doing = ""
	target = ""
	reset_task_pose()

func refresh_room_state():
	if not visiting or not is_instance_valid(dust_root): return
	scoped_shadows()
	var spots: int = clampi(I.Dream.dirt(game.me), 0, 100) / 5
	if spots != dust_count:
		dust_count = spots
		var width: float = I.span(room_no, plan)
		var depth: float = I.depth(room_no, plan)
		while dust_root.get_child_count() < spots:
			var i := dust_root.get_child_count()
			var point := Vector2(fmod(i * 3.17 + 1.5, width), fmod(i * 2.33 + 0.5, depth) - 4)
			var stain = game.block(dust_root, Vector3(point.x, 0.031, point.y), Vector3(0.23, 0.009, 0.16), "786555", true)
			if plan.has("tiles") and not I.L.has(plan, floori(point.x), floori(point.y)): stain.set_meta("outside_floor", true)
		for i in range(dust_root.get_child_count()):
			var stain := dust_root.get_child(i) as Node3D
			stain.visible = i < spots and not stain.get_meta("outside_floor", false)
	var flags := [game.me.get("light", false), game.me.get("dim", false)]
	if flags == last_lighting: return
	var initial := last_lighting.is_empty()
	last_lighting = flags
	for child in fixture_lights.get_children(): child.free()
	var count := 0
	for k in layout:
		if I.base(k) not in ["lamp", "pendant"]: continue
		if not initial:
			models[k].free()
			furniture(k, layout[k])
		if flags[0] and count < 4:
			glow(models[k].position + Vector3.UP * 1.66, 4.8, 0.46 if flags[1] else 1.28, fixture_lights)
			count += 1

const I = preload("res://interior.gd")
var nav
var layout = {}
var models = {}
var editing = ""
var last_point = Vector2.INF
var target = ""
signal placed(point)
signal picked_item(key)

func glow(pos, radius, energy, parent: Node3D = stage):
	var lamp = OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = Color("ffd699")
	lamp.light_energy = energy
	lamp.omni_range = radius
	parent.add_child(lamp)

func furniture(k, v):
	var group = Node3D.new()
	stage.add_child(group)
	var start = stage.get_child_count()
	I.model(self, k, 0, 0, game.me.get("light", false))
	for child in stage.get_children().slice(start):
		if child is MeshInstance3D and plan.get("colors", {}).has(k):
			var c = child.material_override.albedo_color
			child.material_override.albedo_color = c.lerp(Color(I.COLORS[int(plan.colors[k])]), 0.68)
		if child is MeshInstance3D:
			var finish = int(plan.get("surface", {}).get(k, 0))
			var mat = child.material_override
			if finish == 1:
				mat.roughness = 0.18
				mat.metallic = 0.48
				mat.albedo_color = mat.albedo_color.lerp(Color("b3c7d0"), 0.35)
			elif finish == 2:
				mat.albedo_texture = I.Dream.grain()
				mat.roughness = 0.96
				mat.albedo_color = mat.albedo_color.lerp(Color("b57d4b"), 0.42)
		child.reparent(group, false)
	var ratio = I.footprint(k, plan) / I.SIZES[I.base(k)]
	group.scale = Vector3(ratio.x, 1, ratio.y)
	group.position = Vector3(v[0], 0, v[1])
	group.rotation.y = int(v[2]) * PI * 0.5
	models[k] = group

func ghost(k, v, ok):
	if not models.has(k): furniture(k, v)
	models[k].position = Vector3(v[0], 0, v[1])
	models[k].rotation.y = int(v[2]) * PI * 0.5
	if focus_item: focus_item.queue_free()
	var rect = I.bounds(k, v, plan)
	focus_item = block(v[0], 0.06, v[1], rect.size.x + 0.16, 0.06, rect.size.y + 0.16, "53df9a" if ok else "ff544d")

func route(point):
	var origin = Vector2i(roundi(actor.position.x * 4), roundi(actor.position.z * 4))
	var goal = Vector2i((point * 4).round())
	if not nav.region.has_point(goal) or nav.is_point_solid(goal): return false
	var cells = nav.get_id_path(origin, goal)
	if cells.is_empty(): return false
	path = []
	for c in cells: path.append(Vector3(c.x * 0.25, 0.1, c.y * 0.25))
	return true

func perform(i, key, item = ""):
	if doing != "" or editing != "": return false
	target = item
	if target == "":
		target = {"rest": "bed", "make": "bed", "watch": "sofa", "nap": "sofa", "study": "desk", "read": "desk", "wash": "shower", "toilet": "wc", "cook": "stove", "soup": "stove", "snack": "fridge", "open": "fridge"}.get(key, "")
	var point = I.entry(plan)
	if target != "" and layout.has(target): point = I.approach(nav, target, layout[target])
	if point == null: return false
	if not route(point): return false
	selected = i
	doing = key
	return true

func visit(i):
	if plan.has("tiles"): return
	if doing != "" or editing != "" or not visiting or i < 0 or i >= rooms.size(): return
	selected = i
	if plan.get("compact", false) and i >= 2:
		var target_point = I.approach(nav, "desk" if i == 3 else "sofa", layout.desk if i == 3 else layout.sofa)
		if route(target_point): return
	var x = 5 + 4 * i
	for z in [1.25, 2.25, 3.25, 0.5]:
		if route(Vector2(x, z)): return
	arrived.emit(i)

func _gui_input(e):
	if external: return
	if not visiting or doing != "": return
	var touch = e is InputEventScreenTouch and e.pressed
	var mouse = e is InputEventMouseButton and e.pressed and e.button_index == 1
	var drag = editing != "" and (e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask & 1))
	if touch or mouse or drag:
		var eye = camera.project_ray_origin(e.position)
		var point = Plane(Vector3.UP, 0).intersects_ray(eye, camera.project_ray_normal(e.position))
		if point == null: return
		var p = Vector2(point.x, point.z)
		if editing != "":
			var snapped = (p * 4).round() / 4
			if snapped != last_point or not drag:
				last_point = snapped
				placed.emit(snapped)
			return
		var nearest = INF
		var hit_key = ""
		for k in layout:
			var r = I.bounds(k, layout[k], plan)
			var h = {"bed": 0.9, "lamp": 1.9, "shelf": 1.88, "desk": 2, "low": 0.85, "table": 0.85}.get(k, 1.45)
			var hit = AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, h, r.size.y)).intersects_ray(eye, camera.project_ray_normal(e.position))
			if hit != null and eye.distance_to(hit) < nearest:
				hit_key = k
				nearest = eye.distance_to(hit)
		if hit_key != "":
			picked_item.emit(hit_key)
			return
		visit(maxi(0, I.area(p, room_no, plan)))

var leaves = []
func add_door(mid, vertical, style = 0):
	var direction = Vector2.DOWN if vertical else Vector2.RIGHT
	var start = mid - direction * 0.445
	var pair = []
	for parent in [solid_walls, cut_walls]:
		var pivot = Node3D.new()
		parent.add_child(pivot)
		pivot.position = Vector3(start.x, 0, start.y)
		pivot.rotation.y = - PI / 2 if vertical else 0.0
		var h = 2.04 if parent == solid_walls else 0.27
		panel(pivot, 0.445, h * 0.5 + 0.045, 0, 0.89, h, 0.074, ["995635", "ede9d9", "324859"][style])
		for side in [-1, 1]:
			if h > 1:
				for y in [0.53, 1.54]:
					panel(pivot, 0.445, y, side * 0.042, 0.69, 0.76, 0.018, ["c58754", "fffdf0", "97d7e2"][style])
				panel(pivot, 0.78, 1.04, side * 0.07, 0.07, 0.21, 0.055, "59351e")
			panel(pivot, 0.73, h * 0.5 + 0.05, side * 0.105, 0.17, 0.052, 0.06, "ffcc69")
		pair.append(pivot)
	leaves.append([mid, pair, - PI / 2 if vertical else 0.0])

var mop_handle
func gesture():
	var left = actor.get_child(1)
	var right = actor.get_child(3)
	var t = timer
	var wave = sin(t * 8)
	var k = I.base(target)
	var obj = models.get(target)
	left.rotation.x = -1.1 + 0.32 * sin(t * 10)
	match doing:
		"mop", "tidy", "runner", "scrub":
			if not mop_handle:
				mop_handle = Node3D.new()
				actor.add_child(mop_handle)
				game.block(mop_handle, Vector3(0, 0.6, 0), Vector3(0.045, 1.35, 0.045), "eca958")
				game.block(mop_handle, Vector3(0, 0, 0), Vector3(0.52, 0.08, 0.21), "7acdc9")
			# Keep both hand grips inside this pilot's reach; the head still sweeps.
			mop_handle.position = Vector3(0.11 * wave, -0.035, 0.275 + 0.036 * cos(t * 8))
			mop_handle.rotation.z = 0.17 * wave
			left.rotation.x = -1.25
			right.rotation.x = - 0.91
			left.rotation.z = 0.52 * wave
			right.rotation.z = 0.52 * wave
		"bath":
			actor.position = obj.to_global(Vector3(0, 0.12, 0))
			actor.rotation.x = - 0.42
			right.rotation.x = -1.1 - 0.35 * wave
		"cook", "soup", "pasta", "counter", "dishes", "hands", "basin", "wash":
			left.rotation.z = 0.42 * cos(t * 8)
			right.rotation.x = -1.15 + 0.2 * wave
			right.rotation.z = - 0.28 * cos(t * 8)
		"pc", "study", "game":
			right.rotation.x = -1.2 + 0.14 * sin(19 * t)
			left.rotation.x = -1.2 + 0.14 * cos(19 * t)
		"mirror", "kettle", "coffee", "espresso", "snack":
			right.rotation.x = -1.78 + 0.61 * cos(t * 4)
			right.rotation.z = - 0.35
		"open", "drawer", "chest", "night", "linen", "oven", "micro", "washer":
			actor.rotation.x = 0.25 + 0.24 * sin(t * 4)
			right.rotation.x = -1.3 + 0.35 * wave
			if k == "drawer": obj.get_child(2).position.z = 0.376 + 0.21 * sin(t * 1.9)
		"plant", "vase":
			left.rotation.z = 0.48 * sin(t * 5)
			for j in range(3, obj.get_child_count(), 2): obj.get_child(j).rotation.z = 0.16 * wave
		"vacuum":
			obj.position += obj.basis.z * 0.34 * get_process_delta_time() * cos(t * 4)
			obj.rotation.y += get_process_delta_time() * 1.1
		"art", "tv", "news", "watch":
			actor.rotation.y += 0.21 * sin(t * 3)
			left.rotation.x = - 0.12
		"switcher", "pendant", "lamp", "dim", "hood":
			right.rotation.x = -1.65 * sin(t * 1.9)
		"read", "shelf", "sort":
			left.rotation.x = -1.27
			right.rotation.x = -1.27 + 0.15 * wave
			right.rotation.z = - 0.38
		"stretch", "make":
			right.rotation.x = -1.3 + 1.12 * wave
			left.rotation.x = right.rotation.x

const SEAT_HEIGHT := {"sofa": 0.755, "chair": 0.66, "office": 0.61, "bench": 0.584, "pouf": 0.584, "wc": 0.91}

static func seat_height(item: String) -> float:
	var base: String = I.base(item)
	var style: int = I.style(item)
	if style == 0 or base == "office": return SEAT_HEIGHT.get(base, 0.0)
	if base == "wc": return 0.72
	if base == "bench" and style == 1: return 0.66
	if base in ["sofa", "chair", "bench", "pouf"]: return 0.625
	return SEAT_HEIGHT.get(base, 0.0)

func bed_anchor(furniture_model: Node3D, item: String) -> Vector3:
	var visual := actor.get_node_or_null("CharacterVisual") as Node3D
	var appearance_scale := visual.scale if visual else Vector3.ONE
	var body_scale: Vector3 = actor.scale * appearance_scale
	var standard: bool = I.style(item) == 0
	var depth := 1.011 if standard else 0.915
	var length_factor := maxf(0.1, furniture_model.scale.z)
	var foot := clampf(1.62 * body_scale.y - (0.82 if standard else 0.88) * length_factor, 0.62, 1.30 * length_factor)
	return furniture_model.to_global(Vector3(-0.68 if standard else -0.66, depth + 0.11 * body_scale.z, foot / length_factor))

func reset_task_pose():
	actor.set_meta("character_pose", "")
	actor.set_meta("character_action", "")
	actor.remove_meta("character_action_phase")
	actor.remove_meta("character_right_target")
	actor.remove_meta("character_left_target")
	actor.remove_meta("character_seat_height")
	if return_spot != null:
		actor.position = return_spot
		return_spot = null
	actor.rotation.x = 0.0
	for j in range(4): actor.get_child(j).rotation = Vector3.ZERO
	for j in [0, 2]: actor.get_child(j).get_child(1).rotation = Vector3.ZERO
	if is_instance_valid(mop_handle):
		mop_handle.queue_free()
		mop_handle = null

func _process(dt):
	if not visiting: return
	if actor and actor.visible:
		var pos = Vector2(actor.position.x, actor.position.z)
		for leaf in leaves:
			var goal = leaf[2] + (PI / 2 if pos.distance_to(leaf[0]) < 1.35 else 0.0)
			for pivot in leaf[1]:
				pivot.rotation.y = move_toward(pivot.rotation.y, goal, dt * 6.5)
	if path.is_empty():
		game.publish_character_motion(actor, actor.position, dt)
		if doing == "":
			if game.phone_gesture_active():
				actor.set_meta("character_pose", "domestic")
				actor.set_meta("character_action", "phone")
			elif actor.get_meta("character_action", "") == "phone":
				actor.set_meta("character_pose", "")
				actor.set_meta("character_action", "")
			return
		if timer == 0: return_spot = actor.position
		timer += dt
		var furniture_model := models.get(target) as Node3D
		var base: String = I.base(target)
		actor.rotation.y = PI + (furniture_model.rotation.y if furniture_model else 0.0)
		actor.set_meta("character_pose", "domestic")
		actor.set_meta("character_action", doing)
		actor.set_meta("character_action_phase", clampf(timer / 1.65, 0.0, 1.0))
		if furniture_model and base == "shower" and doing in ["wash", "rinse"]:
			var tray := 0.34 if I.style(target) == 0 else 0.28
			actor.position = furniture_model.to_global(Vector3(0, tray, 0.05))
			actor.get_child(1).rotation.x = -1.5 + 0.3 * sin(timer * 12)
			actor.get_child(3).rotation.x = -1.5 - 0.3 * sin(timer * 12)
		elif furniture_model and base == "bed" and doing in ["rest", "nap"]:
			actor.set_meta("character_pose", "sleep")
			actor.rotation = Vector3(-PI / 2, furniture_model.rotation.y, 0)
			actor.position = bed_anchor(furniture_model, target)
		elif furniture_model and SEAT_HEIGHT.has(base) and (base != "wc" or doing == "toilet"):
			actor.set_meta("character_pose", "sit")
			actor.rotation.y = furniture_model.rotation.y
			actor.position = furniture_model.to_global(Vector3(0, 0.1, 0.26 if base == "sofa" else 0.11))
			actor.set_meta("character_seat_height", seat_height(target) - 0.1)
			for j in [0, 2]:
				actor.get_child(j).rotation.x = -1.45
				actor.get_child(j).get_child(1).rotation.x = 1.45
		else:
			gesture()
			if is_instance_valid(mop_handle):
				actor.set_meta("character_right_target", mop_handle.to_global(Vector3(0, 1.17, 0)))
				actor.set_meta("character_left_target", mop_handle.to_global(Vector3(0, 1.07, 0)))
		if doing == "office": actor.rotation.x = - 0.19 * sin(timer * 1.9)
		if timer >= 1.65:
			timer = 0
			doing = ""
			reset_task_pose()
			used.emit()
		return
	var diff = path[0] - actor.position
	if actor.get_meta("character_action", "") == "phone":
		actor.set_meta("character_pose", "")
		actor.set_meta("character_action", "")
	if diff.length() > 0.01: actor.rotation.y = atan2(diff.x, diff.z)
	var origin: Vector3 = actor.position
	actor.position = actor.position.move_toward(path[0], dt * 4.8)
	# Indoors the controller's 4.8 m/s keeps navigation snappy; visually it is
	# a brisk walk, not the separate sprint action used outdoors.
	game.publish_character_motion(actor, origin, dt)
	phase += dt * 12
	if actor.position.distance_to(path[0]) < 0.01: path.pop_front()
	var swing = 0 if path.is_empty() else sin(phase) * 0.5
	for i in range(4): actor.get_child(i).rotation.x = swing if i in [0, 3] else - swing
	if path.is_empty() and doing == "": arrived.emit(selected)

var plan = {}
var solid_walls = Node3D.new()
var cut_walls = Node3D.new()
var external = false
var rear = Node3D.new()
var west = Node3D.new()
var east = Node3D.new()
var cut_rear = Node3D.new()
var cut_west = Node3D.new()
var cut_east = Node3D.new()

func reveal(high, angle):
	solid_walls.visible = high
	cut_walls.visible = not high
	rear.visible = high or cos(angle) > 0.08
	west.visible = high or sin(angle) > 0.12
	east.visible = high or sin(angle) < - 0.12
	cut_rear.visible = not rear.visible
	cut_west.visible = not west.visible
	cut_east.visible = not east.visible
func panel(parent, x, y, z, sx, sy, sz, tint):
	return game.block(parent, Vector3(x, y, z), Vector3(sx, sy, sz), tint)

func construct(width, paint, finish):
	stage.add_child(solid_walls)
	stage.add_child(cut_walls)
	for h in [rear, west, east, cut_rear, cut_west, cut_east]: stage.add_child(h)
	reveal(false, 0)
	var edges = I.L.outline(plan) if plan.has("tiles") else plan.edges
	for id in edges:
		var r = I.segment(id)
		var mid = r.get_center()
		var c = I.COLORS[int(plan.paint[id])] if plan.paint.has(id) else (paint if mid.y == -4 else "e9d4b4")
		var vertical = id.begins_with("v")
		var w = r.size.x
		var d = r.size.y
		var type = edges[id]
		var full = rear if mid.y == -4 else solid_walls
		var cut = cut_rear if full == rear else cut_walls
		panel(full, mid.x, 2.43, mid.y, w + 0.055, 0.105, d + 0.055, "f8e7c6")
		if type != "door":
			panel(full, mid.x, 0.11, mid.y, w + 0.035, 0.2, d + 0.035, "ede1ce")
			panel(cut, mid.x, 0.34, mid.y, w + 0.035, 0.065, d + 0.035, "fff3d5")
		if type == "door":
			if id != "h,5,6" or not plan.has("tiles"): add_door(mid, vertical, int(plan.get("trim", {}).get(id, 0)))
			for side in [ - 0.47, 0.47]:
				panel(full, mid.x + (0 if vertical else side), 1.05, mid.y + (side if vertical else 0), 0.09, 2.1, 0.09, "955e3e")
			panel(full, mid.x, 2.23, mid.y, w, 0.35, d, c)
			panel(cut, mid.x, 0.028, mid.y, w, 0.045, d, "eac282")
		else:
			panel(cut, mid.x, 0.16, mid.y, w, 0.32, d, "66cfe4" if type == "window" else c)
			if type == "window":
				panel(full, mid.x, 0.43, mid.y, w, 0.86, d, c)
				panel(full, mid.x, 1.43, mid.y, w, 1.14, d, "92cde0")
				panel(full, mid.x, 2.2, mid.y, w, 0.4, d, c)
				panel(full, mid.x, 1.42, mid.y, 0.18, 1.17, 0.18, "faf5e9")
				for y in [0.84, 1.95]: panel(full, mid.x, y, mid.y, w + 0.1, 0.09, d + 0.1, "fff4d8")
				var style = int(plan.get("trim", {}).get(id, 0))
				panel(full, mid.x, 0.82, mid.y, w + 0.22, 0.07, d + 0.22, "fdf0db")
				if style == 1:
					for off in [ - 0.42, - 0.32, 0.32, 0.42]:
						panel(full, mid.x + (0 if vertical else off), 1.33, mid.y + (off if vertical else 0), 0.34 if vertical else 0.12, 1.62, 0.12 if vertical else 0.34, "b35751" if abs(off) > 0.4 else "da8872")
				elif style == 2:
					for j in range(8): panel(full, mid.x, 1.88 - j * 0.115, mid.y, w + 0.06, 0.065, d + 0.06, "faf6e2")
			else:
				panel(full, mid.x, 1.2, mid.y, w, 2.4, d, c)
				if int(plan.paint.get(id, 0)) >= 5:
					for off in [ - 0.375, - 0.125, 0.125, 0.375]:
						panel(full, mid.x + (0 if vertical else off), 1.3, mid.y + (off if vertical else 0), w + 0.01 if vertical else 0.045, 2.15, 0.045 if vertical else d + 0.01, Color(c).lightened(0.22).to_html(false))
	if plan.has("tiles"):
		for i in range(I.L.W * I.L.D):
			if plan.tiles[i] == "0": continue
			var cell = I.L.cell(i)
			var x = cell.x + 0.5
			var z = cell.y + 0.5
			var key = str(i)
			block(x, - 0.135, z, 0.995, 0.27, 0.995, "939997" if i % 2 else "9da3a3")
			if plan.floor.has(key):
				var shade = int(plan.floor[key])
				var tile = shade in [3, 4, 5, 8, 9]
				if shade == 7:
					block(x, 0.012, z, 0.999, 0.024, 0.999, "b4794c")
					continue
				if shade == 6:
					for j in range(2):
						for m in range(2):
							var across = j == m
							for t in [ - 0.125, 0.125]:
								block(x + j * 0.5 - 0.25 + (0 if across else t), 0.012, z + m * 0.5 - 0.25 + (t if across else 0), 0.493 if across else 0.244, 0.024, 0.244 if across else 0.493, "785447" if t < 0 else "92614b")
					continue
				var strips = 2 if tile else 4
				for j in range(strips):
					for m in range(2 if tile else 1):
						block(x + (0.5 * m - 0.25 if tile else 0), 0.012, z - 0.5 + (j + 0.5) / strips, 0.49 if tile else 0.994, 0.024, 1.0 / strips - 0.009, Color(I.FLOORS[shade]).darkened(0.035 * (j % 2)).to_html(false))
		panel(solid_walls, 5.5, 1.03, 6, 0.91, 2.06, 0.085, "885639")
		panel(solid_walls, 5.8, 1.02, 5.91, 0.13, 0.05, 0.12, "efc67a")
		return
	var depth = I.depth(room_no, plan)
	for z in range(-4, 1 if plan.get("short_bath", false) else 2):
		var part = plan.get("bath", {}).get(str(z), "wall")
		if part == "remove": continue
		var key = "v,3,%d" % z
		var col = I.COLORS[int(plan.paint[key])] if plan.paint.has(key) else "e8d7ba"
		if part == "door":
			add_door(Vector2(2.65, z + 0.5), true, int(plan.get("trim", {}).get(key, 0)))
			panel(solid_walls, 2.65, 2.26, z + 0.5, 0.13, 0.29, 1, col)
			for dz in [0.04, 0.96]: panel(solid_walls, 2.65, 1.05, z + dz, 0.14, 2.1, 0.08, "955e3e")
		else:
			panel(solid_walls, 2.65, 1.2, z + 0.5, 0.13, 2.4, 1, "92cde0" if part == "window" else col)
			panel(cut_walls, 2.65, 0.16, z + 0.5, 0.13, 0.32, 1, "92cde0" if part == "window" else col)
	for x in [0, width]:
		var side = west if x == 0 else (east if x == width else solid_walls)
		for parent in [side, cut_west if x == 0 else cut_east]:
			var h = 0.32 if parent != side else 2.4
			var length = 5.42 if plan.get("short_bath", false) else 6.0
			panel(parent, x, h * 0.5, -4 + length * 0.5 if x == 2.65 else depth * 0.5 - 4, 0.13, h, length if x == 2.65 else depth, "e8d7ba")
	for side in [west, east]:
		var xx = 0 if side == west else width
		panel(side, xx, 2.43, depth * 0.5 - 4, 0.24, 0.12, depth, "fbecd3")
		panel(side, xx, 0.11, depth * 0.5 - 4, 0.2, 0.22, depth, "e7d0b7")
		var sign = 1 if side == west else -1
		for zz in [-1.25, depth - 6]:
			panel(side, xx + 0.084 * sign, 1.48, zz, 0.075, 1.42, 1.72, "6f4b36")
			panel(side, xx + 0.14 * sign, 1.48, zz, 0.03, 1.29, 1.59, "fff3d4")
			panel(side, xx + 0.17 * sign, 1.49, zz, 0.025, 1.05, 1.37, "6ca5ad")
			panel(side, xx + 0.19 * sign, 1.22, zz, 0.026, 0.51, 1.37, "447e6d")
			panel(side, xx + 0.21 * sign, 1.72, zz - 0.32, 0.025, 0.25, 0.25, "ffcd75")
	for parent in [cut_walls, solid_walls]:
		var h = 0.32 if parent == cut_walls else 2.4
		for seg in [[0, 4], [6, width]]:
			panel(parent, (seg[1] + seg[0]) * 0.5, h * 0.5, depth - 4, seg[1] - seg[0], h, 0.16, "ddb892")
	var compact = plan.get("compact", false)
	var areas = {"-1": Rect2(0, -4, 2.65, 6), "0": Rect2(2.65, -4, 4.35, 6)}
	for i in range(1, rooms.size()):
		areas[str(i)] = Rect2(3 + 4 * i, -4, 4, 6)
	if compact and rooms.size() > 1:
		areas["2"] = Rect2(0, 2, 7 if rooms.size() == 4 else 11, 6)
		if rooms.size() == 4: areas["3"] = Rect2(7, 2, 4, 6)
	else: areas.hall = Rect2(0, 2, width, depth - 6)
	for id in areas:
		var r = areas[id]
		var colors = {"-1": "87acae", "0": "dfc59c", "1": "c19173", "2": "b37b53", "3": "a5775b", "hall": "bd8e66"}
		var tint = I.FLOORS[int(plan.floor[id])] if plan.floor.has(id) else colors[id]
		var tiled = int(plan.floor.get(id, 3 if id == "-1" else 0)) in [3, 4, 5, 8, 9]
		var x = r.get_center().x
		for j in range(int(r.size.y * 2)):
			var z = r.position.y + j * 0.5 + 0.25
			var color = Color(tint).darkened(float(j * 17 % 7) * 0.011)
			block(x, 0.005, z, r.size.x, 0.01, 0.497, color.to_html(false))
			if not tiled:
				var joint = r.position.x + 0.4 + float(j * 7 % 10) * 0.22
				while joint < r.end.x:
					block(joint, 0.012, z, 0.011, 0.004, 0.49, Color(tint).darkened(0.22).to_html(false))
					joint += 2.65
		if tiled:
			for j in range(1, ceili(r.size.x * 2)):
				block(r.position.x + j * 0.5, 0.013, r.get_center().y, 0.018, 0.006, r.size.y, "d1e3dc")
		for j in range(1, int(r.size.y * 2)):
			block(x, 0.013, r.position.y + j * 0.5, r.size.x, 0.006, 0.014, "d1e3dc" if tiled else Color(tint).darkened(0.22).to_html(false))
