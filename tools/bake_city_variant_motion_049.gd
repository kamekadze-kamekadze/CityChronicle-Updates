extends SceneTree
## Offline build; never per-NPC. Final release must rebuild on exact 4.7.2.
const Baker=preload("res://character_animation_bake_049.gd")
const VARIANTS=["male_young","male_old","male_child","female_old","female_child"]
const ROOT="res://assets/city_original_049/characters/"
func _initialize():run.call_deferred()
func run():
	if not "--write-professional-variants" in OS.get_cmdline_user_args():quit(2);return
	for key in VARIANTS:
		var folder:String=ROOT+key
		var original:PackedScene=load(folder+"/arianna_483.glb")
		var coarse:PackedScene=load(folder+"/arianna_483_lod.glb")
		if original==null or coarse==null:quit(3);return
		var source:Node3D=(load("res://assets/characters/citizen_lod0.glb") as PackedScene).instantiate()
		var target:Node3D=original.instantiate()
		var target_lod:Node3D=coarse.instantiate()
		root.add_child(source);root.add_child(target);root.add_child(target_lod)
		var rig:=target.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var rig_lod:=target_lod.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		if rig.get_bone_count()!=48 or rig_lod.get_bone_count()!=48:quit(4);return
		for i in rig.get_bone_count():
			if rig.get_bone_name(i)!=rig_lod.get_bone_name(i) or not rig.get_bone_rest(i).is_equal_approx(rig_lod.get_bone_rest(i)):
				printerr("REST MISMATCH ",key," ",i);quit(5);return
		var library:=Baker.build(source,target,240)
		if library==null:quit(6);return
		var dest:String=folder+"/motion.res"
		var result:=ResourceSaver.save(library,dest,ResourceSaver.FLAG_COMPRESS)
		print("CITY_MOTION ",key," result=",result," clips=",library.get_animation_list()," bones=",rig.get_bone_count()," bytes=",FileAccess.get_file_as_bytes(dest).size())
		source.free();target.free();target_lod.free()
		if result!=OK:quit(7);return
	quit(0)
