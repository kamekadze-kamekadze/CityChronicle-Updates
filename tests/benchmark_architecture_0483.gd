extends SceneTree
const A = preload("res://benchmark/architecture_483.gd")
var invalid := 0
func must(check: bool, label: String) -> void:
	if not check:
		invalid += 1
		push_error(label)
func _initialize() -> void:
	for id in ["apartment","house","cafe","street"]:
		var n: Node3D = {"apartment": A.build_apartment, "house": A.build_house, "cafe": A.build_cafe, "street": A.build_street}[id].call()
		root.add_child.call_deferred(n)
		var meshes := n.find_children("*","MeshInstance3D",true,false)
		must(meshes.size() >= 15, id + " mesh groups")
		var material: StandardMaterial3D
		var tris := 0
		for mi: MeshInstance3D in meshes:
			must(mi.mesh != null, id + " no mesh")
			for surf in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(surf)
				var ii: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				tris += int(ii.size() / 3.)
				var mat := mi.get_surface_override_material(surf) as StandardMaterial3D
				if mat != null and mat.resource_name == "boucle":
					material = mat
		var lamps := n.get_node("LocalLamps") as Node3D
		A.set_lighting(n, true, 0.0, 1, 2)
		must(lamps.visible and lamps.get_child(0).visible and lamps.get_child(0).shadow_enabled, id + " first physical lamp")
		must(not lamps.get_child(1).shadow_enabled, id + " shadow budget")
		A.set_lighting(n, false, 1.0, 0, 6)
		must(not lamps.visible and not lamps.get_child(0).shadow_enabled, id + " lamp off")
		if id == "apartment":
			var ceiling := n.find_children("CeilingCutaway*", "MeshInstance3D", true, false)
			must(ceiling.size() >= 3, id + " fixture and roof assets exist")
			for mesh: MeshInstance3D in ceiling:
				must(not mesh.visible, id + " geometry hidden together in overview")
			A.set_apartment_view(n, true)
			for mesh: MeshInstance3D in ceiling:
				must(mesh.visible, id + " geometry visible together at eye level")
			A.set_apartment_view(n, false)
			for group in ["EntryWall*", "VanityWall*"]:
				must(n.find_children(group,"MeshInstance3D",true,false).size() >= 3, id + " frame and fixtures with supporting wall")
			for group in ["BedDuvet*", "SofaThrow*"]:
				var fabric := n.find_children(group,"MeshInstance3D",true,false)
				must(fabric.size() == 1, id + " one closed fabric shell, " + group)
			must(n.get_node("Daylight").visible and n.get_node("Daylight").get_child_count() == 2, id + " daylight spots")
			must(lamps.has_node("VanityLight") and lamps.has_node("KitchenStrip"), id + " named actual lights")
			var fixtures: Array = n.get_meta("fixture_materials", [])
			must(not fixtures.is_empty(), "apartment fixture material override")
			for fixture: StandardMaterial3D in fixtures:
				must(not fixture.emission_enabled, "fixture glow off")
			A.set_lighting(n, true, 0.4, 1, 6)
			for fixture: StandardMaterial3D in fixtures:
				must(fixture.emission_enabled, "fixture glow on")
			must(material != null, "bouclé override")
			if material:
				must(material.albedo_texture != null and material.albedo_texture.get_width() == 512, "bouclé default texture")
				A.set_material_quality(n, 4, 1024)
				must(material.albedo_texture != null and material.albedo_texture.get_width() == 1024, "bouclé hires texture")
				must(material.normal_enabled and material.normal_texture != null and material.roughness_texture != null, "bouclé PBR maps")
				A.set_material_quality(n, 0)
				must(material.albedo_texture == null and not material.normal_enabled, "bouclé minimal")
		print(id + " instances=" + str(meshes.size()) + " indexed-triangles=" + str(tris) + " artificial-lights=" + str(lamps.get_child_count()))
		n.queue_free()
	await process_frame
	if invalid == 0: print("PASS apartment, café, house and street geometry, materials, cutaway and fixtures")
	quit(0 if invalid == 0 else 1)
