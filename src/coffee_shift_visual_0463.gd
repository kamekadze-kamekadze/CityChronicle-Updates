extends RefCounted
## Presentation only: the host owns the shift and every sale. A non-serving
## employee never changes stock, money or the original public café staff.
const CharacterVisual = preload("res://character_visual.gd")
const Appearance = preload("res://character_appearance.gd")
const STATION := Vector3(-5.35, 0.10, -1.75)
const STYLES := [[1, 1, 1, 0, 0, 1, 0], [0, 0, 1, 1, 1, 0, 0],
	[1, 2, 2, 2, 0, 1, 0], [0, 0, 0, 0, 2, 0, 0]]
const PREP := Vector3(-5.56, 1.31, -2.47)
const SERVICE := Vector3(-5.54, 1.36, -2.10)
const CYCLE := 2.4

var actor: Node3D
var visual: CharacterVisual
var cup: MeshInstance3D
var employee := 0
var serving := false
var elapsed := 0.0

static func profile_style(id: int) -> Array:
	return STYLES[posmod(id - 1, STYLES.size())].duplicate()

func clear() -> void:
	if is_instance_valid(actor):
		actor.hide()
		actor.queue_free()
	actor = null
	visual = null
	cup = null
	employee = 0
	serving = false
	elapsed = 0

func sync(parent: Node3D, location: String, raw, graphics) -> void:
	if location != "cafe" or not raw is Dictionary:
		if employee != 0: clear()
		return
	var raw_id: Variant = raw.get("id")
	var mode: Variant = raw.get("stage")
	if not (raw_id is int or raw_id is float) or not is_finite(raw_id) or raw_id < 1 or raw_id > 4096 or raw_id != int(raw_id) or mode not in ["waiting","serving"]:
		if employee != 0: clear()
		return
	var id := int(raw_id)
	if not is_instance_valid(actor) or id != employee:
		clear()
		employee = id
		spawn(parent, raw, graphics)
	var next: bool = mode == "serving"
	if next != serving:
		serving = next
		elapsed = 0.0
		actor.set_meta("character_pose", "prop" if serving else "")
		cup.visible = serving
		if serving: tick(0.0)
		elif actor.has_meta("character_right_target"): actor.remove_meta("character_right_target")

func spawn(parent: Node3D, profile: Dictionary, graphics) -> void:
	actor = Node3D.new()
	actor.name = "CoffeeEmployee"
	actor.position = STATION
	actor.rotation.y = PI
	actor.set_meta("mobile", true)
	actor.set_meta("character_pose", "")
	var age_value: Variant = profile.get("age", 24)
	var style: Variant = profile.get("style", profile_style(employee))
	var age := clampi(int(age_value), 18, 95) if (age_value is int or age_value is float) and is_finite(age_value) else 24
	var look := Appearance.decode(profile.get("look", (employee - 1) % 3), style, Appearance.DEFAULT_PALETTE, age)
	Appearance.work_clothes(look, "barista")
	actor.scale = Appearance.body_scale(look.style)
	visual = CharacterVisual.new()
	visual.name = "CharacterVisual"
	visual.setup(look, graphics)
	actor.add_child(visual)
	var name_tag := Label3D.new()
	name_tag.text = str(profile.get("name", "Бариста")).left(32) + " • бариста"
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.position = Vector3.UP * 2.16
	name_tag.pixel_size = 0.003
	name_tag.font_size = 38
	name_tag.outline_size = 8
	name_tag.modulate = Color("f7e9d4")
	actor.add_child(name_tag)
	cup = MeshInstance3D.new()
	cup.top_level = true
	cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var geometry := CylinderMesh.new()
	geometry.radial_segments = 10
	geometry.rings = 1
	geometry.height = 0.15
	geometry.top_radius = 0.074
	geometry.bottom_radius = 0.056
	var porcelain := StandardMaterial3D.new()
	porcelain.albedo_color = Color("f0dfbc")
	porcelain.roughness = 0.68
	cup.mesh = geometry
	cup.material_override = porcelain
	cup.hide()
	actor.add_child(cup)
	parent.add_child(actor)

func tick(dt: float) -> void:
	if not serving or not is_instance_valid(actor): return
	elapsed = fposmod(elapsed + minf(dt, 0.15), CYCLE)
	var lift := smoothstep(0.0, 0.8, elapsed) * (1.0 - smoothstep(1.38, CYCLE, elapsed))
	cup.global_position = PREP.lerp(SERVICE, lift) + Vector3.UP * (0.12 * sin(lift * PI))
	actor.set_meta("character_right_target", cup.global_position + Vector3(0.075, 0.0, 0.045))
