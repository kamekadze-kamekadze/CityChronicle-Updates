extends SceneTree
const Baker = preload("res://character_animation_bake_049.gd")
const PoseTransfer = preload("res://character_retarget_049.gd")
var failures:=0
func _initialize(): run.call_deferred()
func check(ok: bool, label: String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func run():
	var src := (load("res://assets/characters/citizen_lod0.glb") as PackedScene).instantiate() as Node3D
	root.add_child(src)
	var sr := src.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var old := src.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	var dst := (load("res://benchmark/character483_assets/arianna_483.glb") as PackedScene).instantiate() as Node3D
	var lod := (load("res://benchmark/character483_assets/arianna_483_lod.glb") as PackedScene).instantiate() as Node3D
	root.add_child(dst);root.add_child(lod)
	var started:=Time.get_ticks_usec()
	var lib := Baker.build(src,dst,240)
	var us:=Time.get_ticks_usec()-started
	if lib==null:quit(4);return
	var expected_names:=old.get_animation_list()
	check(PackedStringArray(lib.get_animation_list())==expected_names,"all clip names unchanged")
	var max_angle:=0.0
	var max_pos:=0.0
	var samples:=0
	for obj in [dst,lod]:
		var rig: Skeleton3D = obj.find_children("*","Skeleton3D",true,false)[0]
		var p:=AnimationPlayer.new()
		obj.add_child(p)
		p.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		p.add_animation_library("",lib)
		var transfer:=PoseTransfer.new()
		check(transfer.bind(sr,rig),"bind playback")
		for clip in expected_names:
			var original:=old.get_animation(clip)
			check(p.get_animation(clip).loop_mode==original.loop_mode,"loop equivalence")
			check(is_equal_approx(p.get_animation(clip).length,original.length),"length equivalence")
			old.play(clip)
			p.play(clip)
			for f in range(41):
				var t:=original.length*float(f)/40
				# First obtain bake's playback results from target itself.
				p.seek(t,true)
				rig.force_update_all_bone_transforms()
				var before: Dictionary={}
				for name in PoseTransfer.BONE_MAP:
					var id:=rig.find_bone(name)
					before[name]=rig.get_bone_pose_rotation(id)
				var y_before:=rig.get_bone_pose_position(rig.find_bone("Pelvis"))
				# Then compare against direct retarget at exactly the same time.
				old.seek(t,true)
				check(transfer.apply_pose(),"direct pose")
				for name in PoseTransfer.BONE_MAP:
					var id:=rig.find_bone(name)
					var rotation: Quaternion=before[name]
					var angle:=rotation.angle_to(rig.get_bone_pose_rotation(id))
					max_angle=maxf(max_angle,angle)
					check(angle<0.02,"clip interpolation "+str(clip)+" "+name)
				var pos:=y_before.distance_to(rig.get_bone_pose_position(rig.find_bone("Pelvis")))
				max_pos=maxf(max_pos,pos)
				check(pos<0.002,"root motion interpolation")
				samples+=1
			old.stop();p.stop()
		p.free()
	var path:="user://retarget_049_library.res"
	check(ResourceSaver.save(lib,path)==OK,"save reusable library")
	var bytes:=FileAccess.get_file_as_bytes(path).size()
	print("BAKE_FIXTURE clips=",lib.get_animation_list()," samples=",samples," build_us=",us," max_rotation_error_rad=",max_angle," max_root_error_m=",max_pos," serialized_bytes=",bytes," failures=",failures)
	src.free();dst.free();lod.free()
	quit(0 if failures==0 else 5)
