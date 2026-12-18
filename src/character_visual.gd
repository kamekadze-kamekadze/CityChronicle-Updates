extends Node3D
## Holds only presentation. Never modifies the actor transform or gameplay data.
const Appearance = preload("res://character_appearance.gd")
const InteractionPose = preload("res://character_pose.gd")
const PATHS := [
	"res://assets/characters/citizen_lod0.glb",
	"res://assets/characters/citizen_lod1.glb",
	"res://assets/characters/citizen_lod2.glb",
]
const TINTS := {"CC_Skin": "skin", "CC_Hair": "hair", "CC_Top": "top", "CC_Pants": "pants", "CC_Shoes": "shoes", "CC_Eye": "eyes"}
const MATERIAL_LIMIT := 160

static var scenes: Dictionary = {}
static var tinted_materials: Dictionary = {}
static var accessory_geometry: SphereMesh
static var accessory_base: StandardMaterial3D
var look: Dictionary
var graphics
var legacy: Array[Node3D] = []
var model: Node3D
var animation: AnimationPlayer
var lod := -1
var clip := ""
var clip_remaining := 0.0
var previous := Vector3.INF
var heading := 0.0
var movement := false
var check_after := 0.0
var graphics_key := ""
var visible_before := false
var pose_variant := ""
var compatibility := true
var override_level := -1
var explicit_motion := "" # Used only by the retained, batched NPC lane renderer.
var explicit_speed := 0.0
var interaction := InteractionPose.new()
var pose_time := 0.0
var active_pose := ""

func setup(description: Dictionary, settings, fallback: Array[Node3D] = []):
	look = description
	graphics = settings
	legacy = fallback
	scale = look.get("scale", Vector3.ONE)
	name = "CharacterVisual"

static func scene_for(index: int) -> PackedScene:
	if index < 0 or index >= PATHS.size(): return null
	if not scenes.has(index):
		scenes[index] = (load(PATHS[index]) as PackedScene) if ResourceLoader.exists(PATHS[index], "PackedScene") else null
	return scenes[index] as PackedScene

static func tint(base: Material, color: Color, source_name: String) -> StandardMaterial3D:
	if not base is StandardMaterial3D: return null
	var key := "%s/%s/%s" % [base.get_instance_id(), source_name, color.to_html()]
	if not tinted_materials.has(key):
		if tinted_materials.size() >= MATERIAL_LIMIT: tinted_materials.erase(tinted_materials.keys().front())
		var result := base.duplicate() as StandardMaterial3D
		result.albedo_color = color
		tinted_materials[key] = result
	return tinted_materials[key] as StandardMaterial3D

func paint(root: Node, shadowed: bool):
	if root is GeometryInstance3D:
		root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadowed else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if root is MeshInstance3D and root.mesh:
		for i in range(root.mesh.get_surface_count()):
			var base: Material = root.mesh.surface_get_material(i)
			if not base: continue
			var key := str(base.resource_name)
			if key in TINTS:
				var variant := tint(base, look[TINTS[key]], key)
				if variant: root.set_surface_override_material(i, variant)
	for child in root.get_children(): paint(child, shadowed)

func accessory(parent: Node3D, inverse_rest: Transform3D, point: Vector3, dims: Vector3, color: Color):
	if not accessory_geometry:
		accessory_geometry = SphereMesh.new()
		accessory_geometry.radial_segments = 8
		accessory_geometry.rings = 4
		accessory_base = StandardMaterial3D.new()
		accessory_base.roughness = 0.93
	var mesh := MeshInstance3D.new()
	mesh.mesh = accessory_geometry
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = tint(accessory_base, color, "CC_Accessory")
	mesh.transform = inverse_rest * Transform3D(Basis.from_scale(dims), point)
	parent.add_child(mesh)

func bone_frame(bone_name: String) -> Array:
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty(): return []
	var skeleton := skeletons[0] as Skeleton3D
	var bone := skeleton.find_bone(bone_name)
	if bone < 0: return []
	var attachment := BoneAttachment3D.new()
	attachment.bone_idx = bone
	skeleton.add_child(attachment)
	# Positions authored in the rig's neutral GLB coordinates, then mapped
	# into the bone's local rest frame so all pieces follow the animation.
	var skeleton_from_model := model.global_transform.affine_inverse() * skeleton.global_transform
	var inverse_rest := (skeleton_from_model * skeleton.get_bone_global_rest(bone)).affine_inverse()
	return [attachment, inverse_rest]

func personalize_head():
	if look.hat == 0 and (lod == 2 or (look.hair_shape == 0 and look.face == 0)): return
	var frame := bone_frame("head")
	if frame.is_empty(): return
	var attachment: Node3D = frame[0]
	var inverse_rest: Transform3D = frame[1]
	if look.hat != 0:
		var is_cap: bool = look.hat == 1
		var is_beanie: bool = look.hat == 2
		accessory(attachment, inverse_rest, Vector3(0, 1.747, -0.023), Vector3(0.238, 0.126, 0.234), look.hat_color)
		if not is_beanie:
			accessory(attachment, inverse_rest, Vector3(0, 1.724, 0.08 if is_cap else -0.022),
				Vector3(0.231 if is_cap else 0.319, 0.028, 0.174 if is_cap else 0.31), look.hat_color.darkened(0.16))
		elif lod < 2:
			accessory(attachment, inverse_rest, Vector3(0, 1.82, -0.034), Vector3.ONE * 0.06, look.hat_color.lightened(0.22))
	elif lod < 2:
		if look.hair_shape == 1:
			for side in [-1, 1]:
				accessory(attachment, inverse_rest, Vector3(side * 0.092, 1.609, -0.035), Vector3(0.076, 0.225, 0.164), look.hair)
		elif look.hair_shape == 2:
			accessory(attachment, inverse_rest, Vector3(0, 1.75, -0.137), Vector3(0.118, 0.112, 0.106), look.hair)
	if lod < 2 and look.face != 0:
		for side in [-1, 1]:
			if look.face == 1:
				accessory(attachment, inverse_rest, Vector3(side * 0.038, 1.636, 0.094), Vector3(0.054, 0.011, 0.012), Color("34313a"))
			elif look.face == 2:
				accessory(attachment, inverse_rest, Vector3(side * 0.060, 1.591, 0.083), Vector3(0.037, 0.018, 0.012), look.skin.lerp(Color("d47c72"), 0.46))

func personalize_clothes():
	if lod == 2: return
	if look.top_shape != 0:
		var chest := bone_frame("chest")
		if not chest.is_empty():
			match look.top_shape:
				1: # Polo stitching at the placket.
					accessory(chest[0], chest[1], Vector3(0, 1.389, 0.071), Vector3(0.036, 0.09, 0.023), look.top.lightened(0.5))
				2: # Raised hood behind the collar, not a second outfit.
					accessory(chest[0], chest[1], Vector3(0, 1.388, -0.071), Vector3(0.22, 0.113, 0.109), look.top.darkened(0.19))
				3: # Jacket seam.
					accessory(chest[0], chest[1], Vector3(0, 1.172, 0.095), Vector3(0.018, 0.46, 0.041), look.top.darkened(0.42))
	if look.pants_shape == 2 and lod == 0:
		for side in [-1, 1]:
			var thigh := bone_frame("thigh.L" if side == 1 else "thigh.R")
			if not thigh.is_empty():
				accessory(thigh[0], thigh[1], Vector3(side * 0.162, 0.732, 0.011), Vector3(0.058, 0.134, 0.113), look.pants.darkened(0.16))

func _compatibility(active: bool):
	if is_instance_valid(model): model.visible = not active
	if compatibility == active: return
	compatibility = active
	for node in legacy:
		if is_instance_valid(node): node.visible = active

func refresh_now():
	if not is_inside_tree(): return
	var actor := get_parent() as Node3D
	if not actor: return
	var preview: bool = actor.get_meta("character_preview", false)
	var cam := get_viewport().get_camera_3d()
	if not actor.is_visible_in_tree() or not cam: return
	var shadows: int = graphics.values.shadows if graphics != null else 1
	var quality: String = graphics.mode if graphics != null else "medium"
	var desired := Appearance.level(quality, global_position.distance_to(cam.global_position), shadows)
	if override_level >= 0: desired = override_level
	if preview: desired = 0
	var changed := lod != desired or graphics_key != str(shadows)
	if changed:
		graphics_key = str(shadows)
		lod = desired
		if model: model.free()
		model = null
		animation = null
		active_pose = ""
		clip = ""
		var packed := scene_for(lod)
		if packed:
			var instance := packed.instantiate()
			if instance is Node3D:
				model = instance
				add_child(model)
				var players := model.find_children("*", "AnimationPlayer", true, false)
				if not players.is_empty(): animation = players[0] as AnimationPlayer
				if not animation or not animation.has_animation("idle") or model.find_children("*", "Skeleton3D", true, false).is_empty() or model.find_children("*", "MeshInstance3D", true, false).is_empty():
					model.free()
					model = null
					animation = null
				else:
					interaction.bind(model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
					paint(model, shadows > 0 and lod < 2)
					personalize_head()
					personalize_clothes()
			else: instance.free()
	_compatibility(model == null)
	if preview: _play("idle", 0.0)
	return

func _play(next: String, ratio: float = 1.0):
	if not animation: return
	if not animation.has_animation(next): next = "idle"
	if not animation.has_animation(next): return
	if next == clip and animation.is_playing():
		animation.speed_scale = ratio
		return
	clip = next
	animation.speed_scale = ratio
	animation.play(next, 0.15)
	clip_remaining = animation.get_animation(next).length
	if ratio == 0.0: animation.advance(0.0)

func set_pose_now(dt: float = 0.0) -> bool:
	if not animation or not model.visible: return false
	var actor := get_parent() as Node3D
	var requested := str(actor.get_meta("character_pose", ""))
	if not requested in InteractionPose.ACTIONS:
		if not active_pose.is_empty():
			interaction.rig.reset_bone_poses()
			active_pose = ""
			clip = ""
			pose_time = 0.0
		return false
	if requested != active_pose:
		animation.stop(true)
		active_pose = requested
		pose_time = 0.0
		clip = requested
	pose_time += dt
	interaction.apply(actor, requested, legacy, pose_time)
	return true

func _process(dt: float):
	var actor := get_parent() as Node3D
	if not actor or not is_visible_in_tree():
		if animation and animation.is_playing(): animation.pause()
		previous = Vector3.INF
		visible_before = false
		return
	var preview: bool = actor.get_meta("character_preview", false)
	if preview and visible_before: return
	check_after -= dt
	if check_after <= 0.0 or not visible_before or pose_variant != str(actor.get_meta("character_pose", "")):
		check_after = 0.24
		pose_variant = str(actor.get_meta("character_pose", ""))
		refresh_now()
	visible_before = true
	if preview: return
	var speed := 0.0 if previous == Vector3.INF else global_position.distance_to(previous) / maxf(0.0001, dt)
	var turn := absf(angle_difference(heading, actor.rotation.y))
	previous = global_position
	heading = actor.rotation.y
	if not animation or not model.visible:
		if animation and animation.is_playing(): animation.pause()
		return
	if set_pose_now(dt):
		movement = false
		return
	var talking: bool = actor.get_meta("character_talk", false)
	if explicit_motion != "":
		talking = explicit_motion == "talk"
		speed = explicit_speed if explicit_motion == "walk" else 0.0
	clip_remaining -= dt
	var moving := speed > 0.22 and speed < 9.0
	if talking: _play("talk")
	elif moving: _play("walk", clampf(speed / 1.65, 0.45, 2.25))
	elif movement: _play("stop")
	elif turn > 0.055 and clip != "stop": _play("turn")
	elif clip_remaining <= 0.0 or not clip in ["turn", "stop"]: _play("idle")
	movement = moving

func has_modern_model() -> bool:
	return is_instance_valid(model) and model.visible
