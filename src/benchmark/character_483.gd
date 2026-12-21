extends RefCounted
## Original art and deformation fixture. Independent of CitizenVisual / world saves.
const MODEL := preload("res://benchmark/character483_assets/arianna_483.glb")
const MODEL_LOD := preload("res://benchmark/character483_assets/arianna_483_lod.glb")
const BODY_NAMES := ["Pelvis", "Spine", "Neck", "Head", "Eye_L", "Eye_R", "UpperArm_L", "UpperArm_R", "Forearm_L", "Forearm_R", "Hand_L", "Hand_R", "Thigh_L", "Thigh_R", "Shin_L", "Shin_R", "Foot_L", "Foot_R"]
const SCOPE := &"graphics_483_rig"

static func build(detail: bool = true) -> Node3D:
	var actor := Node3D.new()
	actor.name = "Arianna"
	var model := (MODEL if detail else MODEL_LOD).instantiate() as Node3D
	actor.add_child(model)
	var rig := _rig(model)
	if rig == null:
		push_error("Arianna benchmark GLB is missing its deformation rig")
		return actor
	var joints := {}
	for bone in BODY_NAMES:
		var index := rig.find_bone(bone)
		if index < 0:
			push_error("Arianna benchmark is missing bone " + bone)
			continue
		joints[bone] = [index, rig.get_bone_global_rest(index).basis.inverse(), rig.get_bone_pose_rotation(index), rig.get_bone_pose_position(index), rig.get_bone_pose_scale(index)]
	for side in ["L", "R"]:
		for digit in range(1, 6):
			for segment in range(3):
				var bone := "Digit_%s%d_%d" % [side, digit, segment]
				var index := rig.find_bone(bone)
				if index >= 0:
					joints[bone] = [index, rig.get_bone_global_rest(index).basis.inverse(), rig.get_bone_pose_rotation(index), rig.get_bone_pose_position(index), rig.get_bone_pose_scale(index)]
	var head := _find_blink_mesh(model)
	var lashes := model.find_child("Upper_lash_clumps", true, false) as MeshInstance3D
	if lashes == null: lashes = model.find_child("*lash*clumps*", true, false) as MeshInstance3D
	actor.set_meta(SCOPE, {"head": head, "lashes": lashes, "rig": rig, "joints": joints, "state": "", "age": 1.0, "last": -1.0, "offset": 0.0})
	pose(actor, 0.0, "idle")
	return actor

static func _find_blink_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.find_blend_shape_by_name(&"Blink") >= 0:
		return node
	for child in node.get_children():
		var match_node := _find_blink_mesh(child)
		if match_node != null:
			return match_node
	return null

static func _rig(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node
	for child in node.get_children():
		var match_node := _rig(child)
		if match_node != null: return match_node
	return null

static func _turn(rig: Skeleton3D, joints: Dictionary, name: String, angles: Vector3, mix: float):
	if not joints.has(name): return
	var joint: Array = joints[name]
	var inv: Basis = joint[1]
	var target: Quaternion = joint[2] * Quaternion((inv * Vector3.RIGHT).normalized(), angles.x) * Quaternion((inv * Vector3.UP).normalized(), angles.y) * Quaternion((inv * Vector3.FORWARD).normalized(), -angles.z)
	rig.set_bone_pose_rotation(joint[0], rig.get_bone_pose_rotation(joint[0]).slerp(target.normalized(), mix))

static func pose(actor: Node3D, seconds: float, mode: String):
	if not actor.has_meta(SCOPE): return
	var data: Dictionary = actor.get_meta(SCOPE)
	var rig: Skeleton3D = data.rig
	var joints: Dictionary = data.joints
	var state := mode.to_lower()
	var dt := clampf(seconds - float(data.last), 0.0, 0.25)
	if data.last < 0 or seconds < float(data.last):
		data.age = 1.0
		data.state = state
		dt = 0.25
	elif data.state != state:
		data.age = 0.0
		data.state = state
	else:
		data.age += dt
	data.last = seconds
	var mix := 1.0 if data.age > 0.25 else (1.0 - exp(-dt * 13.0))
	var is_running := state in ["run", "running", "бег"]
	var is_walking := state in ["walk", "walking", "ходьба"] or is_running
	var seated := state in ["sit", "sitting", "сидеть"]
	var turning := state in ["turn", "turning", "поворот"]
	var breathing := sin(seconds * 2.33)
	var cadence := 1.94 if is_running else 0.96
	var phase := TAU * seconds * cadence
	var stride := 0.56 if is_running else 0.36
	var rock := sin(phase) if is_walking else 0.0
	_turn(rig, joints, "Spine", Vector3(0.013 * breathing + (-0.13 if is_running else 0), 0.09 * rock, -0.029 * rock), mix)
	_turn(rig, joints, "Neck", Vector3(-0.009 * breathing, -0.035 * rock, 0.011 * sin(seconds * 1.2)), mix)
	_turn(rig, joints, "Head", Vector3(0.016 * sin(seconds * 1.05), 0.46 * sin(seconds * 1.6) if turning else 0.06 * sin(seconds * 0.71), -0.012 * rock), mix)
	var pelvic: Array = joints["Pelvis"]
	var pelvis_pos: Vector3 = pelvic[3]
	var offset := -0.39 if seated else (0.041 * absf(rock) if is_running else 0.017 * absf(rock))
	data.offset = lerpf(float(data.offset), offset, mix)
	rig.set_bone_pose_position(pelvic[0], pelvis_pos + Vector3(0, data.offset, 0))
	for side in [-1, 1]:
		var key := "L" if side == 1 else "R"
		var t := phase + (PI if side == -1 else 0.0)
		var a := sin(t) if is_walking else 0.0
		var lift := maxf(0.0, cos(t)) if is_walking else 0.0
		var thigh := -1.43 if seated else -stride * a
		var knee := 1.48 if seated else lift * (0.92 if is_running else 0.49)
		var ankle := -0.08 if seated else -thigh - knee * 0.66
		_turn(rig, joints, "Thigh_" + key, Vector3(thigh, 0, 0.02 * side if seated else 0), mix)
		_turn(rig, joints, "Shin_" + key, Vector3(knee, 0, 0), mix)
		_turn(rig, joints, "Foot_" + key, Vector3(ankle, 0, 0), mix)
		_turn(rig, joints, "UpperArm_" + key, Vector3(0.75 * stride * a if is_walking else -0.22 if seated else 0.027 * breathing, 0, side * 0.018), mix)
		_turn(rig, joints, "Forearm_" + key, Vector3(-0.85 if is_running else -0.52 if seated else -0.085 - lift * 0.21, 0, side * 0.009), mix)
		_turn(rig, joints, "Hand_" + key, Vector3(-0.03 * rock, side * 0.035, 0), mix)
		for digit in range(1, 6):
			for segment in range(3):
				var flex := 0.07 + 0.023 * float(segment) + 0.02 * float(digit) + 0.02 * breathing
				if is_running: flex *= 1.7
				elif seated: flex *= 1.25
				if digit == 1: flex *= 0.48
				_turn(rig, joints, "Digit_%s%d_%d" % [key, digit, segment], Vector3(flex, 0.0, 0.0), mix)
		var eye: Array = joints["Eye_" + key]
		var blink_time := absf(fmod(seconds + 2.17, 4.23) - 2.115)
		var closure := 1.0 - smoothstep(0.0, 0.091, blink_time)
		_turn(rig, joints, "Eye_" + key,
			Vector3(0.045 * sin(seconds * 0.71), 0.112 * sin(seconds * 0.88), 0.0), mix)
		var rest_scale: Vector3 = eye[4]
		# LOD cannot deform eyelids after decimation. Do not squash the whole eye.
		rig.set_bone_pose_scale(eye[0], rest_scale)
		if side == 1 and is_instance_valid(data.head):
			var head: MeshInstance3D = data.head
			head.set_blend_shape_value(head.find_blend_shape_by_name(&"Blink"), closure)
			if is_instance_valid(data.lashes):
				var lashes: MeshInstance3D = data.lashes
				var slot := lashes.find_blend_shape_by_name(&"LashBlink")
				if slot >= 0: lashes.set_blend_shape_value(slot, closure)

static func rig_for_test(actor: Node3D) -> Skeleton3D:
	return _rig(actor)
