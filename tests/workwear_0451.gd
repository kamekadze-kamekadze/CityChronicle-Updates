extends SceneTree
const Visual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
const ROLES := ["barista", "courier", "clerk", "office", "cleaner"]
var fails := 0
func _initialize():
	run.call_deferred()
func check(ok: bool, label: String):
	if not ok:
		fails += 1
		print("FAIL ",label)
func run():
	var scene := Node3D.new()
	root.add_child(scene)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.position.z = 14
	cam.current = true
	for body in [0, 1]:
		for role in ROLES:
			var actor := Node3D.new()
			scene.add_child(actor)
			var visual := Visual.new()
			actor.add_child(visual)
			var style := [body,0,0,0,body,0,0,23]
			var look := Appearance.decode(body,style)
			Appearance.work_clothes(look,role)
			visual.setup(look,null)
			for lod in [0,1,2]:
				visual.override_level = lod
				visual.refresh_now()
				check(visual.has_modern_model(), "%s lod %d: no fallback" % [role,lod])
				var mesh := visual.model.get_node_or_null("ProfessionalUniform") as MeshInstance3D
				check(mesh != null, "%s lod %d: visible garment geometry, not just recolor" % [role,lod])
				if mesh:
					var a := mesh.mesh.surface_get_arrays(0)
					check(mesh.skin != null and a[Mesh.ARRAY_BONES].size() == a[Mesh.ARRAY_VERTEX].size()*4, "skinned vertices")
					var rig := mesh.get_node(mesh.skeleton) as Skeleton3D
					check(rig != null, "bound to existing rig")
					var bound_bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
					check(bound_bones.size() > 0 and bound_bones[0] == rig.find_bone("chest"), "front garment uses authored chest weight")
					for motion in ["walk","run"]:
						visual.animation.play(motion)
						visual.animation.advance(0.0)
						rig.force_update_all_bone_transforms()
						var before = rig.get_bone_global_pose(bound_bones[0])
						visual.animation.advance(0.24)
						rig.force_update_all_bone_transforms()
						var after = rig.get_bone_global_pose(bound_bones[0])
						check(visual.animation.current_animation == motion and not before.is_equal_approx(after),"actual workwear bone changes in "+motion)
				check(look.style == Appearance.Life.safe_style(style), "wardrobe unchanged")
			actor.free()
	scene.free()
	if fails == 0: print("PASS workwear 0.4.5.1")
	quit(fails)
