extends SceneTree
## Offline engine-specific derived resource: never touch world saves.
func _initialize():run.call_deferred()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var sky=game.original_street_049.skyline_lod
	if not sky.active or sky.cells.size()!=12:quit(3);return
	var staged:=Node3D.new();staged.name="OriginalFarSkylineBaked049"
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(var_to_bytes(game.landscape.tower_anchors))
	staged.set_meta("anchors_sha256",hash.finish().hex_encode())
	staged.set_meta("triangles",sky.far_triangles)
	var count:=0
	for tile in sky.cells:
		var cell:Dictionary=sky.cells[tile]
		var root:=Node3D.new();root.name="Cell_%s"%str(tile);root.set_meta("tile",tile)
		staged.add_child(root,true);root.owner=staged
		for node in cell.far.get_children():
			var copy:=MeshInstance3D.new();copy.name=node.name;copy.mesh=node.mesh
			copy.set_meta("material_key",node.material_override.resource_name)
			copy.set_meta("lod_detail",node.get_meta("lod_detail",0))
			copy.set_meta("original_skyline_far",true)
			copy.set_meta("original_skyline_tile",tile)
			copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(copy,true);copy.owner=staged
			count+=1
	var packed:=PackedScene.new()
	if packed.pack(staged)!=OK:staged.free();quit(4);return
	var path:="res://assets/city_original_049/skyline_cells_far_049.scn"
	var rc:=ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS)
	staged.free()
	print("BAKED_SKYLINE path=",path," surfaces=",count," tris=",sky.far_triangles," rc=",rc)
	quit(0 if rc==OK else 5)
