extends RefCounted
const City = preload("res://city.gd")
const Paths = preload("res://paths.gd")
var game
var rng = RandomNumberGenerator.new()
var batches = {}
# Identical geometry on every renderer. Mobile retains the original larger
# batches: measured software Vulkan draw-call tradeoff did not pass the gate.
var visual_chunk_size := 48.0 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 0.0
var sky
var water
var grain
var blocks = []
var houses = {}
var original_north_houses: Dictionary = {}
var north_tree_anchors: Array[Vector3] = []
var north_tree_legacy: Array[MultiMeshInstance3D] = []
var tower_anchors:Array[Dictionary]=[]
var tower_legacy:Array[MultiMeshInstance3D]=[]
var outer_road_legacy:Array[MultiMeshInstance3D]=[]
var retired_extra_batches:=0
var retired_extra_instances:=0

# Called once after original city modules completed their individual
# preflight/installation. Their dedicated legacy lists are hidden only
# on success, so visible fallback batches are never discarded.
func retire_verified_hidden_batches()->void:
	for batches_to_retire in [tower_legacy,north_tree_legacy,outer_road_legacy]:
		for batch in batches_to_retire.duplicate():
			if not is_instance_valid(batch) or batch.visible or batch.is_queued_for_deletion():continue
			# No collision nodes or interactive building shells: authoritative
			# road AABBs were already indexed as numeric bits by flush().
			if batch.get_parent()!=game or batch.get_child_count()!=0 or houses.has(batch) or blocks.has(batch) or original_north_houses.has(batch):continue
			if batch.multimesh==null:continue
			retired_extra_batches+=1
			retired_extra_instances+=batch.multimesh.instance_count
			batches_to_retire.erase(batch)
			batch.queue_free()

var refinement_legacy:Dictionary={}
var garden_pine_anchors:Array[Dictionary]=[]
var trail_pine_anchors:Array[Dictionary]=[]
var forest_pine_anchors:Array[Dictionary]=[]
var north_lamp_anchors:Array[Vector3]=[]
var lilac_lamp_anchors:Array[Vector3]=[]
var lilac_lamp_bulbs:Array[Node3D]=[]
var lilac_bench_anchors:Array[Vector3]=[]
var refined_surfaces:Dictionary={}
var refined_legacy:Dictionary={}
var north_planter_anchors:Array[Vector3]=[]
var south_planter_anchors:Array[Dictionary]=[]
static func refinement_requested()->bool:
	return preload("res://original_graphics_flags_049.gd").enabled("--original-landscape-refine-049")
var inspect_box = Callable()
var hills = FastNoiseLite.new()

func height(x, z):
	if absf(x) <= 42 and z >= -39 and z <= 12: return - 0.25
	if x >= -66 and x <= -27 and z >= 18 and z <= 54:
		return - 0.32 - 3 * smoothstep(0, 5, 9 - absf(z - 34))
	if x >= 27 and x <= 99 and z >= 48 and z <= 66:
		return Paths.floor_y(z, x) - 0.06
	if absf(x) <= 33 and z >= 42 and z <= 72: return - 0.4 + clampf(z - 48, 0, 8) * 0.24
	var edge = maxf(absf(x) - 30, absf(z - 6) - 20)
	var ridge = smoothstep(1, 64, edge)
	var h = 2.0 + 18 * hills.get_noise_2d(x, z) + 9 * sin(0.08 * x + 0.034 * z)
	var shore = absf(z - 34 - 2 * sin(0.05 * x))
	var river = 1 - smoothstep(3.8, 7.2, shore)
	var road = 1 - smoothstep(3, 7, absf(z - 8.8))
	var base = - 0.13 + ridge * (1 - road) * (maxf( - 0.4, h) + maxf(0, edge - 55) * 0.19) - river * 3.2
	var blend = (1 - smoothstep(99, 130, x)) * smoothstep(27, 45, x) * smoothstep(39, 48, z) * (1 - smoothstep(66, 87, z))
	return lerpf(base, Paths.floor_y(z, x) - 0.06, blend)

func add_piece(key, pos, scale3, c, angle = 0.0, visual_tag:=""):
	if not game.original_street_049.enabled():
		if key=="north_tree_trunk":key="stone"
		elif key=="north_tree_wood":key="wood"
		elif key=="named_building_old" or key=="north_lamp_old" or key=="trail_pine_stone" or key=="forest_pine_stone":key="stone"
		elif key=="trail_pine_wood" or key=="forest_pine_wood":key="wood"
		elif key=="garden_pine_stone" or key=="garden_house_stone":key="garden_stone"
		elif key=="garden_pine_wood":key="garden_wood"
	if not batches.has(key): batches[key] = []
	var t = Transform3D(Basis(Vector3.UP, angle).scaled_local(scale3), pos)
	var tag:String=visual_tag if refinement_requested() and game.original_street_049.enabled() else ""
	batches[key].append([t, Color(c),tag])

func flush():
	for key in batches:
		var shape: Mesh
		if key in ["wood", "garden_wood", "north_tree_wood","trail_pine_wood","forest_pine_wood","garden_pine_wood"]:
			var tree = CylinderMesh.new()
			tree.top_radius = 0.025
			tree.bottom_radius = 0.5
			tree.height = 1
			tree.radial_segments = 7
			shape=tree
		else: shape=BoxMesh.new()
		var entries:Array=batches[key]
		# Preserve the exact original authoritative navigation/inspection
		# ordering. Only visual batches are partitioned; no collider is cut.
		for row in entries:
			if shape is BoxMesh:
				var bounds = row[0] * shape.get_aabb()
				game.roads.block_bounds(bounds)
				if inspect_box.is_valid(): inspect_box.call(bounds)
		var mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		var chunks:Dictionary={}
		if visual_chunk_size > 0.0 and entries.size() >= 128 and not key.begins_with("house_") and not key.begins_with("garden_"):
			# Keep whole instances with their original transform and color;
			# MultiMesh AABBs now allow the engine to cull off-screen cells.
			for row in entries:
				var pos:Vector3=row[0].origin
				var tile:=Vector2i(floori(pos.x/visual_chunk_size),floori(pos.z/visual_chunk_size))
				if not chunks.has(tile): chunks[tile]=[]
				chunks[tile].append(row)
		else: chunks[Vector2i.ZERO]=entries
		var visual_chunks:Array=[]
		for chunk in chunks.values():
			var tagged:Dictionary={}
			for row in chunk:
				var tag:String=row[2]
				if not tagged.has(tag):tagged[tag]=[]
				tagged[tag].append(row)
			for tag in tagged:visual_chunks.append({"tag":tag,"rows":tagged[tag]})
		for visual_chunk in visual_chunks:
			var chunk:Array=visual_chunk.rows
			var tag:String=visual_chunk.tag
			var mesh = MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.use_colors = true
			mesh.mesh = shape
			mesh.instance_count = chunk.size()
			for i in range(mesh.instance_count):
				mesh.set_instance_transform(i, chunk[i][0])
				mesh.set_instance_color(i, chunk[i][1])
			var mi = MultiMeshInstance3D.new()
			mi.multimesh = mesh
			mi.material_override = mat
			if tag in ["north_pavement","north_road"]:
				if not refined_surfaces.has(tag):refined_surfaces[tag]=[]
				refined_surfaces[tag].append(mi)
			elif not tag.is_empty():
				if not refined_legacy.has(tag):refined_legacy[tag]=[]
				refined_legacy[tag].append(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Isolated profiler provenance, only on the static stone/wood batches.
			# Keep existing authored rows without copying or a GPU-buffer readback.
			if key in ["stone","wood"] and chunk.size()>=32 and (OS.has_feature("city_graphics_diagnostic") or "--city-graphics-candidate-049" in OS.get_cmdline_user_args()):
				mi.set_meta("cafe_lab_static_rows",chunk)
				mi.set_meta("cafe_lab_static_rid",mesh.get_instance_id())
			game.add_child(mi)
			if key.begins_with("house_"): houses[mi] = entries[0][0].origin
			if key.begins_with("garden_"): blocks.append(mi)
			if key.begins_with("north_tree_"): north_tree_legacy.append(mi)
			if key=="tower_original_old":tower_legacy.append(mi)
			if key=="road_original_old":outer_road_legacy.append(mi)
			if key=="named_building_old" or key=="north_lamp_old" or key.begins_with("trail_pine_") or key.begins_with("forest_pine_") or key.begins_with("garden_pine_") or key=="garden_house_stone":
				if not refinement_legacy.has(key):refinement_legacy[key]=[]
				refinement_legacy[key].append(mi)
	batches.clear()

func build(g):
	game = g
	rng.seed = 23087
	hills.seed = 1987
	hills.frequency = 0.024
	hills.fractal_octaves = 3
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(-53, 54):
		for ix in range(-53, 54):
			var x = ix * 3.0 + sign(ix) * maxi(0, absi(ix) - 39) * 11
			var z = iz * 3.0 + sign(iz) * maxi(0, absi(iz) - 39) * 11
			if iz == 19: z = 56.0
			var y = height(x, z)
			var tint = Color("749360").lerp(Color("385d53"), clampf(y / 10 + 0.28 * hills.get_noise_2d(z, x), 0, 1))
			if y > 15: tint = tint.lerp(Color("929996"), minf(1, (y - 15) / 9))
			if absf(z - 34 - 2 * sin(0.05 * x)) < 7: tint = Color("cdb892")
			surface.set_color(tint)
			surface.add_vertex(Vector3(x, y, z))
			if ix < 53 and iz < 53:
				var i = (iz + 53) * 107 + ix + 53
				for v in [i, i + 1, i + 107, i + 107, i + 1, i + 108]: surface.add_index(v)
	surface.generate_normals()
	var land = MeshInstance3D.new()
	land.mesh = surface.commit()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	land.material_override = mat
	g.add_child(land)
	water = g.block(g, Vector3(0, -1.18, 34), Vector3(368, 0.12, 20), "367d99")
	for i in range(175):
		var x = rng.randf_range(-86, 86)
		add_piece("stone", Vector3(x, -1.107, 34 + 2 * sin(0.05 * x) + rng.randf_range(-3, 3)), Vector3(rng.randf_range(0.45, 2.5), 0.018, 0.06), "89bfc6")
	for x in [-56, -21, 21]:
		add_piece("stone", Vector3(x, - 0.108, 35), Vector3(4.5, 0.41, 18), "9d9480")
		for s in [-1, 1]:
			add_piece("stone", Vector3(x + s * 2, 1.1, 35), Vector3(0.12, 0.15, 18), "514d49")
			for z in range(26, 45, 2):
				add_piece("stone", Vector3(x + s * 2, 0.68, z), Vector3(0.17, 1, 0.17), "504945")
				if z % 4 == 2: add_piece("stone", Vector3(x + s * 1.45, -1, z), Vector3(0.65, 2, 0.88), "8b8276")
	for side in [-1, 1]:
		var road_key: String="road_original_old" if game.original_street_049.enabled() else "stone"
		add_piece(road_key, Vector3(side * 80, - 0.05, 8.8), Vector3(100, 0.09, 4.5), "49535b")
		for x in range(20, 128, 3): add_piece(road_key, Vector3(x * side, 0.013, 8.8), Vector3(1.42, 0.02, 0.09), "f4ddaa")
	for i in range(2200):
		var x = rng.randf_range(-107, 107)
		var z = rng.randf_range(-97, 115)
		if absf(x) <= 40 and z >= -39 and z <= 12: continue
		if x >= -65 and x < -27 and z >= 18 and z <= 52: continue
		if x > 26 and x < 99 and z > 46 and z < 68: continue
		if absf(x) < 32 and z > -17 and z < 72: continue
		if absf(z - 8.8) < 4 or absf(z - 34 - 2 * sin(x * 0.05)) < 6.7 or absf(absf(x) - 21) < 3 and z > 25: continue
		var base = height(x, z)
		var h = rng.randf_range(2.4, 7)
		forest_pine_anchors.append({"position":Vector3(x,base,z),"height":h*1.075,"width":h*.6,"tint":Color(["274e44","40744e","436848","315b4d","617d41"][i%5])})
		add_piece("forest_pine_stone", Vector3(x, base + h * 0.2 - 0.45, z), Vector3(0.24, h * 0.55 + 1, 0.24), "6b4836")
		add_piece("forest_pine_wood", Vector3(x, base + h * 0.61, z), Vector3(h * 0.6, h * 0.93, h * 0.6), ["274e44", "40744e", "436848", "315b4d", "617d41"][i % 5])
	for row in range(3):
		for i in range(-8, 9):
			var x = i * 7.5
			var z = -34 - row * 8
			if row == 0 and absf(x) <= 29: continue
			tower(x, z)
	for side in [-1, 1]:
		for i in range(8):
			var z = i * 6 - 17
			if side < 0 and z > 17: continue
			if absf(z - 8.8) > 5: tower(side * 41, z)
	for i in range(-5, 6): tower(i * 8, 76 + rng.randf_range(0, 5))
	riverside()
	gallery()
	north()
	west_bank()
	trail_build()
	flush()
	var env = g.camera.environment
	sky = ProceduralSkyMaterial.new()
	sky.sky_curve = 0.2
	sky.sun_angle_max = 8
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 22
	env.fog_depth_end = 118
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.18
	env.fog_sun_scatter = 0.24
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.tonemap_white = 4.4

func tower(x, z):
	var h = rng.randi_range(3, 8)
	var tint = ["d9bc95", "b4967d", "c7b9a8", "b0785c", "c3ab8e", "8e9b9d"][rng.randi_range(0, 5)]
	var y = height(x, z)
	var key: String="stone"
	if game.original_street_049.enabled():
		key="tower_original_old"
		tower_anchors.append({"position":Vector3(x,y,z),"floors":h,"tint":Color(tint)})
	add_piece(key, Vector3(x, y + h - 2, z), Vector3(6, h * 2 + 4, 5.4), tint)
	add_piece(key, Vector3(x, y + h * 2, z), Vector3(6.2, 0.43, 5.6), "455562")
	add_piece(key, Vector3(x + 1, y + h * 2 + 0.7, z), Vector3(2, 1.5, 2), "878880")
	for level in range(h):
		for dx in [-1.85, 0, 1.85]:
			add_piece(key, Vector3(x + dx, y + 1 + 2 * level, z), Vector3(1.03, 1.22, 5.49), "3c5964" if level % 3 else "68808a")
		add_piece(key, Vector3(x, y + 1 + 2 * level, z), Vector3(6.06, 1.1, 3.6), "556e76")

# Godot 4.7.2 sky setters always queue material updates and fog setters
# forward environment updates. Compare actual current properties so a district
# update is never lost just because the input time/color happens to be unchanged.
var _fog_energy_float32 := PackedFloat32Array([0.0])
func apply_atmosphere_if_changed(material: ProceduralSkyMaterial, env: Environment, day: float, horizon: Color) -> int:
	var writes:=0
	if material.sky_horizon_color!=horizon:
		material.sky_horizon_color=horizon;writes+=1
	if material.ground_horizon_color!=horizon:
		material.ground_horizon_color=horizon;writes+=1
	var bottom:=horizon.darkened(0.08)
	if material.ground_bottom_color!=bottom:
		material.ground_bottom_color=bottom;writes+=1
	var top:=Color("111935").lerp(Color("327eae"),day)
	if material.sky_top_color!=top:
		material.sky_top_color=top;writes+=1
	if env.fog_light_color!=horizon:
		env.fog_light_color=horizon;writes+=1
	# Environment::set_fog_light_energy takes C++ float (not GDScript double).
	# Compare the same representable value, not an approximate threshold.
	_fog_energy_float32[0]=0.47+0.42*day
	if env.fog_light_energy!=_fog_energy_float32[0]:
		env.fog_light_energy=_fog_energy_float32[0];writes+=1
	return writes

func update():
	# The approved lab uses the shared sky shader and its own fog setup.
	if game.original_street_049.active: return
	var env=game.camera.environment
	var day=clampf(game.get_node("Sun").light_energy*2.3,0,1)
	apply_atmosphere_if_changed(sky,env,day,env.background_color)

func riverside():
	add_piece("stone", Vector3(0, - 0.5, 46), Vector3(58, 1.18, 4), "d9c6a9")
	add_piece("stone", Vector3(0, 1.4, 60.5), Vector3(58, 1.38, 9), "96ad70")
	var slope = BoxMesh.new()
	slope.size = Vector3(58, 0.24, sqrt(68.0))
	var ramp = MeshInstance3D.new()
	ramp.mesh = slope
	ramp.rotation.x = - atan(0.25)
	ramp.position = Vector3(0, 0.965, 52)
	var grass = StandardMaterial3D.new()
	grass.albedo_color = Color("90aa68")
	ramp.material_override = grass
	game.add_child(ramp)
	for x in [-21, 0, 21]:
		var path = game.block(game, Vector3(x, 1.09, 52), Vector3(4, 0.02, sqrt(68.0)), "cdb794")
		path.rotation.x = - atan(0.25)
		add_piece("stone", Vector3(x, 2.09, 58), Vector3(4, 0.02, 4), "dbc5a2")
	add_piece("stone", Vector3(0, 2.09, 60), Vector3(58, 0.02, 2.4), "dbc5a2")
	for x in range(-28, 29):
		if abs(abs(x) - 21) > 2:
			add_piece("stone", Vector3(x, 0.61, 44.15), Vector3(0.09, 1.1, 0.09), "365362")
			add_piece("stone", Vector3(x, 1.15, 44.15), Vector3(1.04, 0.1, 0.12), "986449")
		if x % 6 == 0:
			add_piece("stone", Vector3(x, 1.55, 44.45), Vector3(0.12, 3, 0.12), "314956")
			add_piece("stone", Vector3(x, 3.15, 44.45), Vector3(0.45, 0.58, 0.45), "ffdfa0")
			add_piece("stone", Vector3(x, 3.49, 44.45), Vector3(0.62, 0.1, 0.62), "314956")
	for side in [-1, 1]:
		for x in [5, 7, 9]:
			south_planter_anchors.append({"position":Vector3(side*x,2.09,57.5),"kind":"rect"})
			add_piece("stone", Vector3(side * x, 2.34, 57.5), Vector3(2, 0.5, 1.65), "a05b44",0.0,"south_planter")
			for i in range(9):
				add_piece("stone", Vector3(side * x + i % 3 * 0.56 - 0.56, 2.72, 57 + i / 3 * 0.48), Vector3(0.52, 0.44, 0.52), "446d43",0.0,"south_planter")
				add_piece("stone", Vector3(side * x + i % 3 * 0.56 - 0.56, 2.99, 57 + i / 3 * 0.48), Vector3(0.28, 0.18, 0.28), ["ffad58", "da5560", "ffeaca"][i % 3],0.0,"south_planter")
		for x in [12, 20]:
			south_planter_anchors.append({"position":Vector3(side*x,2.06,58),"kind":"round"})
			add_piece("stone", Vector3(side * x, 2.36, 58), Vector3(1.45, 0.6, 1.45), "a56651",0.0,"south_planter")
			add_piece("stone", Vector3(side * x, 2.9, 58), Vector3(1.3, 0.6, 1.3), "467849",0.0,"south_planter")
			add_piece("stone", Vector3(side * x, 3.24, 58), Vector3(0.98, 0.16, 0.98), "f4aa61",0.0,"south_planter")
		for x in [3, 9, 30]:
			garden_pine_anchors.append({"position":Vector3(side*x,1.60,64),"height":6.9,"width":4.0,"tint":Color("457350")})
			add_piece("garden_pine_stone", Vector3(side * x, 3.6, 64), Vector3(0.45, 4, 0.45), "764c39")
			for j in range(3):
				add_piece("garden_pine_wood", Vector3(side * x, 5 + j, 64), Vector3(4 - j, 3, 4 - j), "457350")
		for x in [6]:
			var c = ["cb7959", "4a8986", "d2a351"][int((x - 6) / 10)]
			add_piece("garden_house_stone", Vector3(side * x, 4.5, 70), Vector3(9, 7.5, 8), c)
			add_piece("garden_house_stone", Vector3(side * x, 8.34, 70), Vector3(9.6, 0.36, 8.6), "344959")
			for floor_id in range(2):
				for j in [-3, -1, 1, 3]:
					var p = Vector3(side * x + j, 3.7 + floor_id * 3, 65.94)
					add_piece("garden_house_stone", p, Vector3(1.45, 1.95, 0.18), "ffebcd")
					add_piece("garden_house_stone", p - Vector3(0, 0, 0.12), Vector3(1.18, 1.67, 0.14), "446276")
					add_piece("garden_house_stone", p - Vector3(0, 0.9, 0.32), Vector3(1.68, 0.2, 0.66), "f5d9bc")
			add_piece("garden_house_stone", Vector3(side * x, 5.08, 65.85), Vector3(9.2, 0.23, 0.46), "f7ddba")

	add_piece("stone", Vector3(16, 2.09, 57.8), Vector3(6, 0.035, 3.56), "b28057")
	for i in range(9):
		add_piece("stone", Vector3(13 + i * 0.75, 2.59, 56.2), Vector3(0.09, 1, 0.09), "3b4e55")
	add_piece("stone", Vector3(16, 3.11, 56.2), Vector3(6.1, 0.13, 0.13), "884931")

func clear_view(focus, eye):
	for house in houses:
		var pos = houses[house]
		var bounds = AABB(Vector3(pos.x - 2.95, 0, pos.z - 2.25), Vector3(5.9, pos.y * 2 + 0.5, 4.5))
		if original_north_houses.has(house):
			var model: Node3D = original_north_houses[house]
			var fit: AABB = model.get_meta("original_049_bounds")
			var next_visible:bool=not fit.intersects_segment(focus, eye)
			if model.visible!=next_visible:
				model.visible=next_visible
				game.original_street_049.residential_visibility_changed()
			house.hide()
		else: house.visible = not bounds.intersects_segment(focus, eye)
	var hide = eye.z > 62 and eye.z > focus.z and focus.y + (eye.y - focus.y) * maxf(0, 62 - focus.z) / (eye.z - focus.z) < 9
	for batch in blocks: batch.visible = not hide
	if is_instance_valid(game.original_street_049.garden_refinements):
		game.original_street_049.garden_refinements.visible=not hide

func trail_build():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(28, 96):
		for iz in range(11):
			var z = City.trail(x) + (iz - 5) * 0.25
			st.add_vertex(Vector3(x, Paths.floor_y(z, x) + 0.012, z))
			if x < 95 and iz < 10:
				var i = (x - 28) * 11 + iz
				for j in [0, 11, 1, 1, 11, 12]: st.add_index(i + j)
	st.generate_normals()
	var strip = MeshInstance3D.new()
	strip.mesh = st.commit()
	var clay = StandardMaterial3D.new()
	clay.albedo_color = Color("c29b6c")
	clay.cull_mode = BaseMaterial3D.CULL_DISABLED
	strip.material_override = clay
	game.add_child(strip)
	for x in range(32, 98, 2):
		for side in [-1, 1]:
			var z = City.trail(x) + side * rng.randf_range(6.8, 9.4)
			if side < 0 and x > 80: continue
			var y = height(x, z)
			var h = rng.randf_range(2.7, 6)
			trail_pine_anchors.append({"position":Vector3(x,y,z),"height":h*1.175,"width":2.8,"tint":Color("33745b")})
			add_piece("trail_pine_stone", Vector3(x, y + 0.48, z), Vector3(0.29, 2.6, 0.29), "75543e")
			for k in range(3):
				add_piece("trail_pine_wood", Vector3(x, y + h * (0.45 + k * 0.2), z), Vector3(2.8 - k * 0.52, h * 0.65, 2.8 - k * 0.52), ["245448", "33745b", "609151"][k])
	for x in [34, 46, 58, 70, 82, 94]:
		var z = City.trail(x) + 2.6
		var y = Paths.floor_y(z, x)
		add_piece("stone", Vector3(x, y + 0.83, z), Vector3(0.14, 1.95, 0.14), "664632")
		add_piece("stone", Vector3(x, y + 1.52, z), Vector3(1.28, 0.34, 0.19), "bd653c")
		add_piece("stone", Vector3(x + 0.36, y + 1.52, z), Vector3(0.16, 0.36, 0.22), "fff1b4")
	for x in range(87, 96):
		add_piece("stone", Vector3(x, 17.55, 56), Vector3(0.13, 1.2, 0.13), "694637")
		add_piece("stone", Vector3(x, 18.13, 56), Vector3(1.08, 0.16, 0.2), "a16a47")
	for x in [64, 68]:
		for z in [50, 52]:
			add_piece("stone", Vector3(x, 8.14, z), Vector3(0.17, 3, 0.17), "654733")
	add_piece("stone", Vector3(66, 9.62, 51), Vector3(5.3, 0.25, 3.4), "ad5438")
	add_piece("stone", Vector3(66, 7.44, 51), Vector3(4.1, 0.23, 0.76), "c08950")
	for x in [64.6, 67.4]:
		add_piece("stone", Vector3(x, 7, 51), Vector3(0.28, 0.86, 0.58), "594335")

func west_bank():
	for z in [24, 46]:
		add_piece("stone", Vector3(-45, - 0.51, z), Vector3(32, 1.2, 4), "e3c9a0")
		for x in range(-60, -28):
			add_piece("stone", Vector3(x, 0.092, z), Vector3(0.024, 0.008, 4), "b9a17f")
			if abs(x + 56) > 2:
				var edge = 25.86 if z == 24 else 44.14
				add_piece("stone", Vector3(x, 0.57, edge), Vector3(0.09, 1, 0.09), "345360")
				add_piece("stone", Vector3(x, 1.08, edge), Vector3(1.04, 0.12, 0.12), "925e42")
		for x in [-61, -60.7]:
			add_piece("stone", Vector3(x, 0.28, z), Vector3(0.32, 0.4, 4), "846048")
			add_piece("garden_wood", Vector3(x, 1.26, z), Vector3(1.3, 2.4, 3.8), "34725b")
	for x in range(-54, -40, 3):
		for z in [22.18, 25.83]:
			add_piece("stone", Vector3(x, 1.64, z), Vector3(0.36, 3.1, 0.36), "f7e2bc")
			add_piece("stone", Vector3(x, 3, z), Vector3(0.63, 0.3, 0.63), "ad6046")
		add_piece("stone", Vector3(x, 3.32, 24), Vector3(2.98, 0.26, 4.4), "bd6843")
	for i in range(32):
		for j in range(6):
			add_piece("stone", Vector3(-52 + i * 0.25, 0.103, 23.4 + j * 0.25), Vector3(0.24, 0.012, 0.24), ["287681", "fff0b8", "da6548"][abs(i % 6 - j) % 3])
	for x in range(-44, -31, 3):
		add_piece("stone", Vector3(x, 0.34, 48), Vector3(2.8, 0.6, 0.74), "ac6547")
		add_piece("stone", Vector3(x, 0.79, 48), Vector3(2.63, 0.55, 0.67), "387653")
		for i in range(10):
			add_piece("stone", Vector3(x - 1.1 + i * 0.24, 1.08, 47.8 + i % 2 * 0.29), Vector3(0.23, 0.22, 0.24), ["ee5270", "ffbab0", "fff0ca"][i % 3], i)
	for x in [-52, -47]:
		add_piece("stone", Vector3(x, - 0.89, 39), Vector3(3.8, 0.68, 1.5), "fff4d7")
		add_piece("stone", Vector3(x, - 0.61, 39), Vector3(3.86, 0.12, 1.55), "235974")
		add_piece("stone", Vector3(x, 1.53, 39), Vector3(0.09, 4.5, 0.09), "694932")
		for i in range(16):
			var w = (16 - i) * 0.105
			add_piece("stone", Vector3(x + w * 0.5, - 0.22 + i * 0.24, 39), Vector3(w, 0.25, 0.06), "ffedc7" if x == -52 else "ed8252")
	game.caption(game, Vector3(-48, 3.93, 24), "АРКАДА")
	game.caption(game, Vector3(-38, 2, 48), "РОЗАРИЙ")
	game.caption(game, Vector3(-56, 2.6, 44), "ЯХТ-КЛУБ")

func gallery():

	for i in range(5):
		var z = -15 + i * 2.22
		add_piece("stone", Vector3(-28.83, 1.53, z), Vector3(0.18, 3, 2.44), "273e4c")
		add_piece("stone", Vector3(-28.96, 1.62, z), Vector3(0.1, 2.26, 2.1), "fff2cd")
		for j in range(6):
			add_piece("stone", Vector3(-29.04, 1.57 + 0.55 * sin(j + i), z - 0.75 + j * 0.3), Vector3(0.11, 0.83, 0.29), ["db673e", "297582", "edb337", "83405b"][(j + i) % 4])
	game.caption(game, Vector3(-29.3, 3.5, -11), "ГАЛЕРЕЯ")

func north():
	add_piece("stone", Vector3(0, - 0.12, -35), Vector3(21, 0.2, 8), "77a56e")
	add_piece("stone", Vector3(0, 0.015, -31), Vector3(3, 0.1, 6), "ead5b2",0.0,"north_pavement")
	add_piece("stone", Vector3(0, 0.018, -34), Vector3(16, 0.11, 3), "e5c8a2",0.0,"north_pavement")
	for x in range(-7, 8):
		for side in [-1, 1]:
			add_piece("stone", Vector3(x, 0.078, -34 + 1.27 * side), Vector3(0.94, 0.012, 0.15), "c68f73")
	for side in [-1, 1]:
		for x in [3, 6, 9]:
			north_tree_anchors.append(Vector3(x*side,0,-37.8))
			add_piece("north_tree_trunk", Vector3(x * side, 1, -37.8), Vector3(0.24, 2, 0.24), "795443")
			for j in range(4):
				add_piece("north_tree_wood", Vector3(x * side + 0.45 * cos(j * 1.57), 1.75 + 0.2 * j, -37.8 + 0.45 * sin(j * 1.57)), Vector3(1.92, 2.25, 1.92), ["9673bc", "cca5de", "b888d7", "e1c1f0"][j])
		for x in [4.7, 7.4]:
			lilac_bench_anchors.append(Vector3(x*side,0,-36.10))
			add_piece("stone", Vector3(x * side, 0.48, -35.98), Vector3(2.1, 0.15, 0.59), "a55e46",0.0,"lilac_bench")
			add_piece("stone", Vector3(x * side, 0.82, -36.27), Vector3(2.1, 0.48, 0.11), "c58458",0.0,"lilac_bench")
			for dx in [ - 0.76, 0.76]: add_piece("stone", Vector3(x * side + dx, 0.23, -35.98), Vector3(0.09, 0.45, 0.4), "374f54",0.0,"lilac_bench")
		lilac_lamp_anchors.append(Vector3(2.55*side,0,-36))
		add_piece("stone", Vector3(2.55 * side, 1.5, -36), Vector3(0.1, 3, 0.1), "34465c",0.0,"lilac_lamp")
		var bulb = game.block(game, Vector3(2.55 * side, 3.1, -36), Vector3(0.46, 0.55, 0.46), "fff4ba", true)
		game.district.glow.append(bulb.material_override)
		lilac_lamp_bulbs.append(bulb)
	for level in range(3):
		var w = 3 - level * 0.88
		add_piece("stone", Vector3(0, 0.23 + level * 0.46, -36.8), Vector3(w, 0.46, w * 0.78), "eee2d6")
		add_piece("stone", Vector3(0, 0.47 + level * 0.46, -36.8), Vector3(w - 0.12, 0.045, w * 0.78 - 0.16), "54bfc8")
	for j in range(9):
		add_piece("stone", Vector3(0.09 * (j - 4), 1.47 + 0.33 * sin(j * 0.39), -36.8), Vector3(0.093, 0.14, 0.09), "a8e5eb")

	add_piece("stone", Vector3(0, - 0.12, -32), Vector3(64, 0.2, 10), "7ca66c")
	for side in [-1, 1]:
		var x = side * 23
		var levels = 4 if side < 0 else 2
		var hue = "c36c55" if side < 0 else "649193"
		add_piece("named_building_old", Vector3(x, levels * 1.25, -32), Vector3(9, levels * 2.5, 4.5), hue)
		add_piece("named_building_old", Vector3(x, levels * 2.5, -32), Vector3(9.6, 0.3, 4.95), "344759")
		for j in range(levels):
			for col in [-3.4, -1.8, 0, 1.8, 3.4]:
				var y = 1.35 + j * 2.5
				add_piece("named_building_old", Vector3(x + col, y, -29.68), Vector3(1.33, 1.78, 0.14), "ffe3b5")
				add_piece("named_building_old", Vector3(x + col, y, -29.59), Vector3(1.14, 1.57, 0.07), "598496" if j == 0 or int(col + j) % 2 else "ffcb7e")
				add_piece("named_building_old", Vector3(x + col, y, -29.52), Vector3(0.06, 1.6, 0.07), "f6eedc")
				if j > 0:
					add_piece("named_building_old", Vector3(x + col, y - 0.89, -29.43), Vector3(1.46, 0.13, 0.62), "efe5cf")
					add_piece("named_building_old", Vector3(x + col, y - 0.61, -29.22), Vector3(1.39, 0.41, 0.11), "3a5364")
		add_piece("named_building_old", Vector3(x, 1, -29.43), Vector3(1.46, 2, 0.16), "433342")
		for j in range(9):
			add_piece("named_building_old", Vector3(x + (j - 4) * 0.43, 2.44, -29.22), Vector3(0.43, 0.16, 1.15), "fff2cf" if j % 2 else "dd7052", 0)
		game.caption(game, Vector3(x, 3.23, -29.02), "ТИХИЙ ДВОР  •  8 КВАРТИР" if side < 0 else "ОДЕЖДА  •  НИТЬ")
		for j in range(5):
			var tx = side * (4 + j * 2.6)
			north_tree_anchors.append(Vector3(tx,0,-31))
			add_piece("north_tree_trunk", Vector3(tx, 1, -31), Vector3(0.28, 2, 0.28), "755335")
			add_piece("north_tree_wood", Vector3(tx, 2.6, -31), Vector3(2.6, 3.5, 2.6), "398264")
			north_planter_anchors.append(Vector3(tx,.025,-29.9))
			add_piece("stone", Vector3(tx, 0.27, -29.9), Vector3(1.85, 0.49, 0.54), "a85d41",0.0,"north_planter")
			for q in range(5): add_piece("stone", Vector3(tx - 0.72 + 0.36 * q, 0.6, -29.9), Vector3(0.31, 0.23, 0.34), "ffbb69" if q % 2 else "dc7589",0.0,"north_planter")

	add_piece("stone", Vector3(0, - 0.19, -20), Vector3(73, 0.18, 22), "759e73")
	add_piece("stone", Vector3(0, - 0.07, -24), Vector3(72.5, 0.13, 4.5), "49535b",0.0,"north_road")
	for z in [-28, -20, -13]:
		var w = 59 if z == -13 else 63.5
		add_piece("stone", Vector3(1.5 if z == -13 else 0, 0.018, z), Vector3(w, 0.11, 2.9), "dfceb2",0.0,"north_pavement")
	for x in [-17, 0, 17]:
		add_piece("stone", Vector3(x, 0.02, -16.5), Vector3(3.1, 0.12, 7), "e8d5b1",0.0,"north_pavement")
		for i in range(7):
			add_piece("stone", Vector3(x, 0.026, -25.9 + i * 0.63), Vector3(2.35, 0.02, 0.3), "fff9dd")
	add_piece("stone", Vector3(0, 0.02, -8.6), Vector3(3.15, 0.12, 9), "e8d5b1",0.0,"north_pavement")
	for x in range(-30, 31, 3):
		if abs(x) > 2 and abs(abs(x) - 17) > 2:
			add_piece("stone", Vector3(x, 0.015, -24), Vector3(1.37, 0.02, 0.09), "fff4c5")
	for side in [-1, 1]:
		add_piece("stone", Vector3(side * 34, - 0.07, -7.6), Vector3(4.5, 0.13, 28.5), "49535b",0.0,"north_road")
		add_piece("stone", Vector3(side * 30.35, - 0.125, -7.45), Vector3(2.8, 0.4, 27), "dac9ac",0.0,"north_pavement")
		for z in range(-20, 6, 3):
			add_piece("stone", Vector3(side * 34, 0.012, z), Vector3(0.09, 0.02, 1.4), "f4ddaa")
		for x in [5, 11, 22, 27]:
			var p = Vector3(x * side, 0, -16.5)
			var group = "house_" + str(x * side)
			var h = 6.45 if x % 2 else 6.7
			var address = preload("res://housing.gd").X.find(x * side)
			var paint = ["bd7457", "7d9993", "d89560", "8297a5", "aa6551", "b68e65", "678e85", "cc815a"][address]
			var trim = "fff1ce"
			var slate = "364e5b" if address % 2 == 0 else "844c43"
			add_piece(group, p + Vector3.UP * h * 0.5, Vector3(4.96, h, 3.7), paint)
			add_piece(group, p + Vector3.UP * h, Vector3(5.07, 0.23, 4), trim)
			add_piece(group, p + Vector3.UP * (h + 0.18), Vector3(5.1, 0.23, 4.1), slate)
			for j in range(5):
				add_piece(group, p + Vector3.UP * (h + 0.35 + 0.14 * j), Vector3(4.96 - 0.43 * j, 0.16, 3.95 - 0.52 * j), slate)
			add_piece(group, p + Vector3(1.43, h + 0.86, - 0.46), Vector3(0.49, 1.19, 0.55), paint)
			add_piece(group, p + Vector3(1.43, h + 1.43, - 0.46), Vector3(0.63, 0.16, 0.71), trim)
			for face in [-1, 1]:
				var emit = func(dx, y, d, w, hh, dd, c): add_piece(group, p + Vector3(dx, y, face * d), Vector3(w, hh, dd), c)
				emit.call(0, 1.05, 1.88, 1.34, 2.15, 0.14, trim)
				emit.call(0, 1, 1.97, 1.06, 2, 0.09, "453834")
				emit.call(0, 1.37, 2.03, 0.79, 0.89, 0.05, "769cab")
				emit.call(0.35, 0.78, 2.06, 0.08, 0.21, 0.08, "ebba63")
				emit.call(0, 2.15, 2.12, 1.75, 0.16, 0.68, slate)
				emit.call(0, 0.1, 2.13, 1.6, 0.12, 0.7, "bbad93")
				emit.call(0, 2.61, 1.88, 1.18, 0.61, 0.12, "f2e6cb")
				for y in [2.19, 4.33]: emit.call(0, y, 1.91, 4.97, 0.11, 0.14, trim)
				for s in [-1, 1]:
					emit.call(s * 2.36, h * 0.5, 1.9, 0.15, h, 0.15, trim)
					emit.call(s * 0.84, 1.7, 1.99, 0.17, 0.32, 0.19, "ffce76")
					var dx = s * 1.54
					for level in range(3):
						var y = 1.21 + 2.09 * level
						emit.call(dx, y, 1.93, 1.3, 1.5, 0.1, trim)
						emit.call(dx, y, 1.99, 1.12, 1.32, 0.06, "efbf7c" if (address + level + s) % 3 == 0 else "46687b")
						emit.call(dx, y, 2.04, 0.06, 1.33, 0.06, trim)
						emit.call(dx, y + 0.28, 2.04, 1.13, 0.06, 0.06, trim)
						if level > 0 and (level + address + s) % 2 == 0:
							emit.call(dx, y - 0.85, 2.25, 1.71, 0.12, 0.85, slate)
							emit.call(dx, y - 0.27, 2.63, 1.7, 0.07, 0.07, slate)
							for j in range(-3, 4): emit.call(dx + j * 0.26, y - 0.55, 2.63, 0.045, 0.6, 0.05, slate)
						else:
							emit.call(dx, y - 0.71, 2.06, 1.38, 0.12, 0.28, trim)
							emit.call(dx, y - 0.61, 2.12, 1.07, 0.18, 0.22, "844e36")
							for j in [-1, 0, 1]:
								emit.call(dx + j * 0.34, y - 0.45, 2.15, 0.31, 0.18, 0.21, "48805a")
								emit.call(dx + j * 0.34, y - 0.35, 2.17, 0.16, 0.1, 0.15, "fff1b1" if j == 0 else "f78d85")
		for x in range(4, 30, 5):
			for z in [-30.4, -10.5]:
				var p = Vector3(x * side, 0, z)
				north_tree_anchors.append(p)
				add_piece("north_tree_trunk", p + Vector3.UP, Vector3(0.25, 2.5, 0.25), "614432")
				add_piece("north_tree_wood", p + Vector3.UP * 2.75, Vector3(2.5, 3.8, 2.5), "e49b9c" if side == 1 and z > -12 else "438465")
		for x in [4, 14, 20, 29]:
			north_lamp_anchors.append(Vector3(side*x,0,-21.48))
			add_piece("north_lamp_old", Vector3(side * x, 1.5, -21.48), Vector3(0.12, 3, 0.12), "29424e")
			add_piece("north_lamp_old", Vector3(side * x, 3, -21.48), Vector3(0.5, 0.45, 0.5), "ffe2a1")
	for id in City.NORTH:
		var point = City.PLACES[id][1]
		game.caption(game, Vector3(point.x, 2.6, point.y - 0.5), City.PLACES[id][0].to_upper())
