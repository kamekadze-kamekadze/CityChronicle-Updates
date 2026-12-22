extends RefCounted
const M = preload("res://property_market.gd")
const Shell = preload("res://cottage_shell_046.gd")
const OriginalGarden=preload("res://original_garden_049.gd")
var roots = {}
var resting = {}
var stamps = {}

static func create(g, parent, index, rec):
	var root = Node3D.new()
	parent.add_child(root)
	var extras = rec.get("extras", {})
	var wood = "99583c"
	var trim = "fff0cf"
	var slate = "30465b"
	g.block(root, Vector3(0, - 0.24, 0), Vector3(9.96, 0.46, 10), "88ac67")
	g.block(root, Vector3( - 0.9, 0.01, -3), Vector3(1.35, 0.055, 4), "d7bea0")
	for side in [-1, 1]:
		g.block(root, Vector3(side * 4.84, 0.24, 0), Vector3(0.2, 0.52, 10), "537450")
		if extras.has("fence"):
			g.block(root, Vector3(side * 4.84, 0.7, 0), Vector3(0.16, 1.4, 10), wood)
			g.block(root, Vector3(side * 4.84, 1.4, 0), Vector3(0.22, 0.13, 10), trim)
			for j in range(15 if side == 1 else 0):
				var x = -4.7 + j * 0.65
				if absf(x + 0.9) < 0.85 or (x > 1.5 and extras.has("garage")): continue
				g.block(root, Vector3(x, 0.63, -4.9), Vector3(0.58, 1.25, 0.12), wood)
			g.block(root, Vector3( - 0.9 + side * 0.86, 0.86, -4.9), Vector3(0.22, 1.72, 0.22), trim)
			var gate = g.block(root, Vector3( - 0.9 + side * 0.42, 0.58, -4.9), Vector3(0.82, 1.1, 0.14), slate)
			gate.name = "Gate" + str(side)
			if side == 1: g.block(root, Vector3(0, 0.65, 4.9), Vector3(9.65, 1.3, 0.16), wood)
	if not rec.has("tiles"):
		g.block(root, Vector3(0, 1, 0), Vector3(0.16, 2, 0.16), wood)
		g.block(root, Vector3(0, 1.65, 0), Vector3(3.3, 1, 0.16), slate)
		g.caption(root, Vector3(0, 1.65, - 0.1), "Участок №%d" % (index + 1))
		return root
	var levels = 2 if rec.get("upper", false) else 1
	var width = 4.6 + rec.tiles.count("1") * 0.011
	var color = ["c77b59", "579797", "cf9750", "899dc0"][index]
	if levels == 1 or not Shell.visual_upper(rec).is_empty():
		Shell.add(root,rec,color,null,g.original_street_049.enabled(),g.original_street_049.main_quality(g.graphics_settings.values))
	else:
		for storey in range(levels):
			var y = storey * 2.8
			g.block(root, Vector3( - 0.9, y + 1.4, 1.25), Vector3(width, 2.8, 5.4), color)
			g.block(root, Vector3( - 0.9, y + 0.12, 1.25), Vector3(width + 0.1, 0.24, 5.5), slate)
			for j in [-1, 0, 1]:
				var x = - 0.9 + j * width * 0.32
				if storey == 0 and j == 0:
					g.block(root, Vector3(x, 1.06, -1.5), Vector3(1, 2.12, 0.15), wood)
					g.block(root, Vector3(x, 1.59, -1.6), Vector3(0.64, 0.64, 0.06), "ffdc8b")
					g.block(root, Vector3(x + 0.34, 0.98, -1.62), Vector3(0.09, 0.09, 0.14), trim)
				else:
					g.block(root, Vector3(x, y + 1.52, -1.5), Vector3(1.19, 1.5, 0.16), trim)
					for dx in [ - 0.26, 0.26]: g.block(root, Vector3(x + dx, y + 1.52, -1.6), Vector3(0.45, 1.26, 0.06), "5d8396")
			for side in [-1, 1]:
				for z in [0, 2.5]:
					g.block(root, Vector3( - 0.9 + side * width * 0.5, y + 1.5, z), Vector3(0.1, 1.42, 1.25), trim)
					g.block(root, Vector3( - 0.9 + side * (width * 0.5 + 0.07), y + 1.5, z), Vector3(0.08, 1.2, 1.04), "567489")
		var top = levels * 2.8
		g.block(root, Vector3( - 0.9, top, 1.25), Vector3(width + 0.55, 0.22, 5.85), slate)
		if extras.has("roof"):
			for s in [-1, 1]:
				var roof = g.block(root, Vector3( - 0.9, top + 0.78, 1.25 + s * 1.48), Vector3(width + 0.65, 0.24, 3.41), "9e4936")
				roof.rotation.x = s * 0.47
			for j in range(7):
				g.block(root, Vector3( - 0.9, top + 0.12 + j * 0.2, 1.25), Vector3(width, 0.21, 5.4 - j * 0.8), color)
			g.block(root, Vector3(-2, top + 1.48, 2), Vector3(0.52, 1.78, 0.56), slate)
	if rec.get("lease", {}).has("tenant"):
		var i = int(rec.lease.tenant)
		var r = M.Residents
		var tenant = g.person(r.citizen(i)[0], r.look(i), g.citizen_style(i), r.age(i))
		tenant.reparent(root, false)
		tenant.name = "Resident"
		tenant.position = Vector3( - 0.9, 0.3, -2.6)
		tenant.rotation.y = PI
	if extras.has("garage"):
		g.block(root, Vector3(3.42, 1.12, 1.25), Vector3(2.75, 2.24, 4.8), color)
		g.block(root, Vector3(3.42, 2.28, 1.25), Vector3(2.97, 0.16, 5.02), slate)
		for j in range(7): g.block(root, Vector3(3.42, 0.17 + j * 0.28, -1.19), Vector3(2.4, 0.26, 0.09), trim)
		g.block(root, Vector3(3.42, 0.01, -3.1), Vector3(2.65, 0.05, 3.82), "acada3")
	if extras.has("garden"):
		var garden:RefCounted=null
		if g.original_street_049.enabled():
			var candidate:=OriginalGarden.new()
			if candidate.prepare(["tree_0","tree_1","tree_2"],g.original_street_049.main_quality(g.graphics_settings.values)):garden=candidate
		for j in range(3):
			var x = -3.98 + j * 0.3
			if garden!=null:garden.add("tree_%d"%j,Vector3(x,0,-3.94+j*1.65),Vector3(.60,.74,.60),float(j)*1.1)
			else:
				g.block(root, Vector3(x, 0.85, -3.94 + j * 1.65), Vector3(0.22, 1.7, 0.22), wood)
				g.rounded(root, Vector3(x, 1.91, -3.94 + j * 1.65), Vector3(1.58, 1.94, 1.58), ["4a8457", "79a852", "448470"][j])
		if garden!=null:garden.finish(root)
	if extras.has("patio"):
		g.block(root, Vector3( - 0.9, 0.12, -2.25), Vector3(4.3, 0.25, 1.6), wood)
		g.block(root, Vector3( - 0.9, 2.45, -2.22), Vector3(4.4, 0.13, 1.76), slate)
		for s in [-1, 1]: g.block(root, Vector3( - 0.9 + s * 1.98, 1.21, -2.86), Vector3(0.15, 2.4, 0.15), trim)
	return root

func sync(g):
	resting.clear()
	for rec in g.latest.get("estate", {}).values():
		var id = rec.get("lease", {}).get("tenant", "")
		if id != "" and M.Residents.status(g.latest.me, int(id), int(g.latest.minutes))[1] == "Дома": resting[int(id)] = true
	for i in range(4):
		var rec = g.latest.get("estate", {}).get(str(30 + i), {})
		var stamp = str([g.citizen_style(int(rec.lease.tenant)) if rec.get("lease", {}).has("tenant") else 0, rec.get("tiles", ""), rec.get("upper", false), rec.get("extras", {}), rec.get("facade_openings", {}), rec.get("upper_tiles", ""), rec.get("stair", ""), rec.get("upper_facade_openings", {}), rec.get("lease", {}).get("tenant", "")])
		if stamps.get(i, "") == stamp:
			if roots[i].has_node("Resident"): roots[i].get_node("Resident").visible = resting.has(int(rec.lease.tenant))
			continue
		stamps[i] = stamp
		if roots.has(i): roots[i].queue_free()
		var root = create(g, g, i, rec)
		roots[i] = root
		if root.has_node("Resident"): root.get_node("Resident").visible = resting.has(int(rec.lease.tenant))
		root.position = Vector3(M.X[i], 2.1, 69)
		g.caption(root, Vector3( - 0.9, 3.4, -4.6), "Садовая, %d" % (i + 1))

func visibility(focus, eye):
	for i in roots:
		var root = roots[i]
		if root.has_node("Gate1"):
			var near = focus.distance_squared_to(root.position - Vector3(0, 0, 5)) < 40
			for side in [-1, 1]:
				var gate = root.get_node("Gate" + str(side))
				gate.rotation.y = move_toward(gate.rotation.y, side * 1.45 if near else 0.0, root.get_process_delta_time() * 3)
				gate.position.x = - 0.9 + side * (0.84 - 0.42 * cos(gate.rotation.y))
				gate.position.z = -4.9 + side * 0.42 * sin(gate.rotation.y)
		root.visible = focus.distance_squared_to(root.position) < 2400 and not AABB(root.position - Vector3(5, 0, 5), Vector3(10, 8, 10)).intersects_segment(focus, eye)

func apply_original_quality(g):
	if not g.original_street_049.enabled():return
	var quality:Dictionary=g.original_street_049.main_quality(g.graphics_settings.values)
	preload("res://original_furniture_049.gd").apply_surface_quality(quality)
	for root in roots.values():
		if not is_instance_valid(root):continue
		for garden in root.find_children("OriginalGarden049","Node3D",true,false):OriginalGarden.apply_quality(garden,quality)
		var shell:Node3D=root.get_node_or_null("FootprintShell")
		if shell and shell.get_meta("original_049_facade",false):shell.set_meta("original_049_quality",quality.duplicate())
