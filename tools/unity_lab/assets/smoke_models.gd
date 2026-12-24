extends SceneTree
const ExportRef=preload("res://_unity_export.gd")
func _initialize():call_deferred("run")
func run():
	var e=ExportRef.new()
	if not OS.get_environment("CC_COTTAGE_CAPTURE_PATH").is_empty():
		var catalog:Dictionary=e._cottage_catalog()
		var result:Dictionary={}
		for k in catalog:
			result[k]={}
			for j in catalog[k]:
				var packed:Array=[]
				for t in catalog[k][j]:packed.append(e._tr(t))
				result[k][j]=packed
		var f:=FileAccess.open(OS.get_environment("CC_COTTAGE_CAPTURE_PATH"),FileAccess.WRITE)
		f.store_string(JSON.stringify(result));f.close();print("Observer templates: ",catalog.keys());quit(0 if catalog.size()==3 else 1);return
	var cell_keys:=OS.get_environment("CC_ASSET_REEXPORT_CELLS")
	if not cell_keys.is_empty():
		var art=load("res://new_city_050/district_art.gd").new()
		art.set_park_optimization(false);art.set_landmark_finish_reuse(true)
		var out_dir:=OS.get_environment("CC_ASSET_TEST_OUT")
		var ok_cell:=true
		for name_key in cell_keys.split(","):
			var fields=name_key.split(":")
			if fields.size()!=4 or fields[0]!="cell":quit(1);return
			var level:=int(fields[3].trim_prefix("lod"))
			var cell_id:=String(fields[1])+":"+String(fields[2])
			var n:Node3D=art.build_cell(cell_id,level)
			root.add_child(n)
			ok_cell=ok_cell and e.export_object(n,name_key,out_dir)
			n.free()
			if level==1:
				n=art.build_cell(cell_id,0);root.add_child(n)
				if art.retier_cell(n,cell_id,1):
					ok_cell=ok_cell and e.export_object(n,name_key+":demoted",out_dir)
				n.free()
		quit(0 if ok_cell else 1);return
	var ok:=true
	var names:={"cafe":"res://benchmark/architecture483_assets/cafe.glb","person":"res://benchmark/character483_assets/arianna_483.glb","taxi":"res://benchmark/vehicle483_assets/taxi_483.glb"}
	var out:=OS.get_environment("CC_ASSET_TEST_OUT")
	for k in names:
		var n:Node3D=(load(names[k]) as PackedScene).instantiate()
		root.add_child(n)
		if k=="person":
			var sk:Skeleton3D=n.find_children("*","Skeleton3D",true,false)[0]
			var ba:=BoneAttachment3D.new();ba.name="TestAttachment";ba.bone_idx=sk.find_bone("Head");sk.add_child(ba)
			var marker:=MeshInstance3D.new();marker.name="TestProbe";marker.mesh=BoxMesh.new();ba.add_child(marker)
		var before:=n.get_child_count()
		var success:bool=e.export_object(n,k,out)
		print(k," ",success," ",e.last_error," ",e.meshes," ",e.triangles," ",e.warnings)
		ok=ok and success and n.get_child_count()==before
		n.free()
	quit(0 if ok else 1)

