extends SceneTree
## Scene-structure probe, not a renderer benchmark. Runs headless as well as
## with a GPU; conservative frustum/AABB tests overcount rather than claim
## exact draw calls or pixels. No production save or user settings is used.
var mesh_cache: Dictionary = {}
var focus := Vector3(0,1,0)

func _initialize():
	run.call_deferred()

func group(node: Node) -> String:
	var p := node
	while p != null:
		if p.has_meta("city_art_049"): return "city_049_"+str(p.get_meta("city_art_049"))
		if str(p.name).begins_with("CityArt049Tree_"): return "city_049_tree"
		p=p.get_parent()
	return "existing"

func local_aabb(node: GeometryInstance3D) -> AABB:
	return node.get_aabb()

func mesh_stats(mesh: Mesh) -> Dictionary:
	var id := mesh.get_instance_id()
	if mesh_cache.has(id): return mesh_cache[id]
	var result := {"surfaces":mesh.get_surface_count(),"triangles":0}
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		if arrays.size() < Mesh.ARRAY_MAX: continue
		var verts = arrays[Mesh.ARRAY_VERTEX]
		var indices = arrays[Mesh.ARRAY_INDEX]
		var size: int = indices.size() if indices != null and not indices.is_empty() else verts.size() if verts != null else 0
		# All imported/procedural terrain assets in this probe are triangles,
		# except ArrayMesh surfaces whose primitive type says otherwise.
		var primitive: int = mesh.surface_get_primitive_type(i) if mesh is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
		if primitive == Mesh.PRIMITIVE_TRIANGLES: result.triangles += size/3
		elif primitive == Mesh.PRIMITIVE_TRIANGLE_STRIP: result.triangles += maxi(0,size-2)
	mesh_cache[id] = result
	return result

func in_frustum(box: AABB, planes: Array[Plane]) -> bool:
	for plane in planes:
		var positive := 0
		for i in range(8):
			if plane.is_point_over(box.get_endpoint(i)): positive+=1
		if positive==8: return false
	return true

func stats(camera: Camera3D, scene: Node, lights: Array) -> Dictionary:
	var planes := camera.get_frustum()
	# If the dummy headless projection cannot supply sane planes, do not
	# present a fabricated camera-filtered count.
	var valid_planes := planes.size()==6
	for plane in planes:
		if plane.is_point_over(focus): valid_planes=false
	var groups := {}
	var node_count := 0
	var overlap := {}
	for light in lights:
		overlap[str(light.get_path())]={"range":light.omni_range,"energy":light.light_energy,"shadow":light.shadow_enabled,"instances":0,"surfaces":0,"triangles":0}
	for node in scene.find_children("*","GeometryInstance3D",true,false):
		if not node.is_visible_in_tree(): continue
		if node is not MeshInstance3D and node is not MultiMeshInstance3D: continue
		var mesh: Mesh = node.mesh if node is MeshInstance3D else node.multimesh.mesh if node.multimesh else null
		if mesh==null: continue
		var count: int = (node.multimesh.visible_instance_count if node.multimesh.visible_instance_count >= 0 else node.multimesh.instance_count) if node is MultiMeshInstance3D else 1
		var raw := mesh_stats(mesh)
		var box: AABB = node.global_transform * local_aabb(node)
		if valid_planes and not in_frustum(box,planes): continue
		var g := group(node)
		if not groups.has(g): groups[g]={"nodes":0,"instances":0,"surfaces":0,"triangles":0,"shadow_triangles":0,"lit_surface_pairs":0}
		var row:Dictionary=groups[g]
		row.nodes+=1;row.instances+=count;row.surfaces+=int(raw.surfaces)
		row.triangles+=int(raw.triangles)*count
		if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: row.shadow_triangles+=int(raw.triangles)*count
		node_count+=1
		for light in lights:
			if (node.layers & light.light_cull_mask)==0: continue
			var point: Vector3=light.global_position
			var closest:=point.clamp(box.position,box.end)
			if closest.distance_squared_to(point)>light.omni_range*light.omni_range: continue
			var entry:Dictionary=overlap[str(light.get_path())]
			entry.instances+=count;entry.surfaces+=int(raw.surfaces);entry.triangles+=int(raw.triangles)*count
			row.lit_surface_pairs+=int(raw.surfaces)
	return {"frustum_valid":valid_planes,"geometry_nodes":node_count,"groups":groups,"omni_overlap":overlap}

func run():
	var out:=OS.get_environment("CC049_STRUCTURAL")
	if not out.is_absolute_path() or FileAccess.file_exists("user://quarter.json") or not OS.get_environment("XDG_DATA_HOME").contains("cc049-structural"):
		quit(2);return
	root.size=Vector2i(960,540)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not g.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	if not g.boot_ready: quit(3);return
	g.tutorial=false;g.open_world(false)
	if not g.running: quit(4);return
	await process_frame
	g.set_process(false)
	g.ui.hide()
	g.camera.position=Vector3(10,9,13)
	g.camera.look_at(focus)
	var result:Dictionary={"kind":"conservative structural counts; no FPS/GPU measurement","camera":str(g.camera.global_transform),"camera_fov":g.camera.fov,"viewport_size":str(root.size),"profiles":{},"npc_count":g.host_server.world.npc_047.agents.size()}
	for profile in ["medium","ultra"]:
		g.graphics_settings.choose(profile)
		var states:Dictionary={"settings":g.graphics_settings.values.duplicate()}
		for minute in [720,1320]:
			g.district.update(g,minute,"")
			await process_frame
			var lamps:Array=[]
			for light in g.district.lamps:
				if light.is_visible_in_tree() and light.light_energy>0: lamps.append(light)
			states[str(minute)]=stats(g.camera,g,lamps)
		result.profiles[profile]=states
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null: quit(5);return
	f.store_string(JSON.stringify(result,"  "))
	f.close()
	print("STRUCTURAL_PROBE ",out," NPC ",result.npc_count)
	quit(0)
