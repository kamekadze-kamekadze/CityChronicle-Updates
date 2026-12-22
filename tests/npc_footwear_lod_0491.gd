extends SceneTree
const Pro = preload("res://professional_character_049.gd")
func _initialize():run.call_deferred()
func run():
	var p := load("res://assets/city_original_049/characters/male_young/arianna_483_lod.glb") as PackedScene
	if p==null: quit(2);return
	var n:=p.instantiate() as Node3D
	root.add_child(n)
	var rig:=n.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var sources: Dictionary = {}
	for m in n.find_children("*","MeshInstance3D",true,false):
		if m.mesh.surface_get_material(0).resource_name.begins_with("Footwear •"):
			sources[m.name]=RenderingServer.mesh_get_surface(m.mesh.get_rid(),0).get("lods",[])
	Pro.shape_footwear(n,rig,{"shoe_shape":2})
	var source_count:=0
	var output_count:=0
	for m in n.find_children("*","MeshInstance3D",true,false):
		if not sources.has(m.name):continue
		var a:Array=sources[m.name]
		var b:Array=RenderingServer.mesh_get_surface(m.mesh.get_rid(),0).get("lods",[])
		source_count+=a.size()
		output_count+=b.size()
		if a.size()!=b.size():
			printerr("FAIL missing imported LOD ",m.name," ",a.size()," -> ",b.size());quit(3);return
		for i in a.size():
			if a[i].index_data!=b[i].index_data or b[i].edge_length<a[i].edge_length:
				printerr("FAIL source topology/error not retained");quit(4);return
	if source_count<=0:quit(5);return
	print("PASS retained ",output_count," imported footwear LOD levels with identical index buffers")
	n.free()
	quit()
