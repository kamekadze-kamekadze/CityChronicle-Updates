extends SceneTree
const Presentation = preload("res://npc_posture_047.gd")
const Routes = preload("res://npc_routes_047.gd")
const Roads = preload("res://paths.gd")
const CharacterVisual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
var failures := 0
func check(value: bool, tag: String):
	if not value:
		failures += 1
		print("FAIL ",tag)
func _initialize():
	run.call_deferred()
func run():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,2.0,4.0)
	camera.current = true
	var actor := Node3D.new()
	root.add_child(actor)
	var visual := CharacterVisual.new()
	visual.setup(Appearance.decode(1,[0,0,0,0,0,0,0,0],Appearance.DEFAULT_PALETTE,30),null)
	visual.override_level = 0
	actor.add_child(visual)
	visual.refresh_now()
	check(visual.has_modern_model() and is_instance_valid(visual.interaction.rig),"real rig loaded")
	var rig: Skeleton3D = visual.interaction.rig
	var model: Node3D = visual.model
	Presentation.apply(actor,visual,"food",0.0,0.75,false)
	check(actor.get_meta("character_pose","") == "domestic" and actor.has_meta("character_right_target") and visual.explicit_motion == "idle","meal uses hand-targeted existing skeleton pose")
	visual.set_pose_now(0.2)
	var first_bone := rig.get_bone_pose_rotation(rig.find_bone("forearm.L"))
	var first: Vector3 = actor.get_meta("character_right_target",Vector3.ZERO)
	Presentation.apply(actor,visual,"food",0.0,1.4,false)
	visual.set_pose_now(0.2)
	check(actor.get_meta("character_right_target",Vector3.ZERO).distance_to(first)>0.05 and rig.get_bone_pose_rotation(rig.find_bone("forearm.L")).angle_to(first_bone)>0.04,"meal moves actual forearm through the existing rig")
	Presentation.apply(actor,visual,"work",0.0,0.75,false)
	check(actor.get_meta("character_pose","") == "prop" and actor.has_meta("character_right_target"),"work uses existing arm pose")
	Presentation.apply(actor,visual,"talk",0.0,0.0,false)
	check(visual.explicit_motion == "talk" and not actor.has_meta("character_right_target"),"conversation starts and stale IK target clears")
	Presentation.apply(actor,visual,"sit",0.0,0.0,false)
	visual.set_pose_now(0.2)
	var knee := rig.find_bone("shin.L")
	check(actor.get_meta("character_pose","") == "sit" and actor.has_meta("character_seat_height") and rig.get_bone_pose_rotation(knee).angle_to(rig.get_bone_rest(knee).basis.get_rotation_quaternion()) > 0.6,"supported bench bends actual original skeleton")
	check(is_same(visual.model,model),"postures do not replace the model")
	Presentation.apply(actor,visual,"sit",1.6,1.0,false)
	check(visual.explicit_motion == "walk" and str(actor.get_meta("character_pose","")).is_empty(),"movement takes priority over pose")
	Presentation.apply(actor,visual,"idle",5.25,1.0,false)
	check(visual.explicit_motion == "run","running follows verified motion speed")
	Presentation.apply(actor,visual,"idle",0.0,1.0,false)
	check(visual.explicit_motion == "idle","stopped actor idles")
	var roads := Roads.new()
	var nav := Routes.new()
	var world := {"npc_047":{"agents":{
		"0":{"id":0,"phase":"active","task":"rest","place":"park","from":"park","target":"park","is_inside":false,"style":[0,0,0,0,0,0,0,0]},
		"4":{"id":4,"phase":"active","task":"rest","place":"park","from":"park","target":"park","is_inside":false,"style":[0,0,0,0,0,0,0,0]},
		"5":{"id":5,"phase":"active","task":"sleep","place":"yard","from":"yard","target":"yard","is_inside":true,"style":[0,0,0,0,0,0,0,0]}
	}}}
	var view := nav.snapshot(world,{"place":"park"},800.0,roads)
	check(view.get("0",[]).size()>15 and view["0"][15]=="sit" and view["4"][15]=="idle" and not view.has("5"),"one same bench slot, no duplicate seat or house sleeper")
	if failures == 0: print("PASS authoritative standing/action rig, benches, speech, locomotion and logical sleep")
	quit(failures)
