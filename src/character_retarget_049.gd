extends RefCounted
## Experimental offline pose transfer for original 0.4.4 citizen and
## approved Arianna 0.4.8.3 skeletons. No meshes, skin bindings, scene paths,
## actor state, animation metadata or persistent gameplay fields changed.
## Use only after bind() succeeds; not yet a production-world switch.
const BONE_MAP := {
	"Pelvis":"pelvis", "Spine":"chest", "Neck":"neck", "Head":"head",
	"UpperArm_L":"upper_arm.L", "UpperArm_R":"upper_arm.R",
	"Forearm_L":"forearm.L", "Forearm_R":"forearm.R",
	"Hand_L":"hand.L", "Hand_R":"hand.R",
	"Thigh_L":"thigh.L","Thigh_R":"thigh.R",
	"Shin_L":"shin.L", "Shin_R":"shin.R", "Foot_L":"foot.L", "Foot_R":"foot.R"
}
var source: Skeleton3D
var target: Skeleton3D
var source_ids: PackedInt32Array
var parents: PackedInt32Array
var source_rest_inv: Array[Basis] = []
var target_global_rest: Array[Basis] = []
var local_rest: Array[Transform3D] = []
var globals: Array[Basis] = []
var source_pelvis: int = -1
var target_pelvis: int = -1
var source_pelvis_rest: Vector3

func bind(s: Skeleton3D, t: Skeleton3D) -> bool:
	source = null
	target = null
	if not is_instance_valid(s) or not is_instance_valid(t) or s == t: return false
	# This mapping assumes both authored skeletons have identity model-space
	# axes. Validate orientation/root convention before interpreting a delta.
	if not s.is_inside_tree() or not t.is_inside_tree(): return false
	if not s.global_basis.orthonormalized().is_equal_approx(t.global_basis.orthonormalized()): return false
	if not s.global_basis.get_scale().is_equal_approx(Vector3.ONE) or not t.global_basis.get_scale().is_equal_approx(Vector3.ONE): return false
	var count := t.get_bone_count()
	source_ids.resize(count); source_ids.fill(-1)
	parents.resize(count)
	source_rest_inv.resize(count)
	target_global_rest.resize(count)
	local_rest.resize(count)
	globals.resize(count)
	for i in count:
		parents[i] = t.get_bone_parent(i)
		if parents[i] >= i: return false
		target_global_rest[i] = t.get_bone_global_rest(i).basis.orthonormalized()
		local_rest[i] = t.get_bone_rest(i)
	for k in BONE_MAP:
		var ti := t.find_bone(k)
		var si := s.find_bone(BONE_MAP[k])
		if ti < 0 or si < 0: return false
		source_ids[ti] = si
		source_rest_inv[ti] = s.get_bone_global_rest(si).basis.orthonormalized().inverse()
	source_pelvis = s.find_bone("pelvis")
	target_pelvis = t.find_bone("Pelvis")
	if s.get_bone_parent(source_pelvis) != -1 or t.get_bone_parent(target_pelvis) != -1:
		return false
	source_pelvis_rest = s.get_bone_rest(source_pelvis).origin
	source = s
	target = t
	return true

func apply_pose() -> bool:
	if not is_instance_valid(source) or not is_instance_valid(target): return false
	source.force_update_all_bone_transforms()
	# Move only the root by the animation's offset from its own rest pose.
	# All other translations/scales remain the target GLB's own proportions.
	var shift := source.get_bone_pose_position(source_pelvis) - source_pelvis_rest
	target.set_bone_pose_position(target_pelvis, local_rest[target_pelvis].origin + shift)
	for i in source_ids.size():
		var parent := parents[i]
		var parent_global: Basis = globals[parent] if parent >= 0 else Basis.IDENTITY
		var si := source_ids[i]
		if si < 0:
			# Eyes & fingers stay in their existing lab pose; no invented
			# joints or source motion channels.
			globals[i] = parent_global * Basis(target.get_bone_pose_rotation(i))
			continue
		var delta := source.get_bone_global_pose(si).basis.orthonormalized() * source_rest_inv[i]
		var wanted_global := (delta * target_global_rest[i]).orthonormalized()
		var local := (parent_global.inverse() * wanted_global).orthonormalized()
		target.set_bone_pose_rotation(i, local.get_rotation_quaternion())
		globals[i] = wanted_global
	return true
