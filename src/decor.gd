extends RefCounted
var f
var rng = RandomNumberGenerator.new()
const OriginalGarden=preload("res://original_garden_049.gd")
func b(x, y, z, w, h, d, c):
	return f.block(x, y, z, w, h, d, c)
func ball(x, y, z, w, h, d, c):
	var obj = f.game.rounded(f.stage, Vector3(x, y, z), Vector3(w, h, d), c)
	return obj
func pot(x, y, z, s):
	b(x, y + s * 0.19, z, 0.42 * s, 0.38 * s, 0.42 * s, "bc6846")
	b(x, y + s * 0.38, z, 0.49 * s, 0.1 * s, 0.49 * s, "eca678")
	for j in range(5):
		var t = j * TAU / 5
		var leaf = ball(x + 0.14 * s * cos(t), y + 0.64 * s, z + 0.14 * s * sin(t), 0.24 * s, 0.7 * s, 0.24 * s, ["397256", "548849", "83a959"][j % 3])
		leaf.rotation = Vector3(0.54 * sin(t), 0, - 0.54 * cos(t))

func garden(flat, w, d):
	f = flat
	rng.seed = 2597
	var original:RefCounted=null
	if flat.game.original_street_049.enabled():
		var candidate:=OriginalGarden.new()
		if candidate.prepare(["tree_0","tree_1","tree_2","garden_shrub","garden_flower"],flat.game.original_street_049.main_quality(flat.game.graphics_settings.values)):
			original=candidate
	b(w * 0.5, - 0.66, d * 0.5 - 4, 130, 0.35, 130, "769f58")
	for dx in [-1, 1]:
		var x = w * 0.5 + dx * (w * 0.5 + 3.7)
		garden_pave(original,x, - 0.47, d * 0.5 - 4, 1.85, 0.05, 80, "cfc4a6")
		for j in range(-12, 20):
			garden_pave(original,x, - 0.431, j * 1.35, 1.82, 0.04, 1.31, "e0d4b5")
	for j in range(-13, 18):
		garden_pave(original,j * 1.5, - 0.43, d - 1.2, 1.47, 0.08, 1.6, "d5c5a5")
	for i in range(4):
		garden_pave(original,5, - 0.41, d - 3.55 + i * 0.57, 2, 0.12, 0.53, "ddd1be")
	for i in range(70):
		var x = rng.randf_range(-12, w + 12)
		var z = rng.randf_range(-15, d + 8)
		if x > -5 and x < w + 5 and z > -8 and z < d + 1: continue
		if abs(z - d + 1.2) < 1.5 or abs(abs(x - w * 0.5) - w * 0.5 - 3.7) < 1.5: continue
		var s = rng.randf_range(0.7, 1.5)
		if original!=null:
			original.add("tree_%d"%(i%3),Vector3(x,-.485,z),Vector3.ONE*s,float(i%8)*.78)
		else:
			b(x, 0.77, z, 0.36, 2.5, 0.36, "79523c")
			for j in range(3):
				ball(x + 0.57 * cos(j * 2.09) * s, 1.8 + 0.66 * j, z + 0.59 * sin(j * 2.09) * s, 2.45 * s, 2.6 * s, 2.45 * s, ["346851", "548349", "85a64c"][j])
	for j in range(2):
		var x = -1.15 if j == 0 else w + 1.15
		for i in range(d + 1):
			if original!=null:original.add("garden_shrub",Vector3(x,-.485,-4+i),Vector3.ONE*1.14,float(i%5)*1.1)
			else:ball(x, - 0.17, -4 + i, 1.3, 1.08, 1.35, ["45774a", "528346", "709b4b"][i % 3])
			for k in range(3):
				var fx:float=x+rng.randf_range(-.38,.38)
				var fz:float=-4+i+rng.randf_range(-.35,.35)
				var hue:String=["fff2c0","f0a268","e78a8a"][(i+j)%3]
				if original!=null:original.add("garden_flower",Vector3(fx,.055,fz),Vector3.ONE*.9,float(k)*1.8,Color(hue))
				else:ball(fx,.29,fz,.19,.2,.19,hue)
	for x in range(w):
		if x in [4, 5]: continue
		if original!=null:original.add("garden_shrub",Vector3(x+.5,-.485,d-3.22),Vector3.ONE, float(x%7)*.83)
		else:ball(x + 0.5, - 0.29, d - 3.22, 1.32, 0.92, 1.18, "4b874f")
	for i in range(100):
		var x = rng.randf_range(-8, w + 8)
		var z = rng.randf_range(-10, d + 4)
		if x > 0 and x < w and z > -4 and z < d - 4: continue
		b(x, - 0.48, z, 0.24, 0.015, 0.11, "90af63")
	if original!=null:original.finish(flat.stage)

func garden_pave(original,x,y,z,w,h,d,c):
	if original!=null:original.add_paving(Vector3(x,y,z),Vector3(w,h,d),Color(c))
	else:b(x,y,z,w,h,d,c)

static func furnish(flat, k):
	var t = load("res://decor.gd").new()
	t.f = flat
	match k:
		"rug", "mat":
			var depth = 3.5 if k == "rug" else 4.5
			for j in range(3):
				t.b(0, 0.025 + 0.005 * j, 0, 3.5 - j * 0.21, 0.006, depth - j * 0.21, ["905545", "e5c294", "a55142"][j] if k == "rug" else ["487872", "efd9b4", "82a298"][j])
			for side in [-1, 1]:
				for i in range(-2, 3): t.b(i * 0.48, 0.04, side * (depth * 0.5 - 0.48), 0.19, 0.009, 0.19, "f3ca90").rotation.y = PI / 4
		"wc":
			t.b(0, 0.68, - 0.4, 0.75, 0.73, 0.22, "fafafa")
			t.b(0, 0.39, 0, 0.72, 0.78, 0.91, "f7fafa")
			t.b(0, 0.82, 0, 0.68, 0.09, 0.72, "d6e2e1")
			t.ball(0, 0.88, 0, 0.56, 0.06, 0.58, "ffffff")
			t.ball(0, 0.91, 0, 0.35, 0.04, 0.39, "85b6cb")
		"shower":
			t.b(0, 0.17, 0, 1.49, 0.34, 1.48, "eef6f7")
			t.b(0, 1.18, - 0.65, 0.12, 2, 0.12, "66808e")
			t.b(0, 2.16, - 0.4, 0.26, 0.1, 0.6, "aecbd0")
			for dx in [ - 0.68, 0.68]:
				t.b(dx, 1.19, 0, 0.05, 2.32, 1.43, "b0d4d9")
				t.b(dx, 1.2, 0.7, 0.07, 2.35, 0.07, "52808b")
			t.b(0, 2.36, 0, 1.48, 0.08, 1.45, "e3efed")
		"fridge":
			t.b(0, 1, 0, 1.19, 2, 1.16, "dcebed")
			t.b(0, 1.41, 0.59, 1.14, 0.06, 0.04, "688085")
			t.b(0.37, 1.04, 0.62, 0.06, 0.48, 0.06, "455c60")
		"stove", "sink":
			t.b(0, 0.52, 0, 1.21, 1.04, 1.12, "e9d6b4")
			t.b(0, 0.57, 0.56, 1.08, 0.82, 0.04, "d29b64")
			t.b(0, 0.8, 0.59, 0.35, 0.05, 0.05, "574331")
			if k == "stove":
				t.b(0, 1.06, 0, 1.2, 0.07, 1.05, "243c4a")
				for dx in [ - 0.27, 0.27]:
					for dz in [ - 0.2, 0.2]: t.b(dx, 1.11, dz, 0.27, 0.03, 0.21, "72808b")
			else:
				t.b(0, 1.06, 0.06, 0.96, 0.05, 0.68, "70919e")
				t.b(0, 1.24, - 0.4, 0.08, 0.42, 0.08, "526572")
				t.b(0, 1.44, - 0.23, 0.08, 0.07, 0.38, "526572")
				t.pot(0.41, 1.06, - 0.39, 0.47)
		"bed":
			t.b(0, 0.33, 0, 2.91, 0.46, 2.68, "694536")
			t.b(0, 0.62, 0, 2.84, 0.29, 2.63, "fff0d7")
			t.b(0, 0.8, -1.28, 2.98, 1.54, 0.17, "72483a")
			for x in [ - 0.68, 0.68]:
				t.b(x, 1, -1.16, 1.29, 0.92, 0.15, "b28b68")
				t.ball(x, 0.87, - 0.82, 1.23, 0.34, 0.71, "fff6e3")
				t.ball(x, 0.97, - 0.55, 0.69, 0.37, 0.43, "e0aa68")
			t.b(0, 0.8, 0.45, 2.96, 0.24, 1.8, "43707c")
			t.b(0, 0.95, - 0.3, 2.96, 0.12, 0.31, "fae3bd")
			t.b(0, 0.95, 0.9, 2.98, 0.08, 0.61, "d17b58")
			for z in [0.69, 1.08]: t.b(0, 1, z, 2.98, 0.022, 0.04, "fdcf93")
		"sofa":
			t.b(0, 0.29, 0, 3.24, 0.46, 1.37, "924330")
			for x in [ - 0.91, 0, 0.91]:
				t.b(x, 0.62, 0.09, 0.89, 0.27, 1.05, "d48952")
				t.b(x, 1, - 0.52, 0.89, 0.98, 0.29, "d57945").rotation.x = - 0.13
			for sign in [-1, 1]:
				t.b(sign * 1.5, 0.7, 0, 0.29, 0.68, 1.42, "c0643e")
				t.b(sign * 1.12, 1, - 0.14, 0.52, 0.55, 0.24, "f8d79d" if sign == 1 else "457977").rotation.z = 0.22 * sign
		"desk":
			for x in [-1.16, 1.16]:
				t.b(x, 0.51, 0, 0.69, 1, 1, "594332")
				for y in [0.25, 0.56, 0.87]: t.b(x, y, 0.51, 0.62, 0.28, 0.07, "bd8550")
			t.b(0, 1, 0, 3.14, 0.16, 1.15, "d19a66")
			t.b(0, 1.33, - 0.25, 0.15, 0.6, 0.12, "263847")
			t.b(0, 1.71, - 0.25, 1.48, 0.92, 0.12, "20303a")
			t.b(0, 1.71, - 0.18, 1.36, 0.79, 0.026, "4f92a9")
			t.b(0, 1.12, 0.28, 1.13, 0.06, 0.32, "293945")
			t.pot(1.15, 1.1, 0.02, 0.84)
		"table", "low":
			var height = 0.46 if k == "low" else 0.8
			var size = Vector2(1.89, 0.91) if k == "low" else Vector2(1.8, 1.12)
			for dx in [-1, 1]:
				for dz in [-1, 1]: t.b(dx * (size.x * 0.5 - 0.13), height * 0.5, dz * (size.y * 0.5 - 0.13), 0.1, height, 0.1, "664634")
			t.b(0, height, 0, size.x, 0.12, size.y, "e3b87d")
			t.pot(0.47, height + 0.06, 0, 0.61)
			if k == "low":
				t.b( - 0.42, 0.57, 0, 0.56, 0.07, 0.39, "254956").rotation.y = 0.14
				t.b( - 0.42, 0.62, 0, 0.49, 0.04, 0.35, "f3e5c8").rotation.y = - 0.18
			else:
				for dx in [ - 0.68, 0.68]:
					t.b(dx, 0.24, 0, 0.39, 0.45, 0.54, "82482e")
					t.b(dx, 0.49, 0, 0.45, 0.1, 0.59, "648884")
					t.b(dx * 1.28, 0.69, 0, 0.058, 0.76, 0.58, "875436")
				t.ball( - 0.42, 0.9, 0, 0.61, 0.17, 0.61, "faf1e7")
				for j in range(4): t.ball( - 0.42 + 0.14 * sin(j * 1.57), 1, 0.14 * cos(j * 1.57), 0.21, 0.2, 0.21, ["df6242", "88ac55", "faa939", "c94136"][j])

static func batch(root):
	var groups = {}
	for child in root.get_children():
		if not child is MeshInstance3D or not child.material_override or child.has_meta("authored_finish"): continue
		var group = "box" if child.mesh is BoxMesh else ("round" if child.mesh is SphereMesh else "")
		if group == "": continue
		if not groups.has(group): groups[group] = []
		groups[group].append(child)
	for group in groups:
		var list = groups[group]
		if list.size() < 4: continue
		var mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = list[0].mesh
		mesh.instance_count = list.size()
		for i in range(list.size()):
			var node = list[i]
			mesh.set_instance_transform(i, node.transform)
			mesh.set_instance_color(i, node.material_override.albedo_color.srgb_to_linear())
			node.free()
		var mi = MultiMeshInstance3D.new()
		mi.multimesh = mesh
		var mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.92
		mi.material_override = mat
		root.add_child(mi)
