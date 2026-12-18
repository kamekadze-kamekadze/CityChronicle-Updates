extends SceneTree
## Isolated visibility/render-state regression, no world saves.
const Crowd = preload("res://crowd.gd")
const Visual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
var failed := 0

func check(condition: bool, message: String):
	if not condition:
		failed += 1
		print("FAIL crowd 0.4.4.1: " + message)

func _initialize():
	call_deferred("_run")

func _run():
	var holder := Node3D.new()
	root.add_child(holder)
	var crowd := Crowd.new()
	crowd.init_visuals(holder)
	check(crowd.lanes.size() == 7, "missing matching model/color batches")
	if crowd.lanes.size() != 7:
		holder.free()
		quit(1)
		return
	var triangles := 0
	for key in crowd.lanes:
		var batch: MultiMesh = crowd.lanes[key]
		triangles += batch.mesh.surface_get_array_index_len(0) / 3
		check(batch.instance_count == Crowd.LIMIT, "unbounded batch " + key)
		check(batch.visible_instance_count == 0, "uninitialized visibility " + key)
		var arrays: Array = batch.mesh.surface_get_arrays(0)
		check(arrays[Mesh.ARRAY_BONES] == null and arrays[Mesh.ARRAY_WEIGHTS] == null, "static batch has skin data")
	check(triangles == 1400, "triangles differ from authored LOD2")
	check(crowd.node.find_children("*", "Skeleton3D", true, false).is_empty(), "static crowd kept a skeleton")
	check(crowd.node.find_children("*", "AnimationPlayer", true, false).is_empty(), "static crowd kept an animation controller")
	var look := Appearance.decode(1, [])
	var second := Appearance.decode(1, [1, 0, 0, 0, 2], Appearance.DEFAULT_PALETTE, 10)
	second.top = Color.CORNFLOWER_BLUE
	second.hat = 3
	second.hair_shape = 0
	crowd.draw_person(Vector3(1, 0, -1), 0.5, 0, 0.0, look)
	crowd.draw_person(Vector3(2, 0, -3), -0.5, 1, 0.8, second)
	crowd.finish_visuals()
	check(crowd.accessories.visible_instance_count >= 2, "hat not batched")
	check(crowd.cursor == 0, "primitive fallback drawn with good assets")
	var tops: MultiMesh = crowd.lanes.top
	check(tops.visible_instance_count == 2, "wrong visible resident count")
	# The dummy/headless renderer does not retain RenderingServer instance data.
	# Check actual CPU->GPU transforms/colors when run under Compatibility.
	if DisplayServer.get_name() != "headless":
		var p0 := tops.get_instance_transform(0)
		var p1 := tops.get_instance_transform(1)
		check(p0.origin.is_equal_approx(Vector3(1, 0, -1)), "position changed")
		check(is_equal_approx(p1.origin.x, 2) and is_equal_approx(p1.origin.z, -3), "walking changed route coordinates")
		check(p1.basis.get_scale().y < p0.basis.get_scale().y, "appearance height reset")
		check(p1.basis.get_scale().is_equal_approx(second.scale * Appearance.body_scale(second.style)), "distant and indoor body proportions disagree")
		check(not tops.get_instance_color(0).is_equal_approx(tops.get_instance_color(1)), "colors ignore existing appearance")
	crowd.lane_count = 0
	crowd.accessory_count = 0
	crowd.finish_visuals()
	check(tops.visible_instance_count == 0 and crowd.accessories.visible_instance_count == 0, "stale residents remained")
	check(Crowd.build_lane_geometry(null).is_empty(), "missing resource prevented fallback")
	holder.free()
	if failed == 0: print("PASS crowd 0.4.4.1: seven bounded mesh/color groups share authored LOD2, no per-resident rig")
	quit(1 if failed else 0)
