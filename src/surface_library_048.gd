extends RefCounted
## Shared immutable finishes. A mutable finish (player paint, lit glass) is a duplicate.
const CHANNELS := {
	"asphalt": [0.94, 0.0], "concrete": [0.84, 0.0], "brick": [0.88, 0.0],
	"plaster": [0.89, 0.0], "stone": [0.79, 0.0], "wood": [0.62, 0.0],
	"metal": [0.38, 0.68], "glass": [0.23, 0.18], "plastic": [0.54, 0.0],
	"ceramic": [0.66, 0.0], "fabric": [0.95, 0.0], "leather": [0.73, 0.0],
	"soil": [0.96, 0.0], "grass": [0.91, 0.0],
}
static var cached := {}
static var detailed: Array[StandardMaterial3D] = []
static var textures := {}
static var normals := {}
static var large_paths := {}
static var roughness_maps := {}
const LAB := "res://benchmark/architecture_assets/"
const LAB2 := "res://benchmark/architecture482_assets/"
static var tier := 1

static func surface(kind: String, tint: Color, texture_id := "", authored_uv := false) -> StandardMaterial3D:
	var key := "%s:%s:%s:%s" % [kind, tint.to_html(), texture_id, authored_uv]
	if cached.has(key): return cached[key]
	var value := StandardMaterial3D.new()
	configure(value, kind)
	value.albedo_color = tint
	if not texture_id.is_empty():
		value.uv1_triplanar = not authored_uv
		value.uv1_world_triplanar = not authored_uv
		value.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		value.uv1_scale = Vector3.ONE if authored_uv else Vector3.ONE / (2.2 if texture_id == "brick" else 3.0)
		textures[value] = _texture(texture_id)
		var key_map: String = {"wood":"oak", "concrete":"stone", "fabric":"boucle"}.get(texture_id,texture_id)
		var directory: String = LAB2 if key_map == "boucle" else LAB
		var hi: int = 2048 if key_map in ["brick","oak","stone"] else 1024
		var large_path := directory + key_map + "_base_%d.jpg" % hi
		if ResourceLoader.exists(large_path): large_paths[value]=large_path
		if ResourceLoader.exists(directory + key_map + "_normal.png"):
			normals[value] = load(directory + key_map + "_normal.png")
			roughness_maps[value] = load(directory + key_map + "_rough.jpg") if ResourceLoader.exists(directory + key_map + "_rough.jpg") else null
			value.normal_enabled = tier >= 2
			value.normal_texture = normals[value]
			value.normal_scale = 0.45
			value.roughness_texture = roughness_maps[value] if tier >= 2 else null
		value.albedo_texture = load(large_paths[value]) if tier >= 3 and large_paths.has(value) else (textures[value] if tier > 0 else null)
		detailed.append(value)
	cached[key] = value
	return value

static func configure(value: StandardMaterial3D, kind: String):
	var channels: Array = CHANNELS.get(kind, CHANNELS.plaster)
	value.roughness = channels[0]
	value.metallic = channels[1]
	if kind == "metal": value.metallic_specular = 0.58
	if kind == "glass": value.metallic_specular = 0.66

static func quality(intensity: int):
	tier = intensity
	for value in detailed:
		value.albedo_texture = load(large_paths[value]) if intensity >= 3 and large_paths.has(value) else (textures[value] if intensity > 0 else null)
		value.normal_enabled = intensity >= 2 and normals.has(value)
		value.roughness_texture = roughness_maps.get(value) if intensity >= 2 else null
		value.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if intensity > 1 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func _texture(id: String) -> Texture2D:
	match id:
		"asphalt": return preload("res://assets/graphics_048/asphalt.png")
		"concrete": return preload("res://assets/graphics_048/concrete.png")
		"brick": return preload("res://assets/graphics_048/brick.png")
		"wood": return preload("res://assets/graphics_048/wood.png")
		"plaster": return preload("res://assets/graphics_048/plaster.png")
		"fabric": return preload("res://benchmark/architecture482_assets/boucle_base_512.jpg")
	return null
