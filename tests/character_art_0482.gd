extends SceneTree
const Art = preload("res://benchmark/character_482.gd")
var failures: Array[String] = []

func _initialize():
	run.call_deferred()

func expect(value: bool, reason: String):
	if not value:
		failures.append(reason)

func mesh_count(n: Node) -> int:
	var count := int(n is MeshInstance3D)
	for child in n.get_children():
		count += mesh_count(child)
	return count

func run():
	var full := Art.build(true)
	var lod := Art.build(false)
	root.add_child(full)
	root.add_child(lod)
	expect(mesh_count(full) >= 12 and mesh_count(lod) >= 12, "both models provide all material surfaces")
	for actor in [full, lod]:
		var rig := Art.rig_for_test(actor)
		expect(is_instance_valid(rig) and rig.get_bone_count() >= 18, "both variants have the body rig")
		if not is_instance_valid(rig):
			continue
		var thigh := rig.find_bone("Thigh_L")
		var arm := rig.find_bone("UpperArm_R")
		var eye := rig.find_bone("Eye_L")
		expect(thigh >= 0 and arm >= 0 and eye >= 0, "rig exposes the posing socket names")
		if thigh < 0 or arm < 0 or eye < 0:
			continue
		var idle_leg := rig.get_bone_pose_rotation(thigh)
		var idle_eye := rig.get_bone_pose_rotation(eye)
		Art.pose(actor, 0.24, "walk")
		Art.pose(actor, 0.48, "walk")
		expect(not rig.get_bone_pose_rotation(thigh).is_equal_approx(idle_leg), "walking changes thigh pose")
		expect(not rig.get_bone_pose_rotation(eye).is_equal_approx(idle_eye), "gaze is independently driven")
		Art.pose(actor, 1.0, "run")
		var running_arm := rig.get_bone_pose_rotation(arm)
		Art.pose(actor, 1.25, "sit")
		Art.pose(actor, 1.50, "sit")
		expect(not rig.get_bone_pose_rotation(arm).is_equal_approx(running_arm), "sitting changes arm pose")
	var face := Art._find_blink_mesh(full)
	expect(is_instance_valid(face) and not is_instance_valid(Art._find_blink_mesh(lod)), "full-resolution facial morph exists independently of LOD")
	if is_instance_valid(face):
		var material := face.get_active_material(0) as StandardMaterial3D
		expect(material != null and material.albedo_color.r > material.albedo_color.b + 0.07 and material.albedo_color.r < 0.9, "face retains non-white material base color in Godot")
		expect(full.find_child("*Contiguous*neck*", true, false) != null, "head has anatomical collar connection")
		var blink := face.find_blend_shape_by_name(&"Blink")
		Art.pose(full, 4.175, "idle")
		expect(face.get_blend_shape_value(blink) > 0.9, "blink closes on cue")
		Art.pose(full, 4.5, "idle")
		expect(face.get_blend_shape_value(blink) < 0.01, "blink reopens")
	if failures.is_empty():
		print("PASS character_art_0482: rig of both LODs; walk, run, sit; independent gaze and native eyelid morph")
	else:
		print("FAIL character_art_0482: ", failures)
	quit(0 if failures.is_empty() else 1)
