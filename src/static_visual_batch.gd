extends RefCounted
## Only called on explicitly selected scenery after legacy path indexing.
## Batch ownership stays under the same parent so visibility follows roofs/shops.
static func bake(parent: Node3D, candidates: Array, excluded: Array, cell_size := 0.0):
	var groups := {}
	for node in candidates:
		if not node is MeshInstance3D or node in excluded or node.get_child_count() != 0:
			continue
		var material = node.material_override
		if not material is StandardMaterial3D or material in excluded or not node.visible:
			continue
		if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or material.albedo_color.a < 1.0:
			continue
		if material.emission_enabled or material.albedo_texture or node.material_overlay:
			continue
		if node.visibility_range_begin or node.visibility_range_end or node.top_level:
			continue
		var geometry = shape_key(node.mesh)
		if geometry.is_empty(): continue
		var cell := Vector2i.ZERO
		if cell_size > 0:
			cell = Vector2i(floori(node.position.x / cell_size), floori(node.position.z / cell_size))
		var key = [geometry, cell, node.cast_shadow, node.layers, material.roughness, material.metallic, node.has_meta("distant_decor")]
		if not groups.has(key): groups[key] = []
		groups[key].append(node)
	for key in groups:
		var items = groups[key]
		if items.size() < 4: continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = items[0].mesh
		multi.instance_count = items.size()
		for i in range(items.size()):
			var node = items[i]
			multi.set_instance_transform(i, node.transform)
			multi.set_instance_color(i, node.material_override.albedo_color)
		var visual := MultiMeshInstance3D.new()
		visual.name = "StaticVisualBatch"
		visual.multimesh = multi
		visual.cast_shadow = key[2]
		visual.layers = key[3]
		if key[6]: visual.set_meta("distant_decor", true)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = key[4]
		mat.metallic = key[5]
		visual.material_override = mat
		parent.add_child(visual, true)
		for node in items: node.free()

static func shape_key(mesh) -> Array:
	if mesh is BoxMesh:
		return ["box", mesh.size, mesh.subdivide_width, mesh.subdivide_height, mesh.subdivide_depth]
	if mesh is CylinderMesh:
		return ["cylinder", mesh.top_radius, mesh.bottom_radius, mesh.height, mesh.radial_segments,
			mesh.rings, mesh.cap_top, mesh.cap_bottom]
	if mesh is SphereMesh:
		return ["sphere", mesh.radius, mesh.height, mesh.radial_segments, mesh.rings, mesh.is_hemisphere]
	return []
