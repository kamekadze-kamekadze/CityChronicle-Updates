extends SceneTree
# Actual original source and approved 0.4.8.3 GLBs, imported by Godot.
const MAP := {"Pelvis":"pelvis","Spine":"chest","Neck":"neck","Head":"head","UpperArm_L":"upper_arm.L","UpperArm_R":"upper_arm.R","Forearm_L":"forearm.L","Forearm_R":"forearm.R","Hand_L":"hand.L","Hand_R":"hand.R","Thigh_L":"thigh.L","Thigh_R":"thigh.R","Shin_L":"shin.L","Shin_R":"shin.R","Foot_L":"foot.L","Foot_R":"foot.R"}
var errors: Array[String] = []
func _initialize():
	call_deferred("run")
func check(ok: bool, label: String):
	if not ok:
		errors.append(label)
		printerr("FAIL ",label)
func run():
	var path := "res://character_retarget_049.gd"
	if not ResourceLoader.exists(path):
		printerr("FAIL retarget adapter absent")
		quit(1)
		return
	var adapter_script = load(path)
	if adapter_script == null:
		quit(2)
		return
	var src := (load("res://assets/characters/citizen_lod0.glb") as PackedScene).instantiate() as Node3D
	root.add_child(src)
	var s := src.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var a := src.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	a.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var global_max := 0.0
	var max_len := 0.0
	var tested := 0
	for model_id in ["arianna_483","arianna_483_lod"]:
		var dst := (load("res://benchmark/character483_assets/"+model_id+".glb") as PackedScene).instantiate() as Node3D
		root.add_child(dst)
		var t := dst.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var adapter = adapter_script.new()
		dst.rotation.y=0.4
		check(not adapter.bind(s,t),"reject incompatible root rotation "+model_id)
		dst.rotation.y=0.0
		dst.scale=Vector3(1.2,1,1)
		check(not adapter.bind(s,t),"reject scaled root "+model_id)
		dst.scale=Vector3.ONE
		check(adapter.bind(s,t),"bind "+model_id)
		s.reset_bone_poses()
		adapter.apply_pose()
		t.force_update_all_bone_transforms()
		for i in t.get_bone_count():
			check(t.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion().angle_to(t.get_bone_global_pose(i).basis.orthonormalized().get_rotation_quaternion()) < 0.002,"rest "+t.get_bone_name(i))
		for clip in a.get_animation_list():
			var anim := a.get_animation(clip)
			a.play(clip)
			for frame in range(0,31):
				a.seek(anim.length*float(frame)/30.0,true)
				s.force_update_all_bone_transforms()
				adapter.apply_pose()
				t.force_update_all_bone_transforms()
				tested+=1
				for n in MAP:
					var si := s.find_bone(MAP[n])
					var ti := t.find_bone(n)
					var delta_s := s.get_bone_global_pose(si).basis.orthonormalized() * s.get_bone_global_rest(si).basis.orthonormalized().inverse()
					var delta_t := t.get_bone_global_pose(ti).basis.orthonormalized() * t.get_bone_global_rest(ti).basis.orthonormalized().inverse()
					var angle := delta_s.get_rotation_quaternion().angle_to(delta_t.get_rotation_quaternion())
					global_max=maxf(global_max,angle)
					check(angle<0.004,"%s %s %s angle %.5f"%[model_id,clip,n,angle])
					if t.get_bone_parent(ti)>=0:
						var err:=absf(t.get_bone_rest(ti).origin.length()-t.get_bone_pose_position(ti).length())
						max_len=maxf(max_len,err)
						check(err<0.00001,"bone length "+n)
			a.stop()
		dst.free()
	src.free()
	print("RETARGET_FIXTURE clips=6 models=2 sampled=",tested," max_angular_error_rad=",global_max," max_bone_rest_length_error_m=",max_len," failures=",errors.size())
	quit(0 if errors.is_empty() else 3)
