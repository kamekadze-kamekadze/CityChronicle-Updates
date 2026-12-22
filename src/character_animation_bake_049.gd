extends RefCounted
## Build a reusable library offline, not per citizen at runtime.
## Imported original animation names and loop modes are preserved.
const PoseTransfer = preload("res://character_retarget_049.gd")
static func build(source_model: Node3D, target_model: Node3D, hz: int = 240) -> AnimationLibrary:
	var sources := source_model.find_children("*","Skeleton3D",true,false)
	var targets := target_model.find_children("*","Skeleton3D",true,false)
	var players := source_model.find_children("*","AnimationPlayer",true,false)
	if sources.size()!=1 or targets.size()!=1 or players.size()!=1: return null
	var source: Skeleton3D = sources[0]
	var target: Skeleton3D = targets[0]
	var player: AnimationPlayer = players[0]
	var transfer := PoseTransfer.new()
	if not transfer.bind(source,target): return null
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var relative := target_model.get_path_to(target)
	var library := AnimationLibrary.new()
	for clip in player.get_animation_list():
		if clip == "RESET": continue
		var original := player.get_animation(clip)
		if original.length<=0: return null
		var copied := Animation.new()
		copied.length=original.length
		copied.loop_mode=original.loop_mode
		copied.step=1.0/float(hz)
		var row: Dictionary = {}
		for target_name in PoseTransfer.BONE_MAP:
			var idx := target.find_bone(target_name)
			var track := copied.add_track(Animation.TYPE_ROTATION_3D)
			copied.track_set_path(track,NodePath(str(relative)+":"+str(target_name)))
			row[idx]=track
		var pelvis := target.find_bone("Pelvis")
		var pelvis_track := copied.add_track(Animation.TYPE_POSITION_3D)
		copied.track_set_path(pelvis_track,NodePath(str(relative)+":Pelvis"))
		player.stop()
		source.reset_bone_poses()
		target.reset_bone_poses()
		player.play(clip)
		var samples:=maxi(1,ceili(original.length*hz))
		for i in range(samples+1):
			var time := original.length*float(i)/float(samples)
			player.seek(time,true)
			if not transfer.apply_pose(): return null
			for id in row:
				copied.rotation_track_insert_key(row[id],time,target.get_bone_pose_rotation(id))
			copied.position_track_insert_key(pelvis_track,time,target.get_bone_pose_position(pelvis))
		if library.add_animation(clip,copied)!=OK:return null
	player.stop()
	source.reset_bone_poses()
	target.reset_bone_poses()
	return library
