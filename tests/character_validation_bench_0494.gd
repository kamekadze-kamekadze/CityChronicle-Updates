extends SceneTree
const Ref=preload("res://../tests/professional_character_reference_0494.gd")
const Pro=preload("res://professional_character_049.gd")
const Appearance=preload("res://character_appearance.gd")
const Life=preload("res://npc_life_047.gd")
func stats(a:Array)->Dictionary:
	a.sort()
	return {"median_us":a[a.size()/2],"max_us":a[-1],"mean_us":float(a.reduce(func(x,y):return x+y,0))/a.size()}
func signature(model:Node3D)->Array:
	var result:=[]
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		result.append([str(mesh.name),mesh.mesh.get_surface_count(),str(mesh.skeleton),mesh.transform])
	var rig=model.find_children("*","Skeleton3D",true,false)[0]
	result.append([rig.get_bone_count(),rig.get_bone_name(0),rig.get_bone_name(rig.get_bone_count()-1)])
	return result
func _initialize():
	var w:={};Life.ensure(w,600)
	var a_times:=[];var b_times:=[]
	for i in 48:
		var actor:Dictionary=w.npc_047.agents[str(i%176)]
		var look:=Appearance.decode(actor.look,actor.style,Appearance.DEFAULT_PALETTE,actor.age)
		# Focus repeated immutable rig validation, not cold hair/footwear construction.
		look.hair_shape=0;look.shoe_shape=0;look.hat=0
		var a:Node3D;var b:Node3D
		var lod:=i%3
		for side in ([0,1] if i%2==0 else [1,0]):
			var t:=Time.get_ticks_usec()
			if side==0:a=Ref.create(lod,look,true);a_times.append(Time.get_ticks_usec()-t)
			else:b=Pro.create(lod,look,true);b_times.append(Time.get_ticks_usec()-t)
		if a==null or b==null:
			printerr("FAIL model creation ",i," ",look);quit(1);return
		if signature(a)!=signature(b):
			printerr("FAIL geometry signature ",i);quit(2);return
		a.free();b.free()
	print("CHARACTER_VALIDATION ",JSON.stringify({"reference":stats(a_times),"candidate":stats(b_times),"samples":a_times.size(),"validated_pairs":Pro.validated_motion_pairs.size()}))
	quit(0)
