extends SceneTree
const Ref=preload("res://../tests/professional_character_reference_0494.gd")
const Pro=preload("res://professional_character_049.gd")
func signature(template:Dictionary)->Array:
	if template.is_empty():return []
	var result:Array=[template.rest]
	for row in template.meshes:
		var skin:Skin=row.skin
		var bind:Array=[]
		for i in skin.get_bind_count():bind.append([skin.get_bind_name(i),skin.get_bind_bone(i),skin.get_bind_pose(i)])
		var surfaces:Array=[]
		for i in row.mesh.get_surface_count():surfaces.append(row.mesh.surface_get_arrays(i))
		result.append([row.name,row.transform,surfaces,bind])
	return result
func _initialize():
	var old:Array[int]=[];var updated:Array[int]=[]
	var cases:=0
	for trial in 3:
		Ref.hair_templates.clear();Pro.hair_templates.clear()
		for sex in [0,1]:
			for band in [0,2,3]:
				for lod in [0,1]:
					for style in [1,2]:
						var look:Dictionary={"sex":sex,"band":band,"hair_shape":style,"hat":0}
						var resource:=Pro._resource(lod,look)
						var model:=resource.instantiate()
						var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
						# Warm both code paths' shared immutable PackedScene.
						Ref._hair_pack(lod,look);Pro._hair_pack(lod,look)
						var a:Dictionary;var b:Dictionary
						for side in ([0,1] if cases%2==0 else [1,0]):
							var t:=Time.get_ticks_usec()
							if side==0:a=Ref._hair_template(rig,lod,look);old.append(Time.get_ticks_usec()-t)
							else:b=Pro._hair_template(rig,lod,look);updated.append(Time.get_ticks_usec()-t)
						if a.is_empty() or signature(a)!=signature(b):printerr("FAIL hair parity ",look," LOD",lod);quit(2);return
						model.free();cases+=1
	old.sort();updated.sort()
	print("HAIR_VALIDATE_0494 cases=",cases," old_med_us=",old[cases/2]," old_max_us=",old[-1]," new_med_us=",updated[cases/2]," new_max_us=",updated[-1]," exact=true")
	quit()
