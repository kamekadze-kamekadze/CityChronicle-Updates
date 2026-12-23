extends RefCounted
## Original Blender-authored GLBs, all dimensions metres. +Z is frontage.
## These assets never touch world saves or alter persistent property geometry.

const ASSETS := "res://benchmark/architecture483_assets/"
const PRIOR_TEXTURES := "res://benchmark/architecture482_assets/"
const LEGACY_MAPS := "res://benchmark/architecture_assets/"
const Legacy := preload("res://benchmark/architecture_481.gd")
const TEXTURED := {
	"brick": "brick", "cream": "plaster", "plaster": "plaster", "concrete": "stone",
	"wood": "oak", "oak": "oak", "oak_dark": "oak", "stone": "stone", "tile": "stone",
	"asphalt": "asphalt", "boucle": "boucle", "terrazzo": "terrazzo", "olivecloth": "boucle", "satin": "boucle", "quilt": "boucle", "ribbed": "boucle", "knit": "boucle", "sateen": "boucle",
}
const DETAIL_SIZES := {"brick": 2048, "oak": 2048, "stone": 2048, "plaster": 1024, "asphalt": 1024, "boucle": 1024, "terrazzo": 1024}
const REUSABLE := ["brick", "cream", "plaster", "concrete", "wood", "oak", "oak_dark", "stone", "tile", "asphalt", "lightglass", "boucle", "terrazzo", "olivecloth", "satin", "quilt", "ribbed", "knit", "sateen", "warm"]

static func build_house() -> Node3D:
	var n := _instantiate("house")
	_label(n, "17", Vector3(-1.77, 2.622, 3.526), 34, 0.005, Color("1f3535"))
	var lamps := _group(n, "LocalLamps")
	_omni(lamps, "EntryLeft", Vector3(-2.18, 1.99, 3.77), 3.65, 0.96)
	_omni(lamps, "EntryRight", Vector3(1.02, 1.99, 3.77), 3.65, 0.96)
	return n

static func build_cafe() -> Node3D:
	var n := _instantiate("cafe")
	_label(n, "Л И П А  ·  К О Ф Е", Vector3(0.0, 3.24, 4.399), 63, 0.005, Color("233539"))
	_label(n, "СВЕЖАЯ ОБЖАРКА", Vector3(-1.2, 2.95, -3.997), 49, 0.0045, Color("542c1e"))
	var lamps := _group(n, "LocalLamps")
	for x in [-3.58, -1.73, 0.02, 1.83, 3.62]:
		_omni(lamps, "CafePendant", Vector3(x, 2.24, 1.3), 4.85, 0.8)
	for x in [-4.82, 4.78]:
		_omni(lamps, "CafeSconce", Vector3(x, 2.63, 4.52), 3.4, 0.76)
	return n

static func build_apartment() -> Node3D:
	var n := _instantiate("apartment")
	set_apartment_view(n, false)
	var lamps := _group(n, "LocalLamps")
	_omni(lamps, "StandingLamp", Vector3(-5.37, 1.313, 0.18), 4.8, 1.62)
	_omni(lamps, "BathroomCeiling", Vector3(4.65, 2.29, -2.35), 4.0, 1.20)
	_omni(lamps, "KitchenPendant", Vector3(0.84, 1.865, -0.96), 3.4, 0.78)
	_omni(lamps, "LeftBedLamp", Vector3(-5.68, 1.02, -3.63), 2.85, 0.73)
	_omni(lamps, "KitchenStrip", Vector3(0.15, 1.76, -4.16), 1.45, 0.55)
	_omni(lamps, "VanityLight", Vector3(3.14, 2.105, -2.12), 1.77, 0.51)
	_omni(lamps, "LivingRoomCeiling", Vector3(-3.5, 2.55, 2.57), 3.85, 0.62)
	_omni(lamps, "RightBedLamp", Vector3(-2.84, 1.02, -3.63), 2.85, 0.69)
	for x in [0.26, 1.42]:
		_omni(lamps, "KitchenPendant", Vector3(x, 1.865, -0.96), 2.95, 0.43)
	var daylight := _group(n, "Daylight")
	_window(daylight, "BedroomWindow", Vector3(-4.35, 2.32, -4.22), Vector3(-3.0, 0.42, -0.15))
	_window(daylight, "KitchenWindow", Vector3(0.38, 2.32, -4.22), Vector3(1.6, 0.30, 0.4))
	return n

static func build_street() -> Node3D:
	var n := _instantiate("street")
	var lamps := _group(n, "LocalLamps")
	for p in [Vector3(-11.65, 3.2, 1.03), Vector3(10.37, 3.2, 1.03),
			Vector3(-14.75, 3.2, 10.33), Vector3(15.35, 3.2, 10.48)]:
		_omni(lamps, "StreetLantern", p, 7.25, 1.05)
	_label(n, "ОСТАНОВКА  ·  07", Vector3(7.24, 2.57, 11.7), 35, 0.0037, Color("eef1dc"))
	return n

static func build_residential(floors: int) -> Node3D:
	if floors not in [2, 3]: return null
	var path := "res://assets/city_original_049/residential_%d.glb" % floors
	if not ResourceLoader.exists(path): return null
	var n := _instantiate("residential_%d" % floors, path)
	if n.get_child_count() == 0:
		n.free()
		return null
	var lamps := _group(n,"LocalLamps")
	for side in [-1,1]:
		for x in [-2.18,1.02]:
			_omni(lamps,"EntryLight",Vector3(x,1.99,side*3.77),3.65,.96)
	return n

static func _instantiate(id: String, path: String = "", texture_tier: int = 2, requested_size: int = 0) -> Node3D:
	# The four architectural scenes are loaded only after entering the lab.
	var packed := load(ASSETS + id + ".glb" if path.is_empty() else path) as PackedScene
	if packed == null:
		push_error("Missing benchmark architecture asset: " + id)
		return Node3D.new()
	var stage := packed.instantiate() as Node3D
	stage.set_meta("architecture_482", id)
	var emitter_surfaces: Array[StandardMaterial3D] = []
	for child in stage.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		if str(mesh_node.name).begins_with("Detail"):
			mesh_node.set_meta("lod_detail", 2 if str(mesh_node.name).begins_with("DetailFine") else 1)
		var mesh := mesh_node.mesh
		if not mesh: continue
		for i in range(mesh.get_surface_count()):
			var base := mesh.surface_get_material(i) as StandardMaterial3D
			if base == null or not REUSABLE.has(base.resource_name): continue
			var own := base.duplicate() as StandardMaterial3D
			mesh_node.set_surface_override_material(i, own)
			own.set_meta("initial_color", own.albedo_color)
			if own.resource_name == "warm": emitter_surfaces.append(own)
	stage.set_meta("fixture_materials", emitter_surfaces)
	set_material_quality(stage, texture_tier, requested_size)
	return stage

static func set_material_quality(stage: Node3D, tier: int, requested_size: int = 0):
	# Only the benchmark's cloned materials change. Absent higher spatial
	# frequencies are never labelled as 4096 by this library.
	for child in stage.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null: continue
		for i in range(mi.mesh.get_surface_count()):
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m == null or not TEXTURED.has(m.resource_name): continue
			configure_material_quality(m,tier,requested_size)

# GameOptimizer static load-in-loop finding. Scope references to one
# complete synchronous quality pass, never retain old high-resolution maps
# after a different profile is chosen.
static var optimizer_quality_cache:Dictionary={}
static var optimizer_quality_depth:=0
static var optimizer_quality_enabled:=false
static var optimizer_quality_requests:=0
static var optimizer_quality_loads:=0
static var optimizer_quality_start:=0
static func begin_optimizer_quality_batch()->void:
	if optimizer_quality_depth==0:
		optimizer_quality_cache.clear()
		optimizer_quality_enabled="--optimizer-quality-cache-049" in OS.get_cmdline_user_args()
		optimizer_quality_requests=0
		optimizer_quality_loads=0
		optimizer_quality_start=Time.get_ticks_usec()
	optimizer_quality_depth+=1

static func end_optimizer_quality_batch()->Dictionary:
	optimizer_quality_depth=maxi(0,optimizer_quality_depth-1)
	if optimizer_quality_depth>0:return {}
	var result:Dictionary={"requests":optimizer_quality_requests,"loads":optimizer_quality_loads,"unique":optimizer_quality_cache.size(),"elapsed_us":Time.get_ticks_usec()-optimizer_quality_start,"enabled":optimizer_quality_enabled}
	optimizer_quality_cache.clear()
	result.released=optimizer_quality_cache.is_empty()
	return result

static func optimizer_quality_map(path:String)->Texture2D:
	if optimizer_quality_depth<=0:return load(path) as Texture2D
	optimizer_quality_requests+=1
	if optimizer_quality_enabled and optimizer_quality_cache.has(path):
		return optimizer_quality_cache[path] as Texture2D
	var result:=load(path) as Texture2D
	optimizer_quality_loads+=1
	if optimizer_quality_enabled:optimizer_quality_cache[path]=result
	return result

static func configure_material_quality(m:StandardMaterial3D,tier:int,requested_size:int=0):
	if m==null or not TEXTURED.has(m.resource_name):return
	# Sharing is limited to immutable world architecture. Re-applying the
	# identical profile to the same material cannot change the result.
	if m.get_meta("optimizer_shared_static_049",false):
		var signature:Vector2i=Vector2i(tier,requested_size)
		if m.get_meta("optimizer_quality_key_049",Vector2i(-1,-1))==signature:return
		m.set_meta("optimizer_quality_key_049",signature)
	var texture_id: String = TEXTURED[m.resource_name]
	var full: int = DETAIL_SIZES[texture_id]
	var directory := PRIOR_TEXTURES if texture_id in ["boucle", "terrazzo"] else LEGACY_MAPS
	var large := requested_size >= 1024 if requested_size > 0 else tier >= 3
	var dim: int = full if large else 512
	m.albedo_texture = optimizer_quality_map(directory + "%s_base_%s.jpg" % [texture_id, dim]) if tier > 0 else null
	m.normal_enabled = tier >= 2
	m.normal_scale = 0.47 if texture_id == "boucle" else (0.84 if tier < 4 else 1.0)
	m.normal_texture = optimizer_quality_map(directory + texture_id + "_normal.png") if m.normal_enabled else null
	m.roughness_texture = optimizer_quality_map(directory + texture_id + "_rough.jpg") if tier >= 3 else null
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if tier >= 4 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func set_lighting(stage: Node3D, artificial: bool, daylight_multiplier: float, shadow_budget: int = 0, lamp_budget: int = 8):
	if stage.get_meta("architecture_482", "") == "apartment":
		for material: StandardMaterial3D in stage.get_meta("fixture_materials", []):
			material.emission_enabled = artificial
	var lamps := stage.get_node_or_null("LocalLamps") as Node3D
	if is_instance_valid(lamps):
		lamps.visible = artificial
		for i in range(lamps.get_child_count()):
			var l := lamps.get_child(i) as Light3D
			l.visible = i < lamp_budget
			l.shadow_enabled = artificial and i < shadow_budget
	var window := stage.get_node_or_null("Daylight") as Node3D
	if is_instance_valid(window):
		window.visible = daylight_multiplier > 0.03
		for child in window.get_children():
			var l := child as Light3D
			l.light_energy = 1.55 * clampf(daylight_multiplier, 0.0, 1.0)

static func set_apartment_view(stage: Node3D, eye_level: bool) -> void:
	# The two partial partitions hold their fixed decor. Roof and attached
	# pendants are a separate visibility group, with lighting independent.
	if stage.has_meta("apartment_eye_level") and stage.get_meta("apartment_eye_level") == eye_level: return
	stage.set_meta("apartment_eye_level", eye_level)
	for child in stage.get_children():
		if child is Node3D and str(child.name).begins_with("CeilingCutaway"):
			child.visible = eye_level

static func set_cafe_cutaway(stage: Node3D, interior: bool):
	for child in stage.get_children():
		if child is Node3D and (str(child.name).begins_with("Roof") or str(child.name).begins_with("Canopy") or str(child.name).begins_with("FrontGlazing")):
			child.visible = not interior

static func tint_windows(stage: Node3D, night: float):
	for mi in stage.find_children("*lightglass*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var m := mi.get_surface_override_material(0) as StandardMaterial3D
		if m == null: continue
		tint_window_material(m,night)

static func tint_window_material(m:StandardMaterial3D, night:float) -> void:
	var base: Color = m.get_meta("initial_color", Color("a57f51"))
	m.albedo_color = Color("6a7776").lerp(base, clampf(night, 0.0, 1.0))
	m.emission_enabled = night > 0.055
	m.emission = Color("ffc285")
	m.emission_energy_multiplier = clampf(night, 0.0, 1.0) * 0.75

static func _label(stage: Node3D, title: String, pos: Vector3, size: int, px: float, tone: Color):
	var label := Label3D.new()
	label.text = title
	label.position = pos
	label.font_size = size
	label.pixel_size = px
	label.modulate = tone
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	stage.add_child(label)

static func _group(stage: Node3D, id: String) -> Node3D:
	var n := Node3D.new()
	n.name = id
	stage.add_child(n)
	return n

static func _omni(stage: Node3D, title: String, pos: Vector3, reach: float, intensity: float):
	var n := OmniLight3D.new()
	n.name = title
	n.position = pos
	n.light_color = Color("ffd3a2")
	n.light_energy = intensity
	n.omni_range = reach
	n.omni_attenuation = 1.35
	n.light_size = 0.17
	stage.add_child(n, true)

static func _window(stage: Node3D, title: String, pos: Vector3, target: Vector3):
	var n := SpotLight3D.new()
	n.name = title
	n.position = pos
	n.rotation = Basis.looking_at(target - pos).get_euler()
	n.light_color = Color("fff0da")
	n.light_energy = 3.3
	n.spot_range = 6.8
	n.spot_angle = 43.0
	n.spot_attenuation = 1.0
	n.light_size = 0.22
	stage.add_child(n, true)
