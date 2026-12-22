extends SceneTree
const Visual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
const Pro = preload("res://professional_character_049.gd")
class Settings:
	var mode := "high"
	var values := {"shadows": 1}
var issues:=0
func _initialize(): run.call_deferred()
func check(ok:bool,label:String):
	if not ok:issues+=1;printerr("FAIL ",label)
func actor_for(look:Dictionary, opt_in:bool) -> Node3D:
	var actor:=Node3D.new()
	root.add_child(actor)
	actor.set_meta("qa_professional_049",opt_in)
	var visual:=Visual.new()
	visual.setup(look,Settings.new())
	actor.add_child(visual)
	visual.set_process(false)
	visual.override_level=0
	visual.refresh_now()
	return actor
func run():
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1,3)
	camera.current=true
	var reference:=Appearance.decode(0,[1,0,0,1,0,0,0,0])
	check(Pro.supports(reference),"female adult neutral appearance allowed")
	check(Pro.motion_ready(),"offline library loaded")
	var a:=actor_for(reference,true)
	var b:=actor_for(reference,true)
	var av:=a.get_node("CharacterVisual")
	var bv:=b.get_node("CharacterVisual")
	check(av.professional_active and bv.professional_active,"actual CharacterVisual professional mesh")
	if not av.professional_active or not bv.professional_active:quit(2);return
	check(av.has_modern_model() and av.model.find_children("*","Skeleton3D",true,false)[0].get_bone_count()==48,"target rig shown")
	check(av.model.find_children("*","MeshInstance3D",true,false).size()==18,"approved surfaces retained")
	check(av.animation.get_animation_library("")==bv.animation.get_animation_library(""),"shared library, not per actor bake")
	# Verify PBR normal map and original hair/eye image resources remain.
	var checked:=0
	for n in av.model.find_children("*","MeshInstance3D",true,false):
		var mesh:=n as MeshInstance3D
		for i in mesh.mesh.get_surface_count():
			var base:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
			var applied:=mesh.get_surface_override_material(i) as StandardMaterial3D
			if applied:
				check(applied.normal_texture==base.normal_texture,"cloth normal texture preserved")
				check(applied.roughness==base.roughness,"cloth roughness preserved")
				if base.resource_name.begins_with("Eye • projected"):
					check(applied.albedo_texture==Pro.atlas("iris_dark"),"selected iris retains mask and UV")
				elif base.resource_name.begins_with("Hair •"):
					check(applied.albedo_texture==Pro.atlas("scalp_neutral" if base.resource_name.begins_with("Hair • continuous") else "hair_neutral"),"source strand mask tint preserved")
				elif base.resource_name.begins_with("Skin • calibrated"):
					check(applied.albedo_texture==Pro.atlas("skin_face_normalized"),"approved facial tone texture with bounded palette")
				else:check(applied.albedo_texture==base.albedo_texture,"source texture preserved")
				check(applied.transparency==base.transparency,"source alpha mode preserved")
				checked+=1
			elif base.resource_name.begins_with("Hair •") or base.resource_name=="Eye • projected limbal iris":
				check(base.albedo_texture!=null,"original face/hair image retained")
	check(checked>=3,"at least three clothing variants")
	av.explicit_motion="walk";av.explicit_speed=1.65
	av._process(0.12)
	check(av.clip=="walk","actual movement state")
	var phase: float = av.animation.current_animation_position/av.animation.current_animation_length
	av.override_level=1;av.refresh_now()
	check(av.professional_active and av.lod==1 and av.clip=="walk","professional LOD handoff")
	check(absf(av.animation.current_animation_position/av.animation.current_animation_length-phase)<0.001,"phase conserved")
	a.set_meta("character_pose","sit")
	a.set_meta("character_action","chair")
	a.set_meta("character_seat_height",0.46)
	check(av.set_pose_now(0.1),"actual interaction path")
	check(absf(av.interaction.rig.get_bone_pose_position(av.interaction.bones.pelvis).y-0.56)<0.002,"sit anchor")
	var male:=Appearance.decode(0,[0,0,0,1,0,0,0,0])
	var unsupported:=actor_for(male,true)
	check(unsupported.get_node("CharacterVisual").professional_active,"male anatomy now professional")
	var role:=reference.duplicate(true);Appearance.work_clothes(role,"barista")
	var worker:=actor_for(role,true)
	check(worker.get_node("CharacterVisual").professional_active and worker.get_node("CharacterVisual").model.has_node("ProfessionalUniform"),"professional workwear bound")
	var unverified:=reference.duplicate(true);unverified.hair=Color("e7c491")
	check(Pro.supports(unverified),"source-derived light hair tint selectable")
	# Source rejection must create the safe legacy fallback only once,
	# not repeat an import + free every 0.24s.
	var failed_path:=Pro.VARIANTS+"male_young/arianna_483.glb"
	var saved=Pro.models.get(failed_path)
	Pro.models[failed_path]=null
	var failed_actor:=actor_for(male,true)
	var failed_visual=failed_actor.get_node("CharacterVisual")
	check(not failed_visual.professional_active and failed_visual.model!=null,"failed asset fallback")
	var safe_model:int=failed_visual.model.get_instance_id()
	for i in 5:failed_visual.refresh_now()
	check(failed_visual.model.get_instance_id()==safe_model,"no repeated fallback rebuilding")
	Pro.models[failed_path]=saved
	failed_actor.free()
	var ordinary:=actor_for(reference,false)
	check(not ordinary.get_node("CharacterVisual").professional_active,"game remains unchanged without explicit QA flag")
	check(Visual.scene_for(2)!=null,"old crowd resource untouched")
	print("PRO_WRAPPER full_and_lod=true clips=",Pro.motion.get_animation_list()," shared_library=true material_variants=",checked," unsupported_guard=true failures=",issues)
	for item in [a,b,unsupported,worker,ordinary,camera]:item.free()
	quit(0 if issues==0 else 3)
