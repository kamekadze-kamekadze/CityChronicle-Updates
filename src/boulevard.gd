extends RefCounted
const Telemetry = preload("res://perf/performance_monitor.gd")
const City = preload("res://city.gd")
var game
var fronts = {}
var names = {}
var water = []
var cars = []
const STOPS = [-10.0, 10.0]
const DWELL = 3.0
var walkers = []
const Crowd = preload("res://crowd.gd")
var crowd = Crowd.new()
const R = preload("res://residents.gd")
const NPCRoutes = preload("res://npc_routes_047.gd")
const NpcPosture = preload("res://npc_posture_047.gd")
const Roads = preload("res://paths.gd")
var live_snapshot: Variant
var live_elapsed := 0.0
var living_rows := {}

func sync_living_walkers(rows: Dictionary, dt: float, focus: Vector3) -> void:
	if not is_same(live_snapshot,rows):
		live_snapshot = rows
		live_elapsed = 0.0
		living_rows.clear()
		for i in walkers.size():
			var npc = walkers[i]
			var row = rows.get(str(i),[])
			if not NPCRoutes.valid_public_row(row) or bool(row[6]):
				npc.hide()
				continue
			living_rows[str(i)] = row
			var style: Array = row[11] if row[11] is Array and row[11].size()>=7 else R.style(i)
			var fashion: Array = game.latest.get("fashion",[])
			style = preload("res://fashion.gd").dressed(style,int(fashion[i]) if i<fashion.size() else 0)
			var signature := [str(row[9]),int(row[10]),style,int(row[12]),str(row[13])]
			if npc.get_meta("living_signature",[]) != signature:
				npc.hide()
				npc.queue_free()
				npc = game.person(signature[0] if not signature[0].is_empty() else R.CAST[i][0],signature[1],style,signature[3],signature[4])
				npc.set_meta("living_signature",signature)
				walkers[i] = npc
	else:
		live_elapsed += dt * (3.0 if bool(game.latest.get("fast",false)) else 1.0)
	for i in walkers.size():
		var npc = walkers[i]
		var row: Array = living_rows.get(str(i),[])
		if not game.running or row.is_empty():
			npc.hide()
			continue
		var motion := NPCRoutes.motion(row,live_elapsed)
		var pt: Vector2 = crowd.named_displaced.get(i,motion[0])
		var velocity: Vector2 = motion[1]
		var pos := Vector3(pt.x,Roads.floor_y(pt.y,pt.x),pt.y)
		var talking: bool = crowd.talking == -i-1
		var pose := str(row[15]) if row.size()>15 else "idle"
		if pose == "sit" and not talking:
			var slot: int = Crowd.reserved_bench_slot(pos,i)
			pos = NpcPosture.park_seat(slot,pos.y)
			npc.rotation.y = NpcPosture.seat_heading(slot)
		if talking:
			pos = crowd.spot
			velocity = Vector2.ZERO
			var dir := focus-pos
			npc.rotation.y = atan2(dir.x,dir.z)
		elif pose != "sit":
			var heading: float = Crowd.live_target_heading(row,velocity,npc.rotation.y)
			npc.rotation.y = rotate_toward(npc.rotation.y,heading,dt*8.0)
		npc.position = pos
		npc.set_meta("character_talk",talking)
		npc.visible = pos.distance_squared_to(focus)<420.0
		if npc.visible:
			var visual = npc.get_node_or_null("CharacterVisual")
			if visual:
				NpcPosture.apply(npc,visual,pose,velocity.length()*(3.0 if game.latest.get("fast",false) else 1.0),time+i*0.37,talking)
			npc.get_child(-1).visible = game.camera.size < 20

var routes = {}
var stops_cache = {}
func destination(i, id):
	var key = str(i) + id
	if not stops_cache.has(key):
		var pt = City.PLACES[id][1] + Vector2((i % 4 - 1.5) * 0.94, ( - 0.55 if i < 4 else 0.55))
		if id == "square": pt = Vector2(-2.3 if i == 0 else 2.3, 2.35)
		if id == "park": pt = Vector2(-3 + i * 0.85, 14.25)
		stops_cache[key] = game.roads.nearest(pt)
	return stops_cache[key]
var last_minute = -1
var elapsed = 0.0
var state_key = ""
func sync_walkers(dt, focus):
	var live = game.latest.get("npc_047")
	if live is Dictionary:
		sync_living_walkers(live,dt,focus)
		return
	if live_snapshot != null:
		live_snapshot = null
		state_key = ""
	var m = int(game.latest.get("minutes", 480))
	if m != last_minute:
		last_minute = m
		elapsed = 0.0
	elapsed = minf(0.99, elapsed + dt * 0.8)
	var key = str([m, game.me.get("meeting", {}), game.me.get("household", {}).get("id", ""), game.running])
	if key != state_key:
		state_key = key
		for i in range(walkers.size()):
			var state = R.status(game.me, i, m)
			var npc = walkers[i]
			var outfit = game.citizen_style(i)
			var uniform := R.work_uniform(i, state)
			if npc.get_meta("outfit", []) != outfit or npc.get_meta("work_uniform", "") != uniform:
				npc.hide()
				npc.queue_free()
				npc = game.person(R.CAST[i][0], R.look(i), outfit, R.age(i), uniform)
				npc.set_meta("outfit", outfit)
				npc.set_meta("work_uniform", uniform)
				walkers[i] = npc
			npc.set_meta("state", state)
			if state[0] == "home": continue
			var end = destination(i, state[0])
			npc.set_meta("end", game.roads.point(end))
			if state[3] < 1:
				var route_id = str([i, state[2], state[0]])
				if not routes.has(route_id):
					var start = game.roads.point(destination(i, state[2]))
					var curve = Curve3D.new()
					curve.add_point(start)
					for corner in game.roads.route(start, end): curve.add_point(corner)
					routes[route_id] = curve
				npc.set_meta("curve", routes[route_id])
	for i in range(walkers.size()):
		var npc = walkers[i]
		var state = npc.get_meta("state")
		npc.visible = game.running and state[0] not in ["home", "yard"]
		if not npc.visible: continue
		var pos = npc.get_meta("end")
		var walking = state[3] < 1
		if walking:
			var path = npc.get_meta("curve")
			var dist = (state[3] + elapsed / 35.0) * path.get_baked_length()
			pos = path.sample_baked(dist)
			var dir = path.sample_baked(dist + 0.1) - pos
			npc.rotation.y = atan2(dir.x, dir.z)
		else: npc.rotation.y = 0.28 * sin(i + time * 0.6)
		if crowd.talking == - i - 1:
			pos = crowd.spot
			walking = false
			var dir = focus - pos
			npc.rotation.y = atan2(dir.x, dir.z)
		npc.position = pos
		npc.set_meta("character_talk", crowd.talking == - i - 1)
		npc.visible = absf(focus.x - pos.x) < 23 and absf(focus.z - pos.z) < 19
		if not npc.visible: continue
		npc.get_child(-1).visible = game.camera.size < 20
		for j in range(4):
			npc.get_child(j).rotation.x = sin(time * 6.3 + i) * (0.49 if j in [0, 3] else - 0.49) if walking else (0.09 * sin(time * 2 + i) if j % 2 else 0.0)
		if not walking and game.people.has(game.me.get("id", -1)) and game.people[game.me.id].position.distance_to(pos) < 3:
			npc.get_child(3).rotation.x = -1.97 + 0.28 * sin(time * 6)

var cab = null
var cab_target = 0.0
var north_drop = ""
var lights = []
var signal_time = 0.0
var time = 0.0

func box(parent, x, y, z, w, h, d, c, round_shape = false):
	return game.block(parent, Vector3(x, y, z), Vector3(w, h, d), c, round_shape)

const CityArt = preload("res://city_art_049.gd")
const Surfaces = preload("res://surface_library_048.gd")
const StaticVisuals = preload("res://static_visual_batch.gd")
var street_decor := []
var residential_blocks: Array[Dictionary] = []

func build(g, staged := false):
	game = g
	for i in range(8):
		var started := Time.get_ticks_usec()
		var citizen = g.person(R.CAST[i][0], R.look(i), R.style(i), R.age(i))
		walkers.append(citizen)
		if staged:
			g._boot_stage_done("boulevard_walker_%d" % i, started)
			await g._boot_frame()
	var static_started := Time.get_ticks_usec()
	var start: int = g.get_child_count()
	g.block(g, Vector3(0,-0.045,18.5),Vector3(60,.08,15),"b8b29f",false,Surfaces.surface("stone",Color("b7b0a4"),"concrete"))
	g.block(g,Vector3(0,-.035,13),Vector3(60,.09,3.3),"eddbb8",false,Surfaces.surface("concrete",Color("c7bcaa"),"concrete"))
	box(g, 0, 0.018, 11.25, 60, 0.065, 0.4, "ffebd8")
	for side in [-1, 1]:
		box(g, side * 20, - 0.06, 1, 17, 0.1, 10.5, "cdbfa9")
		box(g, side * 20, - 0.045, 5.35, 17, 0.1, 1.65, "efdbb9")
		for i in range(7): box(g, side * 20, 0.015, 7 + i * 0.58, 2.1, 0.025, 0.27, "fff5d6")
		for x in [11, 28]:
			for z in [11.45, 5.9]:
				var lamp_start: int=g.get_child_count()
				box(g, x * side, 1.5, z, 0.11, 3, 0.11, "364951", true)
				box(g, x * side, 3, z, 0.72, 0.2, 0.44, "353c46")
				var bulb = box(g, x * side, 2.87, z, 0.54, 0.09, 0.31, "fff1c8")
				g.district.glow.append(bulb.material_override)
				for n in g.get_children().slice(lamp_start): n.set_meta("original_049_old_lamp",true)
				if x==11 and is_equal_approx(z,11.45):
					for n in g.get_children().slice(lamp_start): n.set_meta("original_street_marking",true)
		for i in range(3):
			var x = side * (14.5 + i * 6)
			var height = 5 + (i % 2) * 3
			var first: int = g.get_child_count()
			g.block(g,Vector3(x,height/2,-7.75),Vector3(5.75,height,5),"a99484",false,Surfaces.surface("brick",Color(["ab8e7b","b3a798","9aaba7"][i])))
			box(g, x, height, -7.75, 6, 0.36, 5.2, "494955")
			for j in range(3):
				for level in range(2):
					var window = box(g, x - 1.65 + j * 1.65, 1.45 + level * 2.3, -5.2, 1, 1.4, 0.14, "7193a6")
					g.district.glow.append(window.material_override)
			residential_blocks.append({"position": Vector3(x,0,-7.75), "height": height, "legacy": g.get_children().slice(first)})
	for x in City.CROSSINGS:
		for z in [6.15, 11.45]:
			box(g, x + 1.45, 1, z, 0.08, 2, 0.08, "354452")
			box(g, x + 1.45, 2, z, 0.68, 0.69, 0.12, "30648a")
			box(g, x + 1.45, 2, z, 0.42, 0.42, 0.15, "f2f1d7").rotation.z = PI / 4
	for x in STOPS:
		for side in [-1, 1]:
			var stop_start: int=g.get_child_count()
			var z = 8.75 + side * 2.95
			box(g, x, 0.042, z - side * 0.65, 5.6, 0.035, 0.14, "f5be47")
			box(g, x, 1.25, z, 0.09, 2.5, 0.09, "31495c")
			box(g, x, 2.26, z, 0.88, 0.66, 0.14, "1e597b")
			box(g, x, 2.28, z, 0.65, 0.36, 0.16, "fff4cf")
			box(g, x, 2.34, z, 0.51, 0.14, 0.18, "315570")
			for dx in [ - 0.19, 0.19]:
				box(g, x + dx, 2.09, z, 0.11, 0.12, 0.18, "263944")
			for n in g.get_children().slice(stop_start): n.set_meta("original_049_old_stop",true)
			if x==10.0 and side==1:
				for n in g.get_children().slice(stop_start): n.set_meta("original_street_marking",true)
	for side in [-1, 1]:
		var x = -34 - side * 4
		var z = 8.75 + side * 2.55
		box(g, x, 1.28, z, 0.13, 2.6, 0.13, "263845")
		box(g, x, 2.66, z, 0.62, 1.32, 0.46, "182f3c")
		var lamps = []
		for j in range(3):
			lamps.append(box(g, x, 3.05 - j * 0.39, z, 0.66, 0.28, 0.49, "364755").material_override)
		lights.append(lamps)
		box(g, x, 0.026, 8.75 + side * 1.09, 0.19, 0.025, 1.97, "fff6ce")
	park()
	for id in City.SHOPS: shop(id)
	street_decor = g.get_children().slice(start)
	if staged:
		g._boot_stage_done("boulevard_static", static_started)
		await g._boot_frame()
	for i in range(10):
		var started := Time.get_ticks_usec()
		var car:=_create_car(i)
		cars.append(car)
		if staged:
			g._boot_stage_done("boulevard_car_%d" % i, started)
			await g._boot_frame()

func _create_car(i:int)->Node3D:
	var car:=Node3D.new()
	car.set_meta("mobile",true)
	game.add_child(car)
	var c:String=["ba4e3a","f0b34a","317485","b5cace"][i%4]
	var bus:bool=i in [0,3,4,7,8]
	if bus:
		car.scale.x=1.65
		car.set_meta("wait",0.0)
		car.set_meta("last_stop",INF)
	elif i in [1,2,6,9]:
		car.set_meta("taxi",true)
	# The production professional asset completely replaces the old car
	# meshes. Build it first: no hidden primitive instances/materials need
	# to exist. If preflight fails, create the exact former fallback.
	if game.original_street_049.enabled():
		if not game.original_street_049.original_vehicle(car,bus,car.has_meta("taxi"),Color(c)):
			_legacy_vehicle_geometry(car,i,c,bus)
	else:
		_legacy_vehicle_geometry(car,i,c,bus)
		CityArt.vehicle(car,bus,car.has_meta("taxi"),Color(c))
	car.rotation.y=PI if i%2 else 0.0
	car.position=Vector3(i*18-83,0,7.65 if i%2 else 9.8)
	return car

func _legacy_vehicle_geometry(car:Node3D,i:int,c:String,bus:bool):
	box(car, 0, 0.51, 0, 2.9, 0.67, 1.28, c)
	box(car, - 0.12, 1, 0, 1.75, 0.57, 1.14, "364e60")
	box(car, - 0.12, 1.32, 0, 1.86, 0.1, 1.22, c)
	for s in [-1, 1]:
		box(car, 1.47, 0.56, 0.4 * s, 0.08, 0.22, 0.35, "fff3b4")
		box(car, -1.47, 0.58, 0.4 * s, 0.08, 0.22, 0.35, "ad282a")
		for t in [-1, 1]: box(car, t * 0.89, 0.33, s * 0.63, 0.62, 0.18, 0.62, "252e36", true).rotation.x = PI / 2
	if bus:
		box(car, 0, 1.18, 0, 3.08, 1.52, 1.35, "e7b447")
		box(car, 0, 1.44, 0, 3.11, 0.69, 1.38, "2e5163")
		box(car, 0, 1.97, 0, 3.15, 0.14, 1.42, "fff2cb")
		for x in [-1.46, - 0.68, 0.14, 0.93, 1.46]:
			box(car, x, 1.44, 0, 0.085, 0.76, 1.4, "e4ac40")
		box(car, 0, 0.83, 0, 3.09, 0.13, 1.39, "fff2cb")
	else:
		box(car, 0.08, 1, 0, 0.11, 0.57, 1.18, c)
		box(car, 1.47, 0.43, 0, 0.1, 0.16, 0.58, "25333a")
		box(car, -1.47, 0.45, 0, 0.09, 0.17, 0.44, "f5edcb")
		if i in [1, 2, 6, 9]:
			box(car, 0, 1.45, 0, 0.52, 0.19, 0.32, "ffc15b")
		elif i % 3 == 0:
			box(car, - 0.93, 1, 0, 0.62, 0.57, 1.15, "364e60")
			box(car, - 0.93, 1.32, 0, 0.73, 0.1, 1.22, c)
	for x in [ - 0.89, 0.89]:
		box(car, x, 0.33, 0, 0.33, 1.49, 0.33, "b9c5c4", true).rotation.x = PI / 2

func bake_scenery():
	var exclude = water + game.district.glow
	for signal_parts in lights: exclude.append_array(signal_parts)
	StaticVisuals.bake(game, street_decor, exclude, 16.0)
	street_decor.clear()
	for facade in fronts.values():
		var shop_root = facade.get_parent()
		StaticVisuals.bake(shop_root, shop_root.get_children(), [])
		StaticVisuals.bake(facade, facade.get_children(), [])
	# Physics and traffic keep the same car roots; only their static trim changes.
	for car in cars:
		StaticVisuals.bake(car, car.get_children(), [])

func park():
	box(game, 0, 0.01, 19, 18, 0.048, 13.9, "75a769")
	for z in [14.75, 23]: box(game, 0, 0.05, z, 18, 0.03, 1.6, "dec598")
	for x in [-6.7, 6.7]: box(game, x, 0.05, 19, 1.35, 0.03, 8.4, "dec598")
	box(game, 0, 0.05, 19, 8.6, 0.12, 5.7, "c2b696", true)
	box(game, 0, 0.124, 19, 8.15, 0.06, 5.28, "458da6", true)
	for i in range(12):
		var x = sin(i * 2.4) * 2.8
		water.append(box(game, x, 0.165, 19 + cos(i * 2.4) * 1.75, 0.51, 0.012, 0.073, "a8dbde"))
	for x in [-5.6, 5.6]:
		box(game, x, 0.53, 16, 0.78, 0.15, 2.25, "aa5b35").set_meta("city_bench_legacy",true)
		game.city_benches.append([Vector3(x,0,16), -sign(x)*PI/2])
		box(game, x + sign(x) * 0.32, 0.87, 16, 0.13, 0.66, 2.25, "af6743").set_meta("city_bench_legacy",true)
		for z in [15.25, 16.75]: box(game, x, 0.26, z, 0.65, 0.49, 0.16, "323e40").set_meta("city_bench_legacy",true)
	var park_leaves := SphereMesh.new()
	park_leaves.radial_segments = 10
	park_leaves.rings = 5
	for v in City.TREES:
		var trunk = box(game, v.x, 1, v.y, 0.32, 2, 0.32, "704d3c", true)
		trunk.set_meta("city_tree_legacy",true)
		game.city_trees.append(Vector3(v.x,0,v.y))
		for i in range(3):
			var leaf = box(game, v.x + sin(i * 2.1) * 0.54, 2.25 + i * 0.47, v.y + cos(i * 2.1) * 0.42, 1.9, 1.9, 1.9, ["376950", "548546", "84ad4e"][i])
			leaf.mesh = park_leaves
			leaf.set_meta("distant_decor", true)
			leaf.set_meta("city_tree_legacy",true)
			leaf.scale.y = 1.02
	for i in range(14):
		var x = -3.3 + i * 0.5
		box(game, x, 0.19, 21.95, 0.38, 0.33, 0.36, "427953", true)
		box(game, x, 0.44, 21.95, 0.25, 0.25, 0.25, "ffbd5f" if i % 2 else "e96d70", true)
	game.caption(game, Vector3(0, 1.25, 23.9), "ОЗЁРНЫЙ")
	names.park = game.get_child(-1)

func shop(id):
	var x = City.PLACES[id][1].x
	var color = City.PLACES[id][2]
	var root = Node3D.new()
	root.position = Vector3(x, 0, 18)
	game.add_child(root)
	var facade = Node3D.new()
	root.add_child(facade)
	fronts[id] = facade
	box(root, 0, 0.04, 0, 8, 0.1, 6, "b9977b")
	box(root, 0, 0.096, -1.1, 4.3, 0.012, 3.3, color)
	for j in [-1.93, 1.93]:
		box(root, j, 0.105, -1.1, 0.055, 0.013, 3.25, "eedfae")
	box(root, 0, 0.105, -2.52, 3.87, 0.013, 0.055, "eedfae")
	box(facade, 0, 1.15, 3, 8, 2.3, 0.2, "d6af86")
	box(root, 0, 0.22, 3, 8, 0.38, 0.2, color)
	box(root, 0, 0.63, 1.62, 5.4, 1.1, 0.75, color)
	box(root, 0, 1.24, 1.62, 5.6, 0.12, 0.85, "fff5e2")
	for s in [-1, 1]:
		box(root, s * 4, 1.3, 0, 0.21, 2.6, 6, "e5d6bf")
		game.block(facade,Vector3(s*2.55,1.55,-3),Vector3(3,3,.26),"ebdcc9",false,Surfaces.surface("plaster",Color("dfd4c5"),"plaster"))
		box(facade, s * 2.55, 1.6, -3.02, 2.32, 1.87, 0.35, "5e8ca6")
		box(facade, s * 2.55, 1.6, -3, 0.12, 1.87, 0.42, "f3e9ca")
		box(root, s * 3.33, 0.93, 0.72, 0.77, 1.68, 3.5, "b18962")
		box(root, s * 3.33, 1.85, 0.72, 0.84, 0.18, 3.56, "eed0a5")
	var door = Node3D.new()
	facade.add_child(door)
	door.set_meta("door", true)
	box(door, 0, 1.43, -3, 2, 2.85, 0.23, "4d5e68")
	box(door, 0, 1.6, -3.14, 1.65, 1.88, 0.1, "91bccc")
	box(facade, 0, 3.1, 0, 8.52, 0.32, 6.6, color)
	box(facade, 0, 3.35, 0, 8.23, 0.23, 6.33, "f7dfbc")
	box(facade, 0, 3.52, 0, 8, 0.16, 6.1, color)
	if id in ["bakery", "market"]:
		for j in range(14):
			box(facade, -3.71 + j * 0.57, 2.72, -3.55, 0.57, 0.2, 1.22, color if j % 2 else "fff1bc").rotation.x = - 0.23
		for i in range(9):
			box(root, -2 + i * 0.5, 1.48, 1.56, 0.41, 0.32, 0.45, "d89543" if id == "bakery" else ["a6bf43", "dd583f", "f5ae32"][i % 3], true)
	elif id == "bank":
		for j in [-3.6, -1.4, 1.4, 3.6]:
			box(facade, j, 1.5, -3.4, 0.37, 3, 0.37, "fff5dc", true)
			box(facade, j, 2.8, -3.4, 0.57, 0.23, 0.57, "efcc86")
		for j in [-1.6, 1.6]: box(root, j, 1.62, 1.6, 0.86, 0.64, 0.2, "203042")
	else:
		for z in [-3.24, 3.24]:
			box(facade, 0, 3.95, z, 0.5, 1.57, 0.21, "da443d")
			box(facade, 0, 3.95, z, 1.57, 0.5, 0.22, "da443d")
		for j in [-2, -1, 1, 2]: box(root, j, 1.52, 1.6, 0.39, 0.46, 0.39, "f4f7f3", true)
	game.caption(root, Vector3(0, 4.28, 0), City.PLACES[id][0].to_upper())
	names[id] = root.get_child(-1)

func tick(dt, focus, _actor, place):
	time += dt
	for id in fronts:
		var distance = absf(focus.x - City.PLACES[id][1].x)
		fronts[id].visible = place != id
		names[id].visible = distance < 15 and focus.z > 5 and place != id
		names[id].position.y = 3.25 if place == id else 4.3
	names.park.visible = focus.z > 10 and absf(focus.x) < 12
	for i in range(water.size()): water[i].scale.x = 0.42 + 0.31 * sin(time * 1.7 + i)
	var npc_started := Telemetry.span_start()
	crowd.tick(game, dt, focus)
	Telemetry.span_end(&"npc_visual",npc_started)
	var traffic_started := Telemetry.span_start()
	traffic(dt)
	Telemetry.span_end(&"transport",traffic_started)
	var walkers_started := Telemetry.span_start()
	sync_walkers(dt, focus)
	Telemetry.span_end(&"animation",walkers_started)
	game.district.rain.position = Vector3(focus.x, focus.y + 9, focus.z)

var displayed_light_phase := -1

func traffic(dt):
	var step = minf(dt, 0.1)
	signal_time = fmod(signal_time + step, 16.0)
	var phase = 2 if signal_time < 10 else (1 if signal_time < 12 else 0)
	if displayed_light_phase != phase:
		displayed_light_phase = phase
		for lamps in lights:
			for j in range(3):
				lamps[j].albedo_color = Color(["fc493c", "ffd459", "5bec91"][j] if j == phase else "364755")
	var pedestrians: Array = game.people.values() + walkers
	for i in range(cars.size()):
		var car = cars[i]
		if game.original_street_049.active and game.original_street_049.taxi_dwell(car): continue
		var dir = 1 if i % 2 == 0 else -1
		if car.has_meta("turn"):
			turn_corner(car, step)
			continue
		var travel = step * 4.8
		var line = dir * (-34 - car.position.x) - 4 - 1.6 * car.scale.x
		if phase != 2 and line >= - 0.001: travel = minf(travel, maxf(0, line))
		for pos in crowd.crossing:
			var gap = dir * (pos.x - car.position.x)
			if gap > 0 and absf(pos.z - car.position.z) < 1.8: travel = minf(travel, maxf(0, gap - 2 - 1.55 * car.scale.x))
		for a in pedestrians:
			var dx = dir * (a.position.x - car.position.x)
			if a.visible and dx > 0 and absf(a.position.z - car.position.z) < 1.8 and (a.position.z >= 6.5 and a.position.z <= 11 or not a.get_meta("path", []).is_empty()):
				travel = minf(travel, maxf(0, dx - 2 - 1.55 * car.scale.x))
		for other in cars:
			if other == car: continue
			if other.has_meta("turn"):
				if dir > 0 or other.position.z < 5.4 or other.position.x > 0 or car.position.x < -30.5: continue
				travel = minf(travel, maxf(0, car.position.x + 30.5 - 1.6 * (car.scale.x + other.scale.x) - 1))
				continue
			if other.position.z != car.position.z: continue
			var gap = wrapf(dir * (other.position.x - car.position.x), 0, 180)
			travel = minf(travel, maxf(0, gap - 1.6 * (car.scale.x + other.scale.x) - 1))
		if car == cab and north_drop == "":
			var left = dir * (cab_target - car.position.x)
			if left >= 0: travel = minf(travel, left)
		if car.has_meta("wait"):
			if car.get_meta("wait") > 0:
				car.set_meta("wait", maxf(0, car.get_meta("wait") - step))
				continue
			for station in STOPS:
				if station == car.get_meta("last_stop"): continue
				var remaining = dir * (station - car.position.x)
				if remaining < 0 or remaining > 5: continue
				travel = minf(travel, step * maxf(0.65, sqrt(4.6 * remaining)))
				if travel >= remaining:
					car.position.x = station
					car.set_meta("last_stop", station)
					car.set_meta("wait", DWELL)
					travel = 0
					break
		if i in [1, 5, 9] and car.position.x >= -30.5 and car.position.x - travel <= -30.5:
			car.position.x = -30.5
			car.set_meta("turn", 0.0)
		else:
			car.position.x = wrapf(car.position.x + dir * travel, -90, 90)

	if game.original_street_049.enabled():
		for car in cars: game.original_street_049.tick_vehicle(car,step,int(game.latest.get("minutes",480)))

const ARC = PI * 1.25
const STRAIGHT = 25.65
const NORTH_START = ARC * 2 + STRAIGHT
const SOUTH_START = NORTH_START + 61 + ARC
const FINISH = SOUTH_START + STRAIGHT + ARC

func turn_corner(car, step):
	var before = car.get_meta("turn")
	var distance = before + step * 4.2
	for other in cars:
		if other == car: continue
		if other.has_meta("turn"):
			var ahead = other.get_meta("turn")
			if ahead > before: distance = minf(distance, ahead - 5.3)
		elif distance > SOUTH_START + STRAIGHT and is_equal_approx(other.position.z, 7.65) and other.position.x > 22 and other.position.x < 39:
			distance = before
	for pos in crowd.crossing:
		if absf(pos.z + 23) > 2: continue
		var line = NORTH_START + 30.5 + pos.x
		if before < line: distance = minf(distance, line - 2.8)
	for person in game.people.values():
		if not person.visible or absf(person.position.z + 23) > 2: continue
		var crossing = NORTH_START + 30.5 + person.position.x
		if before < crossing: distance = minf(distance, crossing - 2.8)
	if car == cab and north_drop != "":
		var stop = ARC + 18.15 if north_drop == "gallery" else NORTH_START + 30.5 + City.NORTH[north_drop]
		distance = minf(distance, stop)
	distance = maxf(before, distance)
	car.set_meta("turn", distance)
	var angle = 0.0
	if distance < ARC:
		angle = distance / 2.5
		car.position = Vector3(-30.5 - 2.5 * sin(angle), 0, 5.15 + 2.5 * cos(angle))
	elif distance < ARC + STRAIGHT:
		angle = PI * 0.5
		car.position = Vector3(-33, 0, 5.15 - (distance - ARC))
	elif distance < NORTH_START:
		angle = PI * 0.5 + (distance - ARC - STRAIGHT) / 2.5
		car.position = Vector3(-30.5 - 2.5 * sin(angle), 0, -20.5 + 2.5 * cos(angle))
	elif distance < NORTH_START + 61:
		angle = PI
		car.position = Vector3(-30.5 + distance - NORTH_START, 0, -23)
	elif distance < SOUTH_START:
		angle = PI + (distance - NORTH_START - 61) / 2.5
		car.position = Vector3(30.5 - 2.5 * sin(angle), 0, -20.5 + 2.5 * cos(angle))
	elif distance < SOUTH_START + STRAIGHT:
		angle = PI * 1.5
		car.position = Vector3(33, 0, -20.5 + distance - SOUTH_START)
	elif distance < FINISH:
		angle = PI * 1.5 + (distance - SOUTH_START - STRAIGHT) / 2.5
		car.position = Vector3(30.5 - 2.5 * sin(angle), 0, 5.15 + 2.5 * cos(angle))
	else:
		car.remove_meta("turn")
		car.position = Vector3(30.5, 0, 7.65)
	car.rotation.y = PI - angle
