extends RefCounted
var lamps = []
var glow = []
var roofs = {}
var rain = CPUParticles3D.new()
var weather = "Ясно"
var rain_count := 560
var covers
var screen_mesh
var cupboard
var rug
var steam = []
var drops = []
var pot
var spoon
var vacuum
var sign_label

var clock = -1
var street_decor := []
const CityArt = preload("res://city_art_049.gd")
const SkyLight = preload("res://visual_lighting_048.gd")
const Surfaces = preload("res://surface_library_048.gd")
const StaticVisuals = preload("res://static_visual_batch.gd")

func build(g):
	var start: int = g.get_child_count()
	var b = g.block
	# Balcony rails are static; keep windows/emission and interior materials separate.
	var rails = StandardMaterial3D.new()
	rails.albedo_color = Color("40505a")
	Surfaces.configure(rails, "metal")
	b.call(g, Vector3(0, - 0.025, 8.8), Vector3(60, 0.04, 4.5), "525b64", false, Surfaces.surface("asphalt", Color("59606a"), "asphalt")).set_meta("original_049_road_base",true)
	b.call(g, Vector3(0, 0, 6.25), Vector3(45, 0.1, 0.45), "eee0c9", false, Surfaces.surface("concrete", Color("bcb4a4"), "concrete"))
	for i in range(-9, 10):
		b.call(g, Vector3(i * 2, 0, 8.8), Vector3(1.2, 0.02, 0.08), "fff6cf").set_meta("original_street_marking",true)
	for i in range(7):
		b.call(g, Vector3(2.2, 0, 7 + i * 0.58), Vector3(2, 0.025, 0.27), "f3e9cd").set_meta("original_street_marking",true)
	for x in [-10.8, -5, 5, 10.8]:
		b.call(g, Vector3(x, 1.6, 5.75), Vector3(0.13, 3.2, 0.13), "344353", true).set_meta("original_street_marking",true)
		b.call(g, Vector3(x, 3.7, 5.75), Vector3(0.7, 0.13, 0.7), "273344", true).set_meta("original_street_marking",true)
		var lantern_mesh = b.call(g, Vector3(x, 3.38, 5.75), Vector3(0.48, 0.58, 0.48), "ffdeb0", true)
		lantern_mesh.set_meta("original_street_marking",true)
		glow.append(lantern_mesh.material_override)
		var lamp = OmniLight3D.new()
		lamp.position = Vector3(x, 3.2, 5.75)
		lamp.light_color = Color("ffcb88")
		lamp.omni_range = 6
		g.add_child(lamp)
		lamps.append(lamp)
	for x in [-6, 6]:
		var roof = Node3D.new()
		g.add_child(roof)
		roofs["home" if x > 0 else "cafe"] = roof
		b.call(roof, Vector3(x, 3.02, -2), Vector3(8.35, 0.24, 6.45), "40596b" if x > 0 else "ac5141")
		if x < 0:
			var metal := Surfaces.surface("metal", Color("404d50"))
			var wood := Surfaces.surface("wood", Color("a58167"))
			# Existing cafe's upper lintel: above pedestrian/nav contact height.
			b.call(roof, Vector3(x, 2.76, 0.97), Vector3(8.1, 0.16, 0.76), "404d50", false, metal)
			for side in [-1, 1]:
				b.call(roof, Vector3(x + side * 2.7, 2.63, 1.17), Vector3(1.72, 0.08, 0.62), "a58167", false, wood)
		if x > 0:
			for level in range(1, 5):
				var y = 3.1 + level * 3 - 1.5
				b.call(roof, Vector3(x, y, -2), Vector3(8, 2.99, 6), ["68959c", "76a3a4"][level % 2], false, Surfaces.surface("plaster",Color("b3a698"),"plaster"))
				b.call(roof, Vector3(x, y + 1.49, -2), Vector3(8.28, 0.16, 6.28), "f8e8cf")
				for face in [-1, 1]:
					for dx in [-2.6, 0, 2.6]:
						var pane = b.call(roof, Vector3(x + dx, y, -2 + face * 3.04), Vector3(1.58, 1.72, 0.11), "355972")
						Surfaces.configure(pane.material_override, "glass")
						glow.append(pane.material_override)
						b.call(roof, Vector3(x + dx, y, -2 + face * 3.12), Vector3(0.08, 1.73, 0.08), "f4e4c6")
					var bx = x + (-2.6 if level % 2 else 2.6)
					b.call(roof, Vector3(bx, y - 1, -2 + face * 3.45), Vector3(2.12, 0.18, 0.94), "f6dcb8")
					b.call(roof, Vector3(bx, y - 0.25, -2 + face * 3.86), Vector3(2.1, 0.09, 0.1), "29434a", false, rails)
					for j in range(-3, 4):
						b.call(roof, Vector3(bx + j * 0.32, y - 0.63, -2 + face * 3.86), Vector3(0.055, 0.77, 0.07), "29434a", false, rails)
					b.call(roof, Vector3(bx, y - 0.42, -2 + face * 3.9), Vector3(1.13, 0.24, 0.27), "ab6554")
					b.call(roof, Vector3(bx, y - 0.23, -2 + face * 3.9), Vector3(1.18, 0.18, 0.28), "458356")
					for dz in [-1.4, 1.4]:
						b.call(roof, Vector3(x + face * 4.04, y, -2 + dz), Vector3(0.11, 1.66, 1.25), "355972")
			b.call(roof, Vector3(x, 15.33, -2), Vector3(8.4, 0.32, 6.48), "465669")
		for j in range(9):
			b.call(roof, Vector3(x - 3.8 + j * 0.95, 3.18, -2), Vector3(0.055, 0.08, 6.3), "627789" if x > 0 else "da8063")
		for side in [-1, 1]:
			b.call(roof, Vector3(x + side * 2.45, 1.45, 1), Vector3(2.9, 2.9, 0.18), "83a9a7" if x > 0 else "d97a57")
			glow.append(b.call(roof, Vector3(x + side * 2.45, 1.6, 1.12), Vector3(2, 1.5, 0.09), "91b6c8").material_override)
			b.call(roof, Vector3(x + side * 2.45, 1.6, 1.19), Vector3(0.08, 1.6, 0.1), "fff1d3")
			b.call(roof, Vector3(x + side * 2.45, 1.6, 1.19), Vector3(2.1, 0.08, 0.1), "fff1d3")
		var door = Node3D.new()
		roof.add_child(door)
		door.set_meta("door", true)
		b.call(door, Vector3(x, 1.25, 1), Vector3(1.9, 2.5, 0.12), "67483e")
		b.call(door, Vector3(x, 1.65, 1.1), Vector3(1.55, 1.27, 0.05), "9ac1ce")
		b.call(door, Vector3(x + 0.7, 0.85, 1.17), Vector3(0.11, 0.29, 0.15), "fdd180")
		for i in range(12):
			b.call(roof, Vector3(x - 3.85 + 0.7 * i, 2.75, 1.5), Vector3(0.7, 0.15, 1.15), "ffe9b8" if i % 2 else ("418b85" if x > 0 else "d65445")).rotation.x = 0.18
		g.caption(roof, Vector3(x, 3.75, 1.2), "ДОМ 7" if x > 0 else "ЛИПА")
		for side in [-1, 1]:
			for j in range(3):
				b.call(g, Vector3(x + side * (2 + j * 0.5), 0.35, 5.65), Vector3(0.6, 0.7, 0.6), "57805b", true).set_meta("original_street_marking",true)
	street_decor = g.get_children().slice(start)
	rug = b.call(g, Vector3(6, 0.099, - 0.45), Vector3(2.43, 0.012, 1.64), "457388")
	for x in [-1, 1]:
		b.call(g, Vector3(6 + x, 0.108, - 0.45), Vector3(0.07, 0.01, 1.48), "ffe5bc")
	b.call(g, Vector3(2.72, 0.55, - 0.65), Vector3(0.83, 0.94, 1.22), "cfb690")
	b.call(g, Vector3(2.72, 1.05, - 0.65), Vector3(0.88, 0.08, 1.28), "343d49")
	b.call(g, Vector3(3.15, 0.55, - 0.65), Vector3(0.05, 0.5, 0.88), "253443")
	pot = b.call(g, Vector3(2.76, 1.25, - 0.65), Vector3(0.56, 0.33, 0.56), "c85039", true)
	b.call(g, Vector3(2.76, 1.42, - 0.65), Vector3(0.49, 0.03, 0.49), "f3bd53", true)
	spoon = b.call(g, Vector3(2.9, 1.57, - 0.65), Vector3(0.047, 0.64, 0.047), "815331", true)
	spoon.set_meta("fx", true)
	spoon.hide()
	for i in range(8):
		var puff = g.rounded(g, Vector3.ZERO, Vector3(0.12, 0.13, 0.12), "f7f5e6")
		puff.set_meta("fx", true)
		puff.hide()
		steam.append(puff)
		var drop = g.rounded(g, Vector3.ZERO, Vector3(0.046, 0.17, 0.046), "70d3ea")
		drop.set_meta("fx", true)
		drop.hide()
		drops.append(drop)
	vacuum = Node3D.new()
	vacuum.set_meta("fx", true)
	g.add_child(vacuum)
	b.call(vacuum, Vector3.ZERO, Vector3(0.56, 0.15, 0.27), "259c9a")
	b.call(vacuum, Vector3(0, 0.5, - 0.26), Vector3(0.064, 1.2, 0.064), "cce0e6").rotation.x = - 0.48
	vacuum.hide()
	cupboard = Node3D.new()
	g.add_child(cupboard)
	cupboard.position = Vector3(2.47, 0.5, -3.4)
	b.call(cupboard, Vector3(0.53, 0.72, 0), Vector3(1.03, 1.37, 0.084), "b5d8dc")
	b.call(g, Vector3(3, 1.1, -4), Vector3(1.05, 2, 1.1), "dfeaea")
	b.call(g, Vector3(3, 1.46, -3.43), Vector3(1.04, 0.04, 0.06), "587487")
	b.call(g, Vector3(3.37, 0.93, -3.37), Vector3(0.07, 0.58, 0.07), "394e54")
	b.call(g, Vector3(4.26, 0.2, -4), Vector3(1.1, 0.24, 1.4), "fff8e6")
	b.call(g, Vector3(4.26, 1.3, -4.55), Vector3(1.08, 2.3, 0.14), "7ab7c8")
	b.call(g, Vector3(4.26, 2.63, -4.04), Vector3(0.53, 0.1, 0.53), "ece9cd", true)
	for side in [-1, 1]:
		var glass = b.call(g, Vector3(4.26 + side * 0.54, 1.38, -3.97), Vector3(0.035, 2.12, 1.14), "a2dfe9")
		glass.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.material_override.albedo_color = Color("90e1ec42")
		b.call(g, Vector3(4.26 + side * 0.54, 1.38, -3.4), Vector3(0.04, 2.12, 0.04), "d2eaf1")
	b.call(g, Vector3(4.26, 2.47, -4.53), Vector3(0.08, 0.38, 0.08), "c8d8dd")
	b.call(g, Vector3(4.26, 2.63, -4.28), Vector3(0.08, 0.08, 0.54), "c8d8dd")
	b.call(g, Vector3(5.17, 0.33, -4), Vector3(0.53, 0.5, 0.59), "f4f6e9", true)
	b.call(g, Vector3(5.17, 0.61, -4), Vector3(0.64, 0.13, 0.76), "e5ece9", true)
	b.call(g, Vector3(5.17, 0.68, -4), Vector3(0.43, 0.02, 0.52), "74939d", true)
	b.call(g, Vector3(5.17, 0.9, -4.45), Vector3(0.7, 1, 0.32), "fff7ea")
	b.call(g, Vector3(9.28, 0.48, -1.9), Vector3(0.6, 0.8, 1.9), "8f5c42")
	b.call(g, Vector3(9.24, 1.51, -1.9), Vector3(0.18, 1.22, 1.9), "203642")
	screen_mesh = b.call(g, Vector3(9.13, 1.51, -1.9), Vector3(0.05, 1, 1.65), "539baa")
	for x in [6.35, 7.65]:
		b.call(g, Vector3(x, 0.89, -3.56), Vector3(1.09, 0.24, 0.53), "f4ece3")
	covers = b.call(g, Vector3(7, 0.94, -2.65), Vector3(3.02, 0.12, 1.2), "c76f53")
	for x in [-8, -6.7]:
		b.call(g, Vector3(x, 1.34, -2.7), Vector3(0.25, 0.29, 0.25), "ffeddb", true).set_meta("original_street_shell","cafe")
	b.call(g, Vector3(0, 0.95, 4.35), Vector3(3, 0.52, 0.16), "ac7653").set_meta("original_street_marking",true)
	for i in range(7):
		b.call(g, Vector3(i * 0.41 - 1.23, 0.78, 4), Vector3(0.38, 0.07, 0.68), "ca8d5c").set_meta("original_street_marking",true)
	rain.position = Vector3(0, 9, 0)
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(14, 0.1, 9)
	rain.amount = 560
	rain.lifetime = 1.2
	rain.direction = Vector3(0.12, -1, 0)
	rain.initial_velocity_min = 9
	rain.initial_velocity_max = 12
	rain.spread = 3
	rain.mesh = BoxMesh.new()
	rain.mesh.size = Vector3(0.018, 0.38, 0.018)
	rain.color = Color("b4d5ed")
	rain.emitting = false
	g.add_child(rain)

func add_city_art():
	if roofs.has("home"):
		var model := CityArt.house(roofs.home)
		if model:
			for node in model.get_children():
				if node is MeshInstance3D:
					for i in node.mesh.get_surface_count():
						var mat = node.get_surface_override_material(i)
						if mat and str(mat.resource_name)=="lightglass": glow.append(mat)

func bake_scenery(g):
	StaticVisuals.bake(g, street_decor, glow, 16.0)
	street_decor.clear()
	for roof in roofs.values():
		StaticVisuals.bake(roof, roof.get_children(), glow)

func update(g, m, place):
	for k in roofs: roofs[k].visible = k != place or (g.original_street_049.active and k=="cafe")
	sign_label.visible = place == "home"
	g.cafe_label.visible = place == "cafe"
	if not g.me.is_empty():
		covers.visible = g.me.get("made", true)
		covers.material_override.albedo_color = Color(["c76f53", "428e86", "706da6", "ba8541", "50668b"][maxi(0, int(g.me.room) - 1) % 5])
	if rain.amount != maxi(1, rain_count):
		rain.amount = maxi(1, rain_count)
		clock = -1
	if clock == m:
		if g.original_street_049.active: g.original_street_049.update(g,m,place,SkyLight.sample(m,0.23).night)
		return
	clock = m
	var schedule := [0, 1, 0, 2, 1, 0, 2, 0, 0, 1, 2]
	var slot := int(m / 240)
	var state: int = schedule[posmod(slot, schedule.size())]
	var prior: int = schedule[posmod(slot - 1, schedule.size())]
	var visual_cloud := lerpf(prior, state, smoothstep(0.0, 12.0, float(posmod(m, 240))))
	weather = ["Ясно", "Облачно", "Дождь"][state]
	var quality: Dictionary = g.graphics_settings.values
	var lighting := SkyLight.sample(m, visual_cloud)
	SkyLight.exterior(g.get_node("Sun"), g.camera.environment, g.visual_backdrop, lighting, quality)
	var budget: int = [0, 2, 4][quality.lighting]
	for i in range(lamps.size()):
		var night: float = lighting.night
		lamps[i].visible = i < budget and night > 0.06
		lamps[i].light_energy = 1.8 * night
	for mat in glow:
		mat.emission_enabled = true
		mat.emission = Color("ffd4a1") * lighting.night * 0.57
	if g.original_street_049.active:
		var env:Environment = g.camera.environment
		env.background_mode=Environment.BG_COLOR
		env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
		env.fog_density=(0.0038+lighting.clouds*0.0032)*0.52
		preload("res://benchmark/lighting_482.gd").room(g.camera.environment,g.get_node("Sun"),lighting,false,false)
		g.original_street_049.update(g,m,place,lighting.night)
	rain.emitting = state == 2 and rain_count > 0
