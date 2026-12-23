extends SceneTree
func _initialize():run.call_deferred()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	seed(496)
	change_scene_to_file("res://main.tscn");await scene_changed
	var g=current_scene
	while not g.boot_ready:await process_frame
	g.tutorial=false;g.open_world(false);g.set_process(false)
	g.graphics_settings.choose("ultra")
	var host=g.host_server
	for minute in range(int(host.world.npc_047.minute)+5,721,5):
		host.world.seconds=(minute-480)/0.8
		host.living_city_step(minute)
	g.show_world(host.request({"key":host.owner,"npc_view_047":true}))
	g.district.update(g,720,"")
	var crowd=g.boulevard.crowd
	for i in 40:
		crowd.tick(g,0.04,Vector3.ZERO);g.boulevard.sync_walkers(0.04,Vector3.ZERO)
	var rows:Array=[]
	var total:=0
	for n in g.find_children("*","GeometryInstance3D",true,false):
		if n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not n.is_visible_in_tree():continue
		var mesh:Mesh
		var instances:=1
		if n is MeshInstance3D:mesh=n.mesh
		elif n is MultiMeshInstance3D and n.multimesh!=null:
			mesh=n.multimesh.mesh
			instances=n.multimesh.visible_instance_count if n.multimesh.visible_instance_count>=0 else n.multimesh.instance_count
		if mesh==null:continue
		var tris:=0
		var lods:Array=[]
		for si in mesh.get_surface_count():
			var arrays:Array=mesh.surface_get_arrays(si)
			if arrays.is_empty():continue
			var indices=arrays[Mesh.ARRAY_INDEX]
			var vertices=arrays[Mesh.ARRAY_VERTEX]
			tris+=indices.size()/3 if indices is PackedInt32Array and not indices.is_empty() else vertices.size()/3
			var surface:=RenderingServer.mesh_get_surface(mesh.get_rid(),si)
			var sizes:Array=[]
			for lod in surface.get("lods",[]):sizes.append(lod.get("index_data",PackedByteArray()).size())
			lods.append(sizes)
		var weighted:=tris*instances;total+=weighted
		rows.append({"path":str(n.get_path()),"triangles":tris,"instances":instances,"weighted":weighted,"position":str(n.global_position),"mesh_path":mesh.resource_path,"lods":lods,"kind":n.get_class(),"bias":n.lod_bias,"visibility_range_end":n.visibility_range_end})
	rows.sort_custom(func(a,b):return int(a.weighted)>int(b.weighted))
	print("SHADOW_INVENTORY_0496 ",JSON.stringify({"casters":rows.size(),"weighted_source_triangles":total,"top":rows.slice(0,50),"note":"headless source inventory, not render pass counts; includes off-screen casters"}))
	quit()
