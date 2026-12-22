extends SceneTree
func _initialize():run.call_deferred()
func digest(a:Array)->String:
	var c:=HashingContext.new();c.start(HashingContext.HASH_SHA256);c.update(var_to_bytes(a));return c.finish().hex_encode()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var sky=game.original_street_049.skyline_lod
	if not sky.active:quit(3);return
	var baked:Node3D=(load("res://assets/city_original_049/skyline_cells_far_049.scn") as PackedScene).instantiate()
	var failures:=0;var count:=0
	for cell in baked.get_children():
		var tile:Vector2i=cell.get_meta("tile")
		var runtime:Node3D=sky.cells[tile].far
		for node in cell.get_children():
			var key:String=node.get_meta("material_key")
			var detail:int=node.get_meta("lod_detail")
			var match_node:MeshInstance3D
			for n in runtime.get_children():
				if n.material_override.resource_name==key and int(n.get_meta("lod_detail"))==detail:match_node=n;break
			if match_node==null or digest(node.mesh.surface_get_arrays(0))!=digest(match_node.mesh.surface_get_arrays(0)):
				failures+=1;printerr("FAIL_BAKED_ARRAY ",tile," ",key)
			else:count+=1
	var bad:Array=game.landscape.tower_anchors.duplicate(true)
	bad[0].position+=Vector3(.25,0,0)
	var candidate:=preload("res://original_skyline_lod_049.gd").new()
	var scratch:=Node3D.new()
	var empty:Array[MultiMeshInstance3D]=[]
	if candidate.build_baked(scratch,bad,empty) or candidate.active or not candidate.cells.is_empty():failures+=1
	scratch.free();baked.free()
	print("BAKED_ARRAY_VERIFY ",count,"/144 exact, incompatible anchors rejected, errors=",failures)
	quit(4 if failures or count!=144 else 0)
