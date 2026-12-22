extends SceneTree
const Landscape=preload("res://landscape.gd")
func _initialize():run.call_deferred()
func visual(parent:Node3D,visible:bool)->MultiMeshInstance3D:
	var n=MultiMeshInstance3D.new()
	n.multimesh=MultiMesh.new()
	n.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	n.multimesh.mesh=BoxMesh.new()
	n.multimesh.instance_count=1
	n.visible=visible
	parent.add_child(n)
	return n
func run():
	var l=Landscape.new()
	var game=Node3D.new();root.add_child(game);l.game=game
	var fallback=visual(game,true);l.tower_legacy.append(fallback)
	var unsafe=visual(game,false);unsafe.add_child(Node3D.new());l.north_tree_legacy.append(unsafe)
	var house=visual(game,false);l.houses[house]=Vector3.ZERO;l.outer_road_legacy.append(house)
	var eligible=visual(game,false);l.tower_legacy.append(eligible)
	l.retire_verified_hidden_batches()
	var ok=not fallback.is_queued_for_deletion() and not unsafe.is_queued_for_deletion() and not house.is_queued_for_deletion() and eligible.is_queued_for_deletion()
	ok=ok and l.retired_extra_batches==1 and l.retired_extra_instances==1 and l.tower_legacy==[fallback]
	print("EXTRA_RETIRE_GUARDS ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
