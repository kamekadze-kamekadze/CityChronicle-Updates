extends SceneTree
const Arch=preload("res://benchmark/architecture_483.gd")
func _initialize():run.call_deferred()
func run():
	var paths:Array[String]=["res://benchmark/architecture483_assets/house.glb","res://benchmark/architecture483_assets/cafe.glb","res://benchmark/architecture483_assets/street.glb","res://assets/city_original_049/residential_2.glb","res://assets/city_original_049/residential_3.glb","res://assets/city_original_049/residential_4.glb","res://assets/city_original_049/commercial_market.glb","res://assets/city_original_049/tree_0.glb"]
	for path in paths:
		var mdl:=Arch._instantiate(path.get_file().get_basename(),path)
		var stats:Dictionary={"surfaces":0,"shadow_mesh":0,"triangles":0,"verts":0,"shadow_verts":0,"opaque":0,"transparent":0,"lod_groups":{}}
		for n in mdl.find_children("*","MeshInstance3D",true,false):
			var mesh:=n.mesh as ArrayMesh
			if mesh==null:continue
			for s in mesh.get_surface_count():
				var m:=n.get_active_material(s) as StandardMaterial3D
				if m==null:continue
				var arr:=mesh.surface_get_arrays(s)
				var sv:=mesh.shadow_mesh
				stats.surfaces+=1;stats.triangles+=arr[Mesh.ARRAY_INDEX].size()/3;stats.verts+=arr[Mesh.ARRAY_VERTEX].size()
				if sv!=null and sv.get_surface_count()>s:
					stats.shadow_mesh+=1;stats.shadow_verts+=sv.surface_get_array_len(s)
				if m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:stats.opaque+=1
				else:stats.transparent+=1
				var key:String=str(n.get_meta("lod_detail",0))+":"+str(m.cull_mode)+":"+str(m.transparency)
				stats.lod_groups[key]=int(stats.lod_groups.get(key,0))+1
		print("SHADOW_ASSET ",path.get_file()," ",stats)
		mdl.free()
	quit()
