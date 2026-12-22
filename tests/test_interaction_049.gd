extends SceneTree
const Interaction = preload("res://character_pose.gd")
var failed:=0
func _initialize(): run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:
		failed+=1
		printerr("FAIL ",msg)
func run():
	for path in ["res://assets/characters/citizen_lod0.glb","res://benchmark/character483_assets/arianna_483.glb","res://benchmark/character483_assets/arianna_483_lod.glb"]:
		var actor:=Node3D.new()
		root.add_child(actor)
		var instance:Node3D=(load(path) as PackedScene).instantiate()
		actor.add_child(instance)
		var rig:=instance.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var pose:=Interaction.new()
		pose.bind(rig)
		for k in ["pelvis","spine","chest","neck","head","thigh.L","thigh.R","shin.L","shin.R","upper_arm.L","upper_arm.R","forearm.L","forearm.R","hand.L","hand.R"]:
			check(pose.bones[k]>=0,path+" mapped "+k)
		if pose.bones.pelvis<0 or pose.bones["hand.L"]<0:actor.free();continue
		var drivers:Array[Node3D]=[]
		for i in range(4):
			var d:=Node3D.new();actor.add_child(d)
			for j in range(2):var child:=Node3D.new();d.add_child(child)
			drivers.append(d)
		actor.set_meta("character_seat_height",0.46)
		actor.set_meta("character_action","chair")
		pose.apply(actor,"sit",drivers,0.0,1.0)
		rig.force_update_all_bone_transforms()
		check(absf(rig.get_bone_pose_position(pose.bones.pelvis).y-0.56)<0.002,path+" same seat origin")
		var sit:=rig.get_bone_pose_rotation(pose.bones["thigh.L"])
		var rest:=rig.get_bone_rest(pose.bones["thigh.L"]).basis.orthonormalized().get_rotation_quaternion()
		check(sit.angle_to(rest)>1.0,path+" seated leg animation")
		actor.remove_meta("character_seat_height")
		actor.set_meta("character_action","phone")
		pose.apply(actor,"prop",drivers,0.0,1.0)
		rig.force_update_all_bone_transforms()
		var hand:Vector3=rig.get_bone_global_pose(pose.bones["hand.L"]).origin
		var goal:=hand+Vector3(0.02,0.02,0.03)
		actor.set_meta("character_right_target",rig.to_global(goal))
		pose.apply(actor,"prop",drivers,0.0,1.0)
		rig.force_update_all_bone_transforms()
		var error:=rig.get_bone_global_pose(pose.bones["hand.L"]).origin.distance_to(goal)
		print("INTERACTION ",path," seat_y=0.56 grip_error_m=",error)
		check(error<0.04,path+" reachable grip target")
		actor.free()
	print("INTERACTION_FIXTURE failures=",failed)
	quit(0 if failed==0 else 1)
