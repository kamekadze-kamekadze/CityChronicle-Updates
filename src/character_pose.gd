extends RefCounted
## Retarget existing interaction poses without touching actor movement or saves.
## The rig's +X arm is the visible legacy action arm (child 3), named ".L".
const ACTIONS := ["sit", "sleep", "domestic", "prop"]
const CHAINS := [["thigh.R", "shin.R", "upper_arm.R", "forearm.R", "hand.R"],
	["thigh.L", "shin.L", "upper_arm.L", "forearm.L", "hand.L"]]

# Semantic names used by existing game actions. Resolve original citizen
# names first; the approved lab 0.4.8.3 rig has a single upper torso bone
# rather than separate spine/chest. Do not rename skinned bones or Skin binds.
const LAB_ALIASES := {
	"pelvis": "Pelvis", "spine": "Spine", "chest": "Spine", "neck": "Neck", "head": "Head",
	"thigh.L": "Thigh_L", "thigh.R": "Thigh_R", "shin.L": "Shin_L", "shin.R": "Shin_R",
	"upper_arm.L": "UpperArm_L", "upper_arm.R": "UpperArm_R",
	"forearm.L": "Forearm_L", "forearm.R": "Forearm_R",
	"hand.L": "Hand_L", "hand.R": "Hand_R", "foot.L": "Foot_L", "foot.R": "Foot_R",
}
var rig: Skeleton3D
var bones: Dictionary = {}

static func bone_index(skeleton: Skeleton3D, semantic: String) -> int:
	var id := skeleton.find_bone(semantic)
	if id >= 0: return id
	if not LAB_ALIASES.has(semantic): return -1
	# The fallback is exclusive to the laboratory skeleton signature.
	if skeleton.find_bone("Pelvis") < 0 or skeleton.find_bone("Eye_L") < 0 or skeleton.find_bone("Digit_L1_0") < 0:
		return -1
	return skeleton.find_bone(LAB_ALIASES[semantic])

func bind(skeleton: Skeleton3D):
	rig = skeleton
	bones.clear()
	for name in ["pelvis", "spine", "chest", "neck", "head"]:
		bones[name] = bone_index(rig, name)
	for chain in CHAINS:
		for name in chain: bones[name] = bone_index(rig, name)

func rotation_in_rig(name: String, axis: Vector3, amount: float):
	var id: int = bones[name]
	if id < 0 or absf(amount) < 0.0001: return
	var parent := rig.get_bone_parent(id)
	var parent_basis := rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local_axis := (parent_basis.inverse() * axis).normalized()
	rig.set_bone_pose_rotation(id, Quaternion(local_axis, amount) * rig.get_bone_pose_rotation(id))

func apply(actor: Node3D, mode: String, drivers: Array[Node3D], time: float, weight: float = 1.0):
	if not is_instance_valid(rig): return
	rig.reset_bone_poses()
	var focused_action := str(actor.get_meta("character_action", ""))
	var sitter := mode == "sit" or focused_action in ["chair", "office", "toilet", "bench", "sofa", "pouf"]
	if not sitter and mode == "domestic" and drivers.size() >= 4:
		sitter = drivers[0].rotation.x < -1.0 and drivers[2].rotation.x < -1.0
	var pelvis: int = bones.pelvis
	if pelvis >= 0 and sitter:
		# Match the existing chair origin: the new rig's neutral hips are higher.
		var neutral := rig.get_bone_rest(pelvis).origin
		var offset := -0.24
		var height = actor.get_meta("character_seat_height", INF)
		if (height is float or height is int) and is_finite(float(height)):
			var parent := actor.get_parent() as Node3D
			var scale_ratio := rig.global_basis.y.length() / maxf(0.01, parent.global_basis.y.length() if parent else 1.0)
			offset = clampf(float(height) / maxf(0.01, scale_ratio) + 0.10 - neutral.y, -0.62, 0.28)
		rig.set_bone_pose_position(pelvis, neutral + Vector3.UP * (offset * weight))
	for side in range(2):
		var chain: Array = CHAINS[side]
		var thigh := -1.45 if mode == "sit" else 0.0
		var shin := 1.45 if mode == "sit" else 0.0
		var upper := -0.22 if sitter else 0.0
		var lift := 0.0
		var elbow := -0.37 if sitter else 0.0
		if mode in ["domestic", "prop"] and drivers.size() >= 4:
			var leg := drivers[side * 2]
			var shoulder := drivers[side * 2 + 1]
			thigh = leg.rotation.x
			shin = leg.get_child(1).rotation.x if leg.get_child_count() > 1 else 0.0
			upper = shoulder.rotation.x
			lift = shoulder.rotation.z
			elbow = -0.27 * minf(1.0, absf(upper))
		elif mode == "sleep":
			upper = -0.08
			elbow = -0.09
		if focused_action == "phone":
			upper = -0.46 if side == 1 else -0.35
			lift = -0.20 if side == 1 else 0.20
			elbow = -1.14 + 0.06 * sin(time * 3.3 + side)
		rotation_in_rig(chain[0], Vector3.RIGHT, thigh * weight)
		rotation_in_rig(chain[1], Vector3.RIGHT, shin * weight)
		rotation_in_rig(chain[2], Vector3.RIGHT, upper * weight)
		rotation_in_rig(chain[2], Vector3.BACK, lift * weight)
		rotation_in_rig(chain[3], Vector3.RIGHT, elbow * weight)
		var target = actor.get_meta("character_right_target" if side == 1 else "character_left_target", Vector3.INF)
		if target is Vector3 and target.is_finite():
			reach(chain, target, 1.0 if side == 1 else -1.0, weight)
	if focused_action in ["office", "pc", "study", "game", "read", "food", "snack", "phone"]:
		rotation_in_rig("head", Vector3.RIGHT, (0.13 + sin(time * 2.5) * 0.032) * weight)
	elif focused_action in ["shower", "wash", "bath"]:
		rotation_in_rig("head", Vector3.RIGHT, (-0.09 + sin(time * 1.7) * 0.06) * weight)

func reach(chain: Array, world_target: Vector3, pole_side: float, weight: float):
	var upper: int = bones[chain[2]]
	var elbow: int = bones[chain[3]]
	var hand: int = bones[chain[4]]
	if mini(upper, mini(elbow, hand)) < 0: return
	var a := rig.get_bone_global_pose(upper).origin
	var original_elbow := rig.get_bone_global_pose(elbow).origin
	var original_hand := rig.get_bone_global_pose(hand).origin
	var direction := a.direction_to(rig.to_local(world_target))
	if direction.is_zero_approx(): return
	var upper_length := original_elbow.distance_to(a)
	var fore_length := original_hand.distance_to(original_elbow)
	if minf(upper_length, fore_length) < 0.001: return
	var goal := rig.to_local(world_target)
	goal = original_hand.lerp(goal, weight)
	direction = a.direction_to(goal)
	if direction.is_zero_approx(): return
	var length := clampf(a.distance_to(goal), absf(upper_length - fore_length) + 0.005, upper_length + fore_length - 0.005)
	var pole := Vector3(pole_side * 0.47, -1.0, 0.05)
	pole = (pole - direction * pole.dot(direction)).normalized()
	if pole.is_zero_approx(): pole = direction.cross(Vector3.BACK).normalized()
	var along := (upper_length * upper_length + length * length - fore_length * fore_length) / (2.0 * length)
	var knee := a + direction * along + pole * sqrt(maxf(0.0, upper_length * upper_length - along * along))
	aim(upper, a.direction_to(original_elbow), a.direction_to(knee))
	var adjusted_elbow := rig.get_bone_global_pose(elbow).origin
	var adjusted_hand := rig.get_bone_global_pose(hand).origin
	aim(elbow, adjusted_elbow.direction_to(adjusted_hand), adjusted_elbow.direction_to(a + direction * length))

func aim(id: int, from: Vector3, towards: Vector3):
	if from.is_zero_approx() or towards.is_zero_approx(): return
	var pose := rig.get_bone_global_pose(id)
	pose.basis = Basis(Quaternion(from, towards)) * pose.basis
	rig.set_bone_global_pose(id, pose)

