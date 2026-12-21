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
static var tier := 1

static func surface(kind: String, tint: Color, texture_id := "") -> StandardMaterial3D:
	var key := "%s:%s:%s" % [kind, tint.to_html(), texture_id]
	if cached.has(key): return cached[key]
	var value := StandardMaterial3D.new()
	configure(value, kind)
	value.albedo_color = tint
	if not texture_id.is_empty():
		value.uv1_triplanar = true
		value.uv1_world_triplanar = true
		value.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		value.uv1_scale = Vector3.ONE / (2.2 if texture_id == "brick" else 3.0)
		textures[value] = _texture(texture_id)
		value.albedo_texture = textures[value] if tier > 0 else null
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
		value.albedo_texture = textures[value] if intensity > 0 else null
		value.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if intensity > 1 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func _texture(id: String) -> Texture2D:
	match id:
		"asphalt": return preload("res://assets/graphics_048/asphalt.png")
		"concrete": return preload("res://assets/graphics_048/concrete.png")
		"brick": return preload("res://assets/graphics_048/brick.png")
		"wood": return preload("res://assets/graphics_048/wood.png")
		"plaster": return preload("res://assets/graphics_048/plaster.png")
	return null
