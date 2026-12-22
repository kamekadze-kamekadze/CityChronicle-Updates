extends SceneTree
func _initialize():
	var p:=load("res://benchmark/architecture483_assets/house.glb") as PackedScene
	var root:=p.instantiate()
	for n in root.find_children("*","MeshInstance3D",true,false).slice(0,3):
		var m:=n.mesh as ArrayMesh
		for target in [m,m.shadow_mesh]:
			if not target:continue
			var data:=RenderingServer.mesh_get_surface(target.get_rid(),0)
			print(n.name," server_keys=",data.keys()," lod_count=",data.get("lods",[]).size())
			for prop in target.get_property_list():
				if "surface" in prop.name:
					var v=target.get(prop.name)
					if v is Array:
						print("PROPERTY ",prop.name," len=",v.size())
						if not v.is_empty() and v[0] is Dictionary:print("KEYS ",v[0].keys()," lods? ",v[0].has("lods"))
	root.free();quit()
