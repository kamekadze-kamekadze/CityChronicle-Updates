extends SceneTree
## No game/world serialization here. Existing migration and multiplayer suites
## cover the actual host protocol; these checks exercise the loaded visual.
const Visual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
const Graphics = preload("res://graphics_settings.gd")
var faults := 0

func _initialize(): call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		faults += 1
		print("FAIL ", label)

func run():
	var old := [1, 2, 3, 1, 2, 1, 2, 177]
	var saved := old.duplicate()
	var look := Appearance.decode(1, old, Appearance.DEFAULT_PALETTE, 63)
	check(old == saved and look.outfit == 177 and look.hair_shape == 2, "old style and outfits stay unchanged")
	check(look.hair != Appearance.decode(1, old, Appearance.DEFAULT_PALETTE, 24).hair, "retains hair ID while displaying age effect")
	check(Appearance.decode(999, [false, 999, null, {}, [], 77, 44, 888]).style == [0, 0, 0, 0, 0, 0, 0, 0], "unknown appearance uses safe defaults")
	check(Appearance.band(Appearance.years({"age": 12, "since": 0}, 1440)) == 1, "existing age rollover changes only display band")
	check(Appearance.level("low", 3) == 1 and Appearance.level("medium", 3) == 0 and Appearance.level("high", 22) == 1 and Appearance.level("custom", 25, 0) == 2, "presets choose distinct cost tiers")

	var lens := Camera3D.new()
	root.add_child(lens)
	lens.position = Vector3(0, 1, 3)
	lens.make_current()
	var settings := Graphics.new()
	var actor := Node3D.new()
	root.add_child(actor)
	var fallback := MeshInstance3D.new()
	actor.add_child(fallback)
	fallback.mesh = BoxMesh.new()
	var visual := Visual.new()
	visual.setup(look, settings, [fallback])
	actor.add_child(visual)
	visual.set_process(false)
	for i in range(3):
		visual.override_level = i
		visual.refresh_now()
		check(visual.lod == i and visual.has_modern_model() and not fallback.visible, "Godot imports GLB and uses LOD %d" % i)
		if not visual.has_modern_model(): continue
		var colors := {}
		for mesh_instance in visual.model.find_children("*", "MeshInstance3D", true, false):
			for j in range(mesh_instance.mesh.get_surface_count()):
				var surface: Material = mesh_instance.mesh.surface_get_material(j)
				if not surface: continue
				var variant: Material = mesh_instance.get_surface_override_material(j)
				if variant is StandardMaterial3D: colors[surface.resource_name] = variant.albedo_color
		check(colors.get("CC_Top") == look.top and colors.get("CC_Skin") == look.skin, "lod %d old tint IDs control new model" % i)
		for animation in ["idle", "walk", "turn", "stop", "talk"]:
			check(visual.animation.has_animation(animation), "lod %d imports %s" % [i, animation])
		visual.explicit_motion = "walk"
		visual.explicit_speed = 3.4
		visual._process(0.016)
		check(visual.clip == "walk" and visual.animation.speed_scale > 1.0, "walk cadence follows motion speed")
		visual.explicit_motion = "idle"
		visual._process(0.016)
		check(visual.clip == "stop", "walk transitions through stop")
		visual.explicit_motion = "talk"
		visual._process(0.016)
		check(visual.clip == "talk", "existing conversation uses talk animation")
		actor.set_meta("character_pose", "sit")
		actor.set_meta("character_seat_height", 0.65)
		visual._process(0.016)
		var skeleton := visual.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var thigh := skeleton.find_bone("thigh.L")
		var shin := skeleton.find_bone("shin.L")
		var hip := skeleton.get_bone_global_pose(thigh).origin
		var knee := skeleton.get_bone_global_pose(shin).origin
		check(visual.has_modern_model() and not fallback.visible and knee.z - hip.z > 0.3, "seated pose uses a bent 0.4.4 rig")
		check(absf(skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin.y - 0.75) < 0.03, "seated pelvis follows furniture height")
		actor.remove_meta("character_seat_height")
		actor.set_meta("character_pose", "sleep")
		actor.rotation.x = -PI / 2.0
		var actor_transform := actor.transform
		visual._process(0.016)
		check(visual.clip == "sleep" and actor.transform == actor_transform and visual.has_modern_model(), "lying pose recognizes the existing world anchor")
		actor.rotation.x = 0.0
		actor.set_meta("character_pose", "prop")
		var target := skeleton.to_global(Vector3(0.25, 1.28, 0.35))
		actor.set_meta("character_right_target", target)
		visual._process(0.016)
		var hand := skeleton.find_bone("hand.L")
		check(skeleton.to_global(skeleton.get_bone_global_pose(hand).origin).distance_to(target) < 0.03, "grip reaches synthetic furniture target")
		var other_target := skeleton.to_global(Vector3(-0.25, 1.28, 0.35))
		actor.set_meta("character_left_target", other_target)
		visual._process(0.016)
		var other_hand := skeleton.find_bone("hand.R")
		check(skeleton.to_global(skeleton.get_bone_global_pose(other_hand).origin).distance_to(other_target) < 0.03, "two-handed furniture reach supports both grip targets")
		actor.set_meta("character_right_target", skeleton.to_global(Vector3(0, 2, 5)))
		visual._process(0.016)
		var shoulder := skeleton.find_bone("upper_arm.L")
		check(skeleton.get_bone_global_pose(shoulder).origin.distance_to(skeleton.get_bone_global_pose(hand).origin) < 0.50, "out-of-reach grip clamps rather than stretching")
		actor.remove_meta("character_right_target")
		actor.remove_meta("character_left_target")
		actor.set_meta("character_pose", "domestic")
		for action in ["shower", "wash", "bath", "toilet", "cook", "food", "mop", "study", "coffee", "talk"]:
			actor.set_meta("character_action", action)
			visual._process(0.016)
			check(visual.clip == "domestic" and visual.has_modern_model() and not fallback.visible, "%s keeps the new rig active" % action)
		actor.remove_meta("character_action")
		actor.remove_meta("character_pose")
		visual.explicit_motion = "walk"
		visual._process(0.016)
		check(visual.clip == "walk" and visual.active_pose.is_empty(), "clearing furniture pose resumes locomotion")

	var regular: PackedScene = Visual.scene_for(0)
	Visual.scenes[0] = null
	visual.override_level = 0
	visual.refresh_now()
	check(not visual.has_modern_model() and fallback.visible, "missing art restores the legacy visual")
	Visual.scenes[0] = regular
	actor.free()
	lens.free()
	print("PASS character assets/compatibility/animation 0.4.4" if faults == 0 else "FAILURES %d" % faults)
	quit(0 if faults == 0 else 1)
