extends SceneTree
const Art = preload("res://benchmark/character_483.gd")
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
		for key in ["Fitted*iris*sclera*L", "Fitted*iris*sclera*R"]:
			var lens := actor.find_child(key, true, false) as MeshInstance3D
			expect(lens != null, "both eyes have skinned visible meshes")
			if lens != null:
				var m := lens.get_active_material(0) as StandardMaterial3D
				expect(m != null and m.albedo_texture != null and m.albedo_texture.get_width() >= 256, "anterior iris is imported")
			var hair := actor.find_child("*alpha*clip*swept*", true, false) as MeshInstance3D
			expect(hair != null, "scalp cards are imported")
			if hair != null:
				var mat := hair.get_active_material(0) as StandardMaterial3D
				expect(mat != null and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, "hair uses GPU cutout on both renderers")

		var rig := Art.rig_for_test(actor)
		expect(is_instance_valid(rig) and rig.get_bone_count() == 48, "both variants have the body rig")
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
		var digit := rig.find_bone("Digit_L3_2")
		expect(digit >= 0, "digit skeleton is exposed")
		var idle_digit := rig.get_bone_pose_rotation(digit)
		Art.pose(actor, 0.24, "walk")
		Art.pose(actor, 0.48, "walk")
		expect(not rig.get_bone_pose_rotation(thigh).is_equal_approx(idle_leg), "walking changes thigh pose")
		expect(not rig.get_bone_pose_rotation(eye).is_equal_approx(idle_eye), "gaze is independently driven")
		expect(not rig.get_bone_pose_rotation(digit).is_equal_approx(idle_digit), "fingers articulate instead of using a rigid frozen hand")
		Art.pose(actor, 1.0, "run")
		var running_arm := rig.get_bone_pose_rotation(arm)
		Art.pose(actor, 1.25, "sit")
		Art.pose(actor, 1.50, "sit")
		expect(not rig.get_bone_pose_rotation(arm).is_equal_approx(running_arm), "sitting changes arm pose")
	var face := Art._find_blink_mesh(full)
	expect(is_instance_valid(face) and not is_instance_valid(Art._find_blink_mesh(lod)), "full-resolution facial morph exists independently of LOD")
	if is_instance_valid(face):
		var material := face.get_active_material(0) as StandardMaterial3D
		expect(material != null and material.albedo_texture != null, "sRGB tonal atlas loads on the head")
		if material != null and material.albedo_texture != null:
			var palette := material.albedo_texture.get_image()
			if palette.is_compressed(): palette.decompress()
			var skin := palette.get_pixel(palette.get_width()/2, palette.get_height()/2)
			expect(skin.r > skin.b + 0.07 and skin.r < 0.9, "facial tone is not white")
		expect(face.mesh.get_aabb().size.y > 0.29, "native head mesh extends through the collar")
		var blink := face.find_blend_shape_by_name(&"Blink")
		Art.pose(full, 4.175, "idle")
		expect(face.get_blend_shape_value(blink) > 0.9, "blink closes on cue")
		Art.pose(full, 4.5, "idle")
		expect(face.get_blend_shape_value(blink) < 0.01, "blink reopens")
	if failures.is_empty():
		print("PASS character_art_0483: 48-bone rigs of both LODs, digit articulation, walk/run/sit, projected eyes, cutout hair, face atlas, continuous neck and eyelid morph")
	else:
		print("FAIL character_art_0483: ", failures)
	quit(0 if failures.is_empty() else 1)
