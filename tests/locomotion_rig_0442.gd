extends SceneTree
## Data independent: probes the imported skin/animation through real engine updates.
const Visual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
const Graphics = preload("res://graphics_settings.gd")
var faults := 0

func _initialize(): call_deferred("run")

func check(ok: bool, description: String):
	if not ok:
		faults += 1
		print("FAIL ", description)

func skeleton(visual: Node3D) -> Skeleton3D:
	return visual.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D

func shin(visual: Node3D) -> Quaternion:
	var rig := skeleton(visual)
	return rig.get_bone_pose_rotation(rig.find_bone("shin.L"))

func gap(a: Quaternion, b: Quaternion) -> float:
	return a.normalized().angle_to(b.normalized())

func run():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 2.1, 6.4)
	cam.make_current()
	var graphics := Graphics.new()
	var actor := Node3D.new()
	root.add_child(actor)
	var visual := Visual.new()
	visual.setup(Appearance.decode(0, [1, 2, 1, 2, 1, 0, 0, 0]), graphics)
	visual.override_level = 0
	actor.add_child(visual)
	for i in range(3): await process_frame
	check(visual.has_modern_model(), "actual pilot rendered")
	if not visual.has_modern_model():
		quit(1)
		return
	var meshes := visual.model.find_children("*", "MeshInstance3D", true, false)
	check(not meshes.is_empty() and meshes[0].skin != null and meshes[0].get_node_or_null(meshes[0].skeleton) == skeleton(visual), "visible mesh resolves imported skin to moving rig")

	var idle := shin(visual)
	var initial_rig := skeleton(visual)
	var thigh := initial_rig.find_bone("thigh.L")
	var idle_thigh := initial_rig.get_bone_pose_rotation(thigh)
	var vertical_bend := 0.0
	for i in range(30):
		actor.position.y = 0.03 if i % 2 == 0 else 0.0
		await process_frame
		vertical_bend = maxf(vertical_bend, gap(idle_thigh, initial_rig.get_bone_pose_rotation(thigh)))
	check(vertical_bend < 0.04, "vertical-only movement does not animate a step")
	actor.position.y = 0.0
	visual.explicit_motion = "walk"
	visual.explicit_speed = 1.65
	var origin := actor.position
	var max_walk := 0.0
	for i in range(37):
		actor.position.z += 1.65 / 60.0
		await process_frame
		max_walk = maxf(max_walk, gap(idle, shin(visual)))
	check(max_walk > 0.25, "walk visibly bends the skinned leg")
	check(absf(actor.position.distance_to(origin) - 1.65 * 37.0 / 60.0) < 0.01, "walking animation never mutates the actor root")
	var phase := visual.animation.current_animation_position / visual.animation.current_animation_length
	var pose := shin(visual)
	visual.override_level = 2
	visual.refresh_now()
	check(visual.lod == 2 and visual.has_modern_model() and visual.clip == "walk", "changing rig LOD keeps the active walk")
	if visual.animation.is_playing():
		var new_phase := visual.animation.current_animation_position / visual.animation.current_animation_length
		check(absf(phase - new_phase) < 0.035 and gap(pose, shin(visual)) < 0.15, "LOD rebuild retains actual posed gait phase")
	else:
		check(false, "LOD rebuild retains actual posed gait phase")
	visual.explicit_motion = "run"
	visual.explicit_speed = 4.8
	var max_run := 0.0
	for i in range(35):
		actor.position.z += 4.8 / 60.0
		await process_frame
		max_run = maxf(max_run, gap(idle, shin(visual)))
	check(visual.clip == "run" and max_run > max_walk + 0.07, "run visibly flexes more than normal walking")
	visual.explicit_motion = ""
	actor.set_meta("character_pose", "prop")
	var carry_bend := 0.0
	var carry_miss := 0.0
	visual.set_process(false)
	for i in range(42):
		actor.position.z += 1.65 / 60.0
		var target := actor.to_global(Vector3(0.25, 1.24, 0.34))
		actor.set_meta("character_right_target", target)
		visual.set_motion_sample(1.65, true)
		visual._process(1.0 / 60.0)
		var rig := skeleton(visual)
		var hand := rig.find_bone("hand.L")
		carry_bend = maxf(carry_bend, gap(idle, shin(visual)))
		carry_miss = maxf(carry_miss, rig.to_global(rig.get_bone_global_pose(hand).origin).distance_to(target))
	check(visual.clip == "walk" and carry_bend > 0.2 and carry_miss < 0.05, "carrying keeps the hand on the prop and the animated feet in stride")
	actor.remove_meta("character_pose")
	actor.remove_meta("character_right_target")
	visual.set_process(true)
	visual.explicit_motion = "idle"
	for i in range(60): await process_frame
	check(visual.clip == "idle" and gap(idle, shin(visual)) < 0.06, "stop transitions to planted idle")
	actor.rotation.y += PI * 0.5
	var max_turn := 0.0
	for i in range(38):
		await process_frame
		max_turn = maxf(max_turn, gap(idle, shin(visual)))
	check(max_turn > 0.06, "turn changes the visible leg pose without actor translation")
	actor.free()
	cam.free()
	print("PASS visible rig locomotion 0.4.4.2" if faults == 0 else "FAILURES %d" % faults)
	quit(0 if faults == 0 else 1)
