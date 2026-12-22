extends SceneTree
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:errors+=1;printerr("FAIL ",label)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	await process_frame
	var l=game.landscape
	if not l.has_method("retire_verified_hidden_batches"):
		print("FAIL dedicated hidden landscape retirement not implemented")
		quit(1);return
	check(game.original_street_049.active,"candidate enabled")
	check(l.retired_extra_batches>0 and l.retired_extra_instances>0,"unused batches released")
	check(l.tower_legacy.is_empty() and l.north_tree_legacy.is_empty() and l.outer_road_legacy.is_empty(),"fully replaced dedicated visuals removed")
	print("RETIRED_EXTRA batches=",l.retired_extra_batches," instances=",l.retired_extra_instances)
	# Hidden registration alone is not enough to remove unsafe children or
	# a visible fallback from an asset whose preflight did not pass.
	var fallback=MultiMeshInstance3D.new()
	fallback.multimesh=MultiMesh.new()
	fallback.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	fallback.multimesh.mesh=BoxMesh.new()
	fallback.multimesh.instance_count=1
	game.add_child(fallback)
	l.tower_legacy.append(fallback)
	var unsafe=MultiMeshInstance3D.new()
	unsafe.multimesh=MultiMesh.new()
	unsafe.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	unsafe.multimesh.mesh=BoxMesh.new()
	unsafe.multimesh.instance_count=1
	unsafe.hide()
	var child=Node3D.new()
	unsafe.add_child(child)
	game.add_child(unsafe)
	l.north_tree_legacy.append(unsafe)
	l.retire_verified_hidden_batches()
	check(is_instance_valid(fallback) and not fallback.is_queued_for_deletion() and l.tower_legacy.has(fallback),"visible failed replacement fallback preserved")
	check(is_instance_valid(unsafe) and not unsafe.is_queued_for_deletion() and l.north_tree_legacy.has(unsafe),"non-leaf node preserved")
	l.tower_legacy.erase(fallback);fallback.free()
	l.north_tree_legacy.erase(unsafe);unsafe.free()
	var rev:int=game.roads.revision
	for profile in ["minimum","low","medium","high","ultra","extreme"]:
		game.graphics_settings.choose(profile)
		game.apply_graphics()
		await process_frame
		check(game.original_street_049.skyline_count==65 and game.original_street_049.extended_street_ready,"skyline and original streets remain "+profile)
	check(game.roads.revision==rev and rev==4484,"navigation unchanged")
	game.open_world(false)
	check(game.host_server.world.npc_047.agents.size()==176,"176 NPC")
	print("EXTRA_LANDSCAPE_RETIRE errors=",errors," revision=",rev)
	quit(1 if errors else 0)
