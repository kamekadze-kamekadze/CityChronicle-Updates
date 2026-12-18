extends SceneTree
## Isolated shader/mesh harness. No city, network, or user data.
const Crowd = preload("res://crowd.gd")
const Appearance = preload("res://character_appearance.gd")
var failed := 0

func check(condition: bool, message: String):
	if not condition:
		failed += 1
		print("FAIL crowd 0.4.4.2: " + message)

func _initialize():
	call_deferred("_run")

func _run():
	var viewport := SubViewport.new()
	viewport.size = Vector2i(160, 220)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var holder := Node3D.new()
	viewport.add_child(holder)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.15
	holder.add_child(camera)
	camera.position = Vector3(3.8, 0.92, 1.7)
	camera.look_at(Vector3(0, 0.92, 0))
	camera.current = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 1.0
	holder.add_child(env)
	var crowd := Crowd.new()
	crowd.init_visuals(holder)
	check(crowd.lanes.size() == 7, "original seven material batches are preserved")
	var totals := Vector4.ZERO
	var triangles := 0
	for key in crowd.lanes:
		var batch: MultiMesh = crowd.lanes[key]
		var arrays := batch.mesh.surface_get_arrays(0)
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		check(batch.instance_count == Crowd.LIMIT and batch.use_custom_data, "bounded instances carry custom gait")
		check(weights.size() == count * 4, "four limb channels on each mesh")
		check(arrays[Mesh.ARRAY_BONES] == null and arrays[Mesh.ARRAY_WEIGHTS] == null, "no per-instance skinning")
		for j in range(0, weights.size(), 4):
			var w := Vector4(weights[j], weights[j+1], weights[j+2], weights[j+3])
			check(w.x + w.y + w.z + w.w <= 1.001, "original skin weights remain bounded")
			totals += w
		triangles += batch.mesh.surface_get_array_index_len(0) / 3
	check(totals.x > 0 and totals.y > 0 and totals.z > 0 and totals.w > 0, "both legs and both arms have weights")
	check(triangles == 1400, "no extra triangles or batches for gait")
	check(not Crowd.gait_instance(0.37, 1.0).is_equal_approx(Crowd.gait_instance(1.62, 1.0)), "independent phases")
	check(Crowd.gait_instance(1.62, 0.0).b == 0, "idle amplitude is zero")
	if DisplayServer.get_name() != "headless" and failed == 0:
		var look := Appearance.decode(0, [])
		var still := await capture(viewport, crowd, look, 0.0, 0.0)
		var moving := await capture(viewport, crowd, look, PI / 2.0, 1.0)
		var idle_again := await capture(viewport, crowd, look, PI / 2.0, 0.0)
		var leg_pixels := 0
		var arm_pixels := 0
		for y in still.get_height():
			for x in still.get_width():
				if still.get_pixel(x, y).is_equal_approx(moving.get_pixel(x, y)): continue
				if y >= 125: leg_pixels += 1
				if y >= 73 and y < 111: arm_pixels += 1
		print("CROWD changed_pixels legs=", leg_pixels, " arms=", arm_pixels)
		check(leg_pixels >= 40 and arm_pixels >= 20, "rendered arm and leg geometry changes, not just metadata")
		check(still.get_data() == idle_again.get_data(), "stopped pose independent of phase")
		check((crowd.lanes.top as MultiMesh).get_instance_transform(0).origin.is_equal_approx(Vector3.ZERO), "gait leaves route and character origin untouched")
	viewport.free()
	if failed == 0: print("PASS crowd 0.4.4.2: authored arm/leg weights and independent gait; animated LOD2 remains batched")
	quit(0 if failed == 0 else 1)

func capture(viewport: SubViewport, crowd: Crowd, look: Dictionary, phase: float, pace: float) -> Image:
	crowd.lane_count = 0
	crowd.accessory_count = 0
	crowd.draw_person(Vector3.ZERO, 0.0, 0, phase, look, pace)
	crowd.finish_visuals()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()
