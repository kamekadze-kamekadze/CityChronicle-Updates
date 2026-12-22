extends SceneTree
## Counts only currently visible static world architecture nodes, not
## hidden legacy or inactive skyline alternatives. This is scene-tree
## eligibility; it is NOT the actual renderer's shadow draw count.
var output:Dictionary={}
func _initialize():run.call_deferred()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	game.open_world(false)
	game.graphics_settings.choose("ultra")
	var camera=game.camera
	game.set_process(false)
	var art=game.original_street_049
	for view in [["crowd",Vector3(8,4.5,12),Vector3(0,1.1,4.)],["skyline",Vector3(14,12,4),Vector3(0,4,-30)],["north",Vector3(-7.5,2.8,-24.9),Vector3(-9.5,.65,-29.9)]]:
		camera.position=view[1];camera.look_at(view[2])
		art.skyline_lod.update(camera.position)
		game.district.clock=-1;game.district.update(game,720,"street")
		var visible:=0;var items:Array=[];var bins:Dictionary={}
		for root_node in [art.house,art.cafe,art.setting]+art.residential+art.landscape_art.buildings+art.landscape_art.fixtures+art.commercial_shops.values()+art.street_modules+art.skyline_templates:
			if not is_instance_valid(root_node):continue
			for n in root_node.find_children("*","MeshInstance3D",true,false):
				if not n.is_visible_in_tree() or n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or n.mesh==null:continue
				visible+=1
				var bounds:AABB=n.global_transform*n.mesh.get_aabb()
				var r:float=bounds.size.length()*.5
				var distance:float=camera.global_position.distance_to(bounds.get_center())
				var tri:=0
				for j in n.mesh.get_surface_count():tri+=n.mesh.surface_get_array_index_len(j)/3
				var key:="fine" if n.has_meta("lod_detail") and int(n.get_meta("lod_detail"))==2 else "other"
				if not bins.has(key):bins[key]={"nodes":0,"triangles":0,"far_small":0,"far_small_triangles":0}
				bins[key].nodes+=1;bins[key].triangles+=tri
				if r<=.18 and distance>=30.:
					bins[key].far_small+=1;bins[key].far_small_triangles+=tri
					items.append({"name":str(n.name),"root":str(root_node.name),"r":r,"distance":distance,"triangles":tri,"fine":key=="fine"})
		output[view[0]]={"visible_static_casters":visible,"groups":bins,"candidates":items}
	var out:=OS.get_environment("CC049_CAPTURE")
	var f:=FileAccess.open(out,FileAccess.WRITE);f.store_string(JSON.stringify(output,"  "));f.close()
	print("OPTIMIZER_SHADOW_TREE ",output.keys())
	quit()
