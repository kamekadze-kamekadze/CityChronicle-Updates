extends SceneTree
const Pro=preload("res://professional_character_049.gd")
const Workwear=preload("res://professional_clothing.gd")
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:failures+=1;printerr("FAIL ",label)
func actor_check(game:Node,style:Array,age:int,role:String,lods:Array)->void:
	# Actual game.person() creates the production actor in the primary scene,
	# including existing style decoder and role uniforms.
	var actor:Node3D=game.person("QA",0,style,age,role)
	actor.position=Vector3(1.8,.08,3.2)
	var v=actor.get_node("CharacterVisual")
	for lod in lods:
		v.override_level=lod;v.refresh_now()
		var key:=Pro.variant_key(v.look)
		check(v.professional_active,"actual game character "+key+" role "+role+" style "+str(style)+" lod "+str(lod))
		if not v.professional_active:continue
		var rig:=v.model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		check(rig.get_bone_count()==48,"48 bones")
		if int(v.look.hair_shape)>0 and int(v.look.hat)==0:
			var hairs:Array=v.model.find_children("*","MeshInstance3D",true,false).filter(func(n):return n.has_meta("professional_hair_049"))
			check(hairs.size()==2,"two complete hair modules "+key)
			for n in hairs:
				check(n.skin!=null and n.get_node_or_null(n.skeleton)==rig,"hair actual bound rig "+key)
		if int(v.look.hat)>0:
			check(v.model.find_children("ProfessionalHat","MeshInstance3D",true,false).size()==1,"actual hat geometry")
		if int(v.look.face)==1:
			check(v.model.find_children("ProfessionalGlasses*","MeshInstance3D",true,false).size()==2,"frames and lenses")
		if role.is_empty() and int(v.look.top_shape) in [1,2]:
			check(v.model.find_children("ProfessionalCasualTop","MeshInstance3D",true,false).size()==1,"saved top geometry")
		if role.is_empty() and int(v.look.pants_shape)==2:
			check(v.model.find_children("ProfessionalCargoPocket","MeshInstance3D",true,false).size()==2,"cargo geometry")
		if role.is_empty() and int(v.look.shoe_shape)>0:
			check(v.model.find_children("*","MeshInstance3D",true,false).filter(func(n):return n.has_meta("saved_shoe_style")).size()>=3,"actual footwear mesh variant")
		if not role.is_empty():
			var uniform:=v.model.get_node_or_null("ProfessionalUniform") as MeshInstance3D
			check(uniform!=null,"actual work uniform "+role)
			if uniform:
				check(uniform.skin!=null and uniform.get_node_or_null(uniform.skeleton)==rig,"workwear target rig "+role)
				var a:=uniform.mesh.surface_get_arrays(0)
				check(a[Mesh.ARRAY_BONES].size()==a[Mesh.ARRAY_VERTEX].size()*4,"actual skin weights")
				v.animation.play("walk");v.animation.advance(.12)
				rig.force_update_all_bone_transforms()
		print("DETAIL_CASE ",key," hair=",v.look.hair_shape," face=",v.look.face," hat=",v.look.hat," uniform=",role," lod=",lod," professional=",v.professional_active)
	actor.free()
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false;game.open_world(false);game.set_process(false)
	for sex in [0,1]:
		for age in [8,24,65]:
			for hair in [0,1,2]:actor_check(game,[sex,hair,(hair+sex)%4,(age+hair)%4,0,hair,0,0],age,"",[0,1])
		for hat in [1,2,3]:actor_check(game,[sex,2,1,1,0,1,0,hat<<6],24,"",[0,1])
		for style in [1,2,3]:actor_check(game,[sex,style%3,style,1,0,0,0,style|(style<<2)|(style<<4)],24,"",[0,1])
		for role in Workwear.OUTFITS:actor_check(game,[sex,1,2,1,1,2,0,23],24,role,[0,1])
	check(game.host_server.world.npc_047.agents.size()==176,"all NPC unchanged")
	print("DETAILS_DONE failures=",failures)
	quit(4 if failures else 0)
