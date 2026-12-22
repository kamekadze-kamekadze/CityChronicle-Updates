extends SceneTree
const P=preload("res://professional_character_049.gd")
const R=preload("res://residents.gd")
const A=preload("res://character_appearance.gd")
const D=preload("res://professional_details_049.gd")
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,s:String):
	if not ok:errors+=1;printerr("FAIL ",s)
func tris(model:Node3D,visible_only:=false)->int:
	var count:=0
	for mi in model.find_children("*","MeshInstance3D",true,false):
		if visible_only and not mi.visible:continue
		for s in mi.mesh.get_surface_count():count+=mi.mesh.surface_get_array_index_len(s)/3
	return count
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.open_world(false);game.set_process(false)
	var registry:Dictionary=game.host_server.world.npc_047.agents
	var looks:Array[Dictionary]=[]
	for row in registry.values():looks.append(A.decode(row.look,row.style,A.DEFAULT_PALETTE,row.age))
	# Explicitly exercise all six age/sex sources and all existing uniform roles.
	for sex in [0,1]:
		for age in [10,25,70]:
			for shoe in range(4):
				var style:Array=R.style(2).duplicate()
				style[0]=sex;style[6]=shoe
				looks.append(A.decode(0,style,A.DEFAULT_PALETTE,age))
	for role in P.Workwear.OUTFITS:
		var appearance:=A.decode(0,R.style(3),A.DEFAULT_PALETTE,30)
		A.work_clothes(appearance,role);looks.append(appearance)
	var tests:=0;var saved:=0;var variants:Dictionary={}
	var before_us:Array[float]=[];var packed_us:Array[float]=[]
	for id in looks.size():
		var look:Dictionary=looks[id]
		var variant:=P.variant_key(look)
		variants[variant]=int(variants.get(variant,0))+1
		var start:=Time.get_ticks_usec()
		var original:=P.create(2,look,false)
		before_us.append(float(Time.get_ticks_usec()-start))
		start=Time.get_ticks_usec()
		var packed:=P.create(2,look,false,true)
		packed_us.append(float(Time.get_ticks_usec()-start))
		check(original!=null and packed!=null,"both source and packed "+str(id))
		if original and packed:
			check(packed.get_meta("professional_049_packed",false),"all source materials verified "+str(id))
			check(tris(original)==tris(packed),"same source full distant topology "+str(id))
			var n:=packed.find_child("ProfessionalPackedOpaque049",true,false) as MeshInstance3D
			if n:
				tests+=1;saved+=int(n.get_meta("source_surface_count"))-1
				check(n.mesh.get_surface_count()==1 and n.skin.get_bind_count()==48,"one packed skinned surface")
				var a:=n.mesh.surface_get_arrays(0)
				check(a[Mesh.ARRAY_BONES].size()==a[Mesh.ARRAY_VERTEX].size()*4 and a[Mesh.ARRAY_WEIGHTS].size()==a[Mesh.ARRAY_BONES].size(),"exact packed 48-bone channels")
				var orig_rig:Skeleton3D=original.find_children("*","Skeleton3D",true,false)[0]
				var pack_rig:Skeleton3D=packed.find_children("*","Skeleton3D",true,false)[0]
				D.attach_clothing(original,orig_rig,look);D.attach_clothing(packed,pack_rig,look)
				check(tris(original,true)==tris(packed,true),"same visible triangles after saved garment rules "+str(id))
		if original:original.free()
		if packed:packed.free()
	before_us.sort();packed_us.sort()
	print("PACK_CREATE_US source_median=",before_us[before_us.size()/2]," packed_median=",packed_us[packed_us.size()/2]," source_max=",before_us[-1]," packed_max=",packed_us[-1])
	print("PACKED_PROFESSIONAL registry=",registry.size()," checked=",tests," profiles=",looks.size()," variants=",variants," saved_surface_calls=",saved," meshes=",P.PackedCrowd.meshes.size()," errors=",errors)
	quit(4 if errors else 0)
