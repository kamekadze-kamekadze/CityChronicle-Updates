extends SceneTree

var failed := 0
func check(value, label):
	if not value:
		failed += 1
		print("FAIL ", label)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-City-041":
		quit(2)
		return
	run.call_deferred()

func run():
	var g = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	var grid = g.roads.grid
	var fingerprint = PackedByteArray()
	for x in range(grid.region.position.x, grid.region.end.x):
		for z in range(grid.region.position.y, grid.region.end.y):
			fingerprint.append(1 if grid.is_point_solid(Vector2i(x, z)) else 0)
	var hash = HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(fingerprint)
	var nav = hash.finish().hex_encode()
	print("NAV=", nav)
	var counts = tally(g)
	print("CITY=", counts)
	if OS.get_cmdline_user_args().has("--baseline"):
		quit()
		return
	check(nav == "977111e74f2a675e7cce737981bb596a61f4cf2cf0cfe83970e76aadd82e1d6f", "0.4.0 navigation grid identical")
	check(counts[1] >= 250, "at least 250 visual copies batched")
	for roof in g.district.roofs.values():
		check(roof.get_children().any(func(n): return n.has_meta("door")), "door preserved on its own node")
		roof.hide()
		for child in roof.get_children():
			if child is MultiMeshInstance3D: check(not child.is_visible_in_tree(), "batch follows roof visibility")
	check(g.boulevard.cars.size() == 10 and is_instance_valid(g.cafe_label), "traffic and named reference retained")
	check(g.boulevard.water.all(func(w): return is_instance_valid(w)), "animated water preserved")
	print("PASS city batch 0.4.1" if not failed else "FAIL city batch 0.4.1")
	quit(failed)

func tally(node):
	var total := [int(node is MeshInstance3D), 0]
	if node is MultiMeshInstance3D and String(node.name).begins_with("StaticVisualBatch"):
		total[1] = node.multimesh.instance_count
	for child in node.get_children():
		var sub = tally(child)
		total[0] += sub[0]
		total[1] += sub[1]
	return total
