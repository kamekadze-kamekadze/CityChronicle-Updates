extends RefCounted
## Original benchmark-only vehicles. All dimensions are metres; +Z is forward.
## Neither these models nor the display poses touch simulation or saves.

static var styles: Dictionary = {}

static func _material(id: String, tint: Color, roughness: float = 0.6, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	if styles.has(id): return styles[id]
	var m := StandardMaterial3D.new()
	m.resource_name = id
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metal
	if tint.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(tint, 1.0)
		m.emission_energy_multiplier = glow
	styles[id] = m
	return m

static func _upholster(mat: StandardMaterial3D, leather: bool):
	if mat.normal_enabled: return
	# Tiling microdetail generated here, not an external asset or a photo.
	const SIZE := 128
	var normal := Image.create_empty(SIZE, SIZE, true, Image.FORMAT_RGBA8)
	var albedo := Image.create_empty(SIZE, SIZE, true, Image.FORMAT_RGBA8)
	for j in range(SIZE):
		for i in range(SIZE):
			var u := TAU*float(i)/float(SIZE)
			var v := TAU*float(j)/float(SIZE)
			var grain := (sin(u*13.0+cos(v*9.0))+cos(v*15.0+sin(u*6.0)))*0.5 if leather else cos(u*16.0)*cos(v*16.0)
			var slope_x := 0.18*cos(u*13.0+cos(v*9.0)) if leather else -0.19*sin(u*16.0)*cos(v*16.0)
			var slope_y := -0.15*sin(v*15.0+sin(u*6.0)) if leather else -0.19*cos(u*16.0)*sin(v*16.0)
			var n := Vector3(slope_x,slope_y,1.0).normalized()
			var shade := 0.93+grain*0.055
			normal.set_pixel(i,j,Color(n.x*0.5+0.5,n.y*0.5+0.5,n.z*0.5+0.5,1.0))
			albedo.set_pixel(i,j,Color(shade,shade,shade,1.0))
	normal.generate_mipmaps(true)
	albedo.generate_mipmaps()
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.normal_texture = ImageTexture.create_from_image(normal)
	mat.normal_enabled = true
	mat.normal_scale = 0.48 if leather else 0.72
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 2.3
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func _mesh(parent: Node3D, shape: Mesh, mat: Material, at: Vector3 = Vector3.ZERO, label: String = "") -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = shape
	n.material_override = mat
	n.position = at
	if not label.is_empty(): n.name = label
	if mat is StandardMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

static func _node(parent: Node3D, label: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = label
	n.position = at
	parent.add_child(n)
	return n

# Batch only opaque geometry under each immutable assembly. Glass remains
# independently sorted, and wheels / doors retain their individual pivots.
static func _baked_set(parent: Node3D, preserve: Array = []):
	var mats: Dictionary = {}
	var sources: Array[MeshInstance3D] = []
	for piece in parent.find_children("*", "MeshInstance3D", true, false):
		var n := piece as MeshInstance3D
		if not n.mesh or not n.material_override is StandardMaterial3D: continue
		var mat := n.material_override as StandardMaterial3D
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.emission_enabled: continue
		var relative := n.transform
		var current := n as Node3D
		var skip := false
		while current != parent:
			if current in preserve:
				skip = true
				break
			current = current.get_parent() as Node3D
			if current != parent: relative = current.transform * relative
		if skip: continue
		if not mats.has(mat):
			mats[mat] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		var batch: Array = mats[mat]
		var normal_basis := relative.basis.inverse().transposed()
		var out_vertices: PackedVector3Array = batch[0]
		var out_normals: PackedVector3Array = batch[1]
		var out_indices: PackedInt32Array = batch[2]
		for k in n.mesh.get_surface_count():
			var arr: Array
			if n.mesh is PrimitiveMesh:
				arr = n.mesh.get_mesh_arrays()
			else:
				arr = n.mesh.surface_get_arrays(k)
			var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var offset := out_vertices.size()
			# Transform the whole contiguous array in Godot's native code.
			out_vertices.append_array(relative * vertices)
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var normal_offset := out_normals.size()
			out_normals.resize(normal_offset + normals.size())
			for i in normals.size():
				out_normals[normal_offset+i] = (normal_basis * normals[i]).normalized()
			var index_offset := out_indices.size()
			if arr[Mesh.ARRAY_INDEX] == null:
				out_indices.resize(index_offset + vertices.size())
				for j in vertices.size(): out_indices[index_offset+j] = offset+j
			else:
				var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				out_indices.resize(index_offset + indices.size())
				for j in indices.size(): out_indices[index_offset+j] = offset+indices[j]
		batch[0] = out_vertices
		batch[1] = out_normals
		batch[2] = out_indices
		sources.append(n)
	for n in sources: n.free()
	for m in mats:
		var data: Array = mats[m]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = data[0]
		arr[Mesh.ARRAY_NORMAL] = data[1]
		arr[Mesh.ARRAY_INDEX] = data[2]
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		_mesh(parent,result,m,Vector3.ZERO,"OpaqueAssembly")

static func _headlamp(root: Node3D, z: float, y: float, bus: bool):
	var beam := SpotLight3D.new()
	beam.name = "HeadlampBeam"
	beam.position = Vector3(0.0,y,z)
	beam.rotation_degrees = Vector3(-9.0,180,0)
	beam.light_color = Color("#d4e8ff")
	beam.light_energy = 1.55 if bus else 1.35
	beam.spot_range = 15.0 if bus else 12.0
	beam.spot_angle = 30.0
	beam.shadow_enabled = false
	beam.visible = false
	root.add_child(beam)
	var late: Array = [beam]
	if bus:
		var lamp := OmniLight3D.new()
		lamp.name = "BusInteriorLight"
		lamp.position = Vector3(0,2.65,0.0)
		lamp.light_color = Color("#ffe2bb")
		lamp.omni_range = 6.5
		lamp.light_energy = 0.61
		lamp.shadow_enabled = false
		lamp.visible = false
		root.add_child(lamp)
		late.append(lamp)
	root.set_meta("night_lights",late)

static func _ring(y: float, width: float, rear: float, front: float, bevel_x: float, bevel_z: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-width, y, front - bevel_z), Vector3(-width + bevel_x, y, front),
		Vector3(width - bevel_x, y, front), Vector3(width, y, front - bevel_z),
		Vector3(width, y, rear + bevel_z), Vector3(width - bevel_x, y, rear),
		Vector3(-width + bevel_x, y, rear), Vector3(-width, y, rear + bevel_z)
	])

static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, desired: Vector3):
	var norm := (b - a).cross(c - a).normalized()
	if norm.dot(desired) < 0.0:
		var temporary := b
		b = c
		c = temporary
		norm = -norm
	# Godot front faces are clockwise when viewed from the outward side.
	for p in [a, c, b]:
		st.set_normal(norm)
		st.add_vertex(p)

static func _four(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, face: Vector3):
	_triangle(st, a, b, c, face)
	_triangle(st, a, c, d, face)

static func _loft(parent: Node3D, sections: Array, mat: Material, at: Vector3 = Vector3.ZERO, label: String = "") -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for s in sections:
		rings.append(_ring(s[0], s[1], s[2], s[3], s[4], s[5]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rings.size() - 1):
		for i in range(8):
			var j := (i + 1) % 8
			var out := Vector3(rings[r][i].x + rings[r][j].x, 0.0, (rings[r][i].z + rings[r][j].z) - (float(sections[r][2]) + float(sections[r][3])))
			_four(st, rings[r][i], rings[r][j], rings[r+1][j], rings[r+1][i], out)
	for i in range(1, 7):
		_triangle(st, rings[0][0], rings[0][i], rings[0][i+1], Vector3.DOWN)
		_triangle(st, rings[-1][0], rings[-1][i], rings[-1][i+1], Vector3.UP)
	st.index()
	return _mesh(parent, st.commit(), mat, at, label)

static func _rounded(parent: Node3D, mat: Material, at: Vector3, size: Vector3, radius: float, label: String = "") -> MeshInstance3D:
	var w := size.x * 0.5
	var y := size.y * 0.5
	var z := size.z * 0.5
	var e := minf(radius, minf(w, minf(y, z)) * 0.44)
	return _loft(parent, [
		[-y, w-e, -z+e, z-e, e*0.65, e*0.65],
		[-y+e, w, -z, z, e, e],
		[y-e, w, -z, z, e, e],
		[y, w-e, -z+e, z-e, e*0.65, e*0.65],
	], mat, at, label)

static func _surface(parent: Node3D, mat: Material, points: Array[Vector3], normal: Vector3, label: String = "") -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size() - 1):
		_triangle(st, points[0], points[i], points[i+1], normal)
	return _mesh(parent, st.commit(), mat, Vector3.ZERO, label)

static func _rod(parent: Node3D, mat: Material, a: Vector3, b: Vector3, diameter: float, segments: int = 12) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = diameter * 0.5
	m.bottom_radius = m.top_radius
	m.height = a.distance_to(b)
	m.radial_segments = segments
	m.rings = 0
	var n := _mesh(parent, m, mat, (a+b)*0.5)
	n.basis = Basis(Quaternion(Vector3.UP, (b-a).normalized()))
	return n

static func _outlined_window(parent: Node3D, glass: Material, seal: Material, points: Array[Vector3], normal: Vector3, width: float):
	_surface(parent, glass, points, normal)
	for i in range(points.size()):
		_rod(parent, seal, points[i], points[(i+1) % points.size()], width, 8)

static func _label(parent: Node3D, value: String, at: Vector3, metres_per_pixel: float, color: Color, direction: float = 0.0) -> Label3D:
	var n := Label3D.new()
	n.text = value
	n.position = at
	n.rotation.y = direction
	n.modulate = color
	n.font_size = 38
	n.pixel_size = metres_per_pixel
	n.outline_size = 1
	n.shaded = false
	parent.add_child(n)
	return n

static func _wheel(vehicle: Node3D, center: Vector3, r: float, width: float, side: float, bus: bool):
	var wheel := _node(vehicle, "Wheel", center)
	wheel.add_to_group("benchmark_wheel")
	wheel.set_meta("radius", r)
	var tyre := _material("Tire rubber", Color("#212429"), 0.88)
	var steel := _material("Machined alloy", Color("#b8bec5"), 0.28, 0.72)
	var dark := _material("Alloy inset", Color("#4c565d"), 0.42, 0.5)
	var t := CylinderMesh.new()
	t.top_radius = r
	t.bottom_radius = r
	t.height = width
	t.radial_segments = 32
	t.rings = 0
	_mesh(wheel, t, tyre).rotation.z = PI * 0.5
	var face := width * 0.52 * side
	_rod(wheel, dark, Vector3(face,0,0), Vector3(face+0.016*side,0,0), r*1.55, 32)
	_rod(wheel, steel, Vector3(face+0.018*side,0,0), Vector3(face+0.04*side,0,0), r*(1.1 if bus else 0.54), 24)
	if not bus:
		for j in range(5):
			var a := TAU * j / 5.0
			var v := Vector3(0, sin(a), cos(a))
			_rod(wheel, steel, Vector3(face+0.031*side,0,0)+v*r*0.16, Vector3(face+0.031*side,0,0)+v*r*0.68, r*0.16, 8)
	for j in range(6):
		var a := TAU*j/6.0
		var q := Vector3(face+0.044*side, sin(a)*r*0.22, cos(a)*r*0.22)
		_rod(wheel, dark, q, q + Vector3(side*0.013,0,0), 0.03 if bus else 0.019, 8)
	var wheels: Array = vehicle.get_meta("wheels", [])
	wheels.append(wheel)
	vehicle.set_meta("wheels", wheels)
	_baked_set(wheel)

static func _wheel_trim(parent: Node3D, mat: Material, x: float, z: float, cy: float, radius: float, side: float):
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(18):
		var a := PI*float(i)/18.0
		var b := PI*float(i+1)/18.0
		var inside := radius
		var outside := radius+0.085
		_four(st,
			Vector3(x,cy+sin(a)*inside,z+cos(a)*inside),
			Vector3(x,cy+sin(b)*inside,z+cos(b)*inside),
			Vector3(x,cy+sin(b)*outside,z+cos(b)*outside),
			Vector3(x,cy+sin(a)*outside,z+cos(a)*outside), Vector3.RIGHT*side)
	_mesh(parent, st.commit(), mat)

static func _seat(p: Node3D, mat: Material, trim: Material, at: Vector3, width: float, height: float, is_driver: bool = false):
	var s := _node(p, "Seat", at)
	_rounded(s, mat, Vector3(0,0,0.02), Vector3(width,0.14,0.47), 0.06)
	var back := _rounded(s, mat, Vector3(0,height*0.5,-0.19), Vector3(width*0.94,height,0.13), 0.06)
	back.rotation.x = 0.12
	var seam_left := Vector3(-width*0.34, height*0.31,-0.112)
	var seam_right := Vector3(width*0.34, height*0.31,-0.112)
	_rod(s, trim, seam_left, seam_right, 0.009, 8)
	if is_driver: _rounded(s, trim, Vector3(0,height+0.055,-0.22), Vector3(width*0.60,0.14,0.125), 0.045)
	_rod(s, trim, Vector3(-width*0.24,-0.32,-0.08), Vector3(-width*0.24,-0.06,-0.08), 0.042, 8)
	_rod(s, trim, Vector3(width*0.24,-0.32,-0.08), Vector3(width*0.24,-0.06,-0.08), 0.042, 8)

static func _steering(p: Node3D, trim: Material, at: Vector3, radius: float):
	var s := _node(p, "SteeringWheel", at)
	s.rotation.x = -0.36
	var t := TorusMesh.new()
	t.inner_radius = radius * 0.86
	t.outer_radius = radius
	t.rings = 24
	t.ring_segments = 8
	_mesh(s, t, trim).rotation.x = PI*0.5
	for j in range(3):
		var a := TAU*j/3.0
		_rod(s, trim, Vector3.ZERO, Vector3(cos(a)*radius*0.88,sin(a)*radius*0.88,0), 0.035, 10)
	_rounded(s, trim, Vector3.ZERO, Vector3(radius*0.72,radius*0.57,0.065), 0.035)

static func _lenses(vehicle: Node3D, at: Vector3, size: Vector3, tint: Color, identifier: String, front: bool):
	var glass := _material(identifier+" lens", tint, 0.18, 0.19)
	var body := glass.duplicate() as StandardMaterial3D
	body.emission_enabled = true
	body.emission = Color(tint, 1.0)
	body.emission_energy_multiplier = 0.03
	_rounded(vehicle, body, at, size, 0.04)
	var lamps: Array = vehicle.get_meta("lenses", [])
	lamps.append([body, 1.9 if front else 0.85])
	vehicle.set_meta("lenses", lamps)

static func build_bus() -> Node3D:
	var root := Node3D.new()
	root.name = "BenchmarkBus"
	root.set_meta("vehicle_type", "bus")
	root.set_meta("speed", 6.0)
	var paint := _material("Bus metallic petrol", Color("#258384"), 0.27, 0.47)
	paint.clearcoat_enabled = true
	paint.clearcoat_roughness = 0.25
	var ivory := _material("Bus pearl roof", Color("#d9e1db"), 0.32, 0.23)
	var dark := _material("Bus graphite plastic", Color("#222b31"), 0.56)
	var seal := _material("Window seals", Color("#151d22"), 0.58)
	var chrome := _material("Satin bus rail", Color("#a2adb1"), 0.29, 0.63)
	var gold := _material("Transit safety gold", Color("#eeb858"), 0.38, 0.34)
	var glass := _material("Bus solar tint", Color(0.24,0.37,0.46,0.24), 0.19, 0.04)
	var seat := _material("Bus woven fabric", Color("#286b82"), 0.8)
	_upholster(seat,false)
	var floor_mat := _material("Bus speckled vinyl", Color("#586365"), 0.77)
	var marker := _material("Dark route display", Color("#17202b"), 0.45)
	var light_mat := _material("Bus ambient ceiling strip", Color("#fff1d2"), 0.32, 0.04, 0.65)

	_loft(root, [[0.53,1.16,-5.61,5.65,0.18,0.27],[0.61,1.28,-5.90,5.87,0.23,0.39],[0.67,1.29,-5.91,5.96,0.24,0.37],[0.71,1.25,-5.81,5.87,0.16,0.25]], paint, Vector3.ZERO, "LowerCoachwork")
	var roof := _loft(root, [[2.75,1.28,-5.77,5.78,0.16,0.28],[2.91,1.28,-5.83,5.81,0.21,0.29],[3.07,1.18,-5.72,5.69,0.26,0.31],[3.14,1.08,-5.53,5.55,0.31,0.39]], ivory, Vector3.ZERO, "CoachRoof")
	_rounded(root, ivory, Vector3(0,3.18,-0.85), Vector3(1.68,0.15,2.94), 0.073, "RoofVent")
	for z in [-5.84,5.87]:
		_rounded(root, dark, Vector3(0,0.59,z), Vector3(2.41,0.16,0.22), 0.06)
	_rounded(root,floor_mat,Vector3(0,0.61,0),Vector3(2.34,0.12,11.39),0.037)
	_rounded(root,dark,Vector3(0,1.08,-5.72),Vector3(2.36,0.33,0.23),0.045)
	_rounded(root,paint,Vector3(0,1.23,5.73),Vector3(2.38,0.45,0.28),0.045)
	_outlined_window(root, glass, seal, [Vector3(-1.12,1.45,5.86),Vector3(1.12,1.45,5.86),Vector3(1.13,2.7,5.72),Vector3(-1.13,2.7,5.72)], Vector3.FORWARD * -1, 0.064)
	_outlined_window(root, glass, seal, [Vector3(-1.13,1.26,-5.72),Vector3(1.13,1.26,-5.72),Vector3(1.13,2.65,-5.69),Vector3(-1.13,2.65,-5.69)], Vector3.FORWARD, 0.06)
	_rounded(root, marker, Vector3(0,2.66,5.751), Vector3(1.83,0.23,0.07), 0.036)
	_label(root, "07   •   САДОВАЯ", Vector3(0,2.66,5.798), 0.0035, Color("#ffd689"))
	_label(root, "ЭЛЕКТРОБУС", Vector3(0,1.23,5.89), 0.0038, Color("#d2f1e7"))
	_label(root, "СИТИЛАЙН  /  07", Vector3(-1.30,1.20,0.76), 0.0041, Color("#e4f9ed"), -PI*0.5)
	_label(root, "СИТИЛАЙН  /  07", Vector3(1.30,1.20,-2.77), 0.0041, Color("#e4f9ed"), PI*0.5)
	for side in [-1.0,1.0]:
		for z in [-3.56,3.50]:
			_wheel(root,Vector3(side*1.04,0.49,z),0.49,0.27,side,true)
			_wheel_trim(root,seal,side*1.292,z,0.49,0.49,side)
		var solid: Array = [[-5.71,-4.31],[-4.28,-2.85],[-2.82,-1.29],[-1.26,0.30],[0.33,1.89],[1.92,3.48],[3.51,5.66]]
		if side > 0: solid = [[-5.71,-4.32],[-4.29,-2.89],[-2.86,-1.49],[0.20,1.89],[1.92,3.45],[4.95,5.65]]
		for s in solid:
			var z0: float = s[0]
			var z1: float = s[1]
			var x: float = side * 1.28
			_rounded(root,paint,Vector3(x-side*0.057,1.02,(z0+z1)*0.5),Vector3(0.11,0.72,z1-z0),0.042)
			_outlined_window(root,glass,seal,[Vector3(x,1.38,z0),Vector3(x,1.38,z1),Vector3(x,2.73,z1),Vector3(x,2.73,z0)],Vector3.RIGHT*side,0.047)
		for z in [-5.70, -4.31, -2.87, -1.32, 0.29, 1.9, 3.48, 5.62]:
			if side > 0 and ((z > -1.49 and z < 0.20) or (z >= 3.48 and z < 4.96)): continue
			_rod(root, paint, Vector3(side*1.247,1.29,z),Vector3(side*1.256,2.82,z),0.094,8)
		_rod(root,chrome,Vector3(side*1.12,2.58,4.72),Vector3(side*1.12,2.58,-4.74),0.035)
		_rod(root,gold,Vector3(side*0.43,2.51,2.65),Vector3(side*0.43,0.68,2.65),0.045)
		_rod(root,gold,Vector3(side*0.44,2.55,-1.71),Vector3(side*0.44,0.68,-1.71),0.045)
		_rod(root,dark,Vector3(side*1.17,2.55,5.59),Vector3(side*1.55,2.48,5.31),0.064)
		_rounded(root,dark,Vector3(side*1.55,2.35,5.3),Vector3(0.16,0.41,0.22),0.06)
		_rounded(root,chrome,Vector3(side*1.55,2.35,5.18),Vector3(0.115,0.33,0.022),0.01)
		_lenses(root,Vector3(side*0.93,0.93,5.891),Vector3(0.41,0.14,0.10),Color("#e6f5ff"),"Bus front",true)
		_lenses(root,Vector3(side*1.03,1.07,-5.827),Vector3(0.15,0.42,0.084),Color("#ff4644"),"Bus rear",false)
		_rod(root,seal,Vector3(side*0.17,1.46,5.896),Vector3(side*0.76,1.83,5.85),0.027,8)
	for z in [-4.72,-3.62,-2.63,0.62,1.60,2.57]:
		for x in [-0.96,-0.51,0.87]:
			_seat(root,seat,dark,Vector3(x,1.08,z),0.41,0.60)
	var driver := _rounded(root, dark, Vector3(-0.62,1.19,5.45), Vector3(0.98,0.25,0.40),0.067)
	driver.rotation.x = -0.105
	_seat(root,seat,dark,Vector3(-0.62,1.17,4.72),0.51,0.67,true)
	_steering(root,dark,Vector3(-0.62,1.62,5.35),0.215)
	for x in [-0.72,0.72]:
		_rounded(root,light_mat,Vector3(x,2.765,-0.42),Vector3(0.076,0.034,8.28),0.012)
	var passenger_doors: Array = []
	for door in [[-1.48,0.19],[3.49,4.94]]:
		var z0: float = door[0]
		var z1: float = door[1]
		var mid := (z0+z1)*0.5
		_rounded(root,gold,Vector3(1.14,0.66,mid),Vector3(0.22,0.035,z1-z0),0.012)
		for s in [-1.0,1.0]:
			var wing := _node(root,"SlidingDoor",Vector3(1.285,0,mid))
			var width := (z1-z0)*0.5
			var start: float = width*s*0.5
			_rounded(wing,dark,Vector3(0,0.86,start),Vector3(0.11,0.39,width-0.02),0.032)
			_rounded(wing,paint,Vector3(0,1.12,start),Vector3(0.115,0.13,width-0.023),0.031)
			_outlined_window(wing,glass,seal,[Vector3(0.05,1.17,start-width*0.48),Vector3(0.05,1.17,start+width*0.48),Vector3(0.05,2.69,start+width*0.48),Vector3(0.05,2.69,start-width*0.48)],Vector3.RIGHT,0.058)
			_baked_set(wing)
			passenger_doors.append([wing,wing.position,s*width*0.73])
	root.set_meta("doors", passenger_doors)
	root.set_meta("cabin_roof", roof)
	var preserve: Array = root.get_meta("wheels").duplicate()
	preserve.append(roof)
	for d in passenger_doors: preserve.append(d[0])
	_baked_set(root,preserve)
	_headlamp(root,6.03,0.88,true)
	return root

static func _taxi_door(vehicle: Node3D, paint: Material, glass: Material, rubber: Material, silver: Material, s: float, front: bool) -> Array:
	var front_z := 0.97 if front else -0.15
	var rear_z := -0.11 if front else -1.15
	var length := front_z-rear_z
	var hinge := _node(vehicle,"HingedDoor",Vector3(s*0.85,0.0,front_z))
	var bottom := _rounded(hinge,paint,Vector3(s*0.024,0.68,-length*0.5),Vector3(0.118,0.44,length-0.046),0.042)
	bottom.rotation.y = s*(0.042 if front else -0.045)
	_rounded(hinge,silver,Vector3(s*0.095,0.836,-length*0.76),Vector3(0.031,0.039,0.159),0.013)
	var upper_front := Vector3(s*(-0.235 if front else -0.203),1.32 if front else 1.35,-0.58 if front else -0.045)
	var upper_rear := Vector3(s*(-0.203 if front else -0.252),1.35 if front else 1.32,-length+0.065 if front else -0.62)
	_outlined_window(hinge,glass,rubber,[
		Vector3(s*0.070,0.902,-length+0.055),Vector3(s*0.026,0.925,-0.085),upper_front,upper_rear
	], Vector3.RIGHT*s,0.026)
	_rounded(hinge,rubber,Vector3(s*0.078,0.897,-length*0.53),Vector3(0.035,0.034,length-0.04),0.008)
	_baked_set(hinge)
	return [hinge,-s*(1.0 if front else 0.83)]

static func build_taxi() -> Node3D:
	var root := Node3D.new()
	root.name = "BenchmarkTaxi"
	root.set_meta("vehicle_type", "taxi")
	root.set_meta("speed", 7.5)
	var body := _material("Taxi champagne clearcoat", Color("#e6ac33"), 0.24, 0.49)
	body.clearcoat_enabled = true
	body.clearcoat_roughness = 0.21
	var rubber := _material("Car weather seals", Color("#1f2225"), 0.78)
	var dark := _material("Charcoal ABS trim", Color("#242b33"), 0.49)
	var mirror := _material("Brushed Auto alloy", Color("#bfc9cd"), 0.2, 0.68)
	var glass := _material("Taxi blue-gray solar film", Color(0.30,0.43,0.52,0.24), 0.14, 0.04)
	var leather := _material("Taxi caramel upholstery", Color("#81593d"), 0.6)
	_upholster(leather,true)
	var leather_inset := _material("Taxi contrast leather", Color("#362c29"), 0.67)
	var sign := _material("Taxi honey LED sign", Color("#ffcf68"), 0.36, 0.19, 0.6)
	var glare := _material("Taxi display blue", Color("#77d9ef"), 0.38, 0.0, 0.44)

	_loft(root,[[0.25,0.78,-2.17,2.17,0.13,0.33],[0.35,0.91,-2.34,2.34,0.19,0.37],[0.46,0.94,-2.37,2.36,0.18,0.34],[0.52,0.895,-2.23,2.27,0.15,0.33]],body,Vector3.ZERO,"Underbody")
	_loft(root,[[0.50,0.90,0.87,2.32,0.15,0.29],[0.67,0.945,0.91,2.31,0.15,0.35],[0.79,0.88,0.93,2.23,0.19,0.43],[0.90,0.76,0.87,1.75,0.16,0.49],[0.92,0.70,0.87,1.28,0.14,0.28]],body,Vector3.ZERO,"SculptedBonnet")
	_loft(root,[[0.50,0.88,-2.34,-1.12,0.15,0.26],[0.67,0.936,-2.34,-1.08,0.13,0.30],[0.82,0.89,-2.21,-1.03,0.15,0.35],[0.89,0.80,-2.04,-0.96,0.14,0.33]],body,Vector3.ZERO,"TailDeck")
	var roof := _loft(root,[[1.30,0.66,-0.98,0.44,0.13,0.20],[1.40,0.63,-0.90,0.38,0.12,0.23],[1.47,0.54,-0.77,0.29,0.11,0.19],[1.49,0.44,-0.66,0.21,0.1,0.16]],body,Vector3.ZERO,"CabinRoof")
	_outlined_window(root,glass,rubber,[Vector3(-0.79,0.935,1.04),Vector3(0.79,0.935,1.04),Vector3(0.59,1.33,0.38),Vector3(-0.59,1.33,0.38)],Vector3(0,0.73,0.68),0.045)
	_outlined_window(root,glass,rubber,[Vector3(-0.74,0.881,-1.53),Vector3(0.74,0.881,-1.53),Vector3(0.56,1.31,-0.91),Vector3(-0.56,1.31,-0.91)],Vector3(0,0.76,-0.64),0.042)
	var doors: Array = []
	for s in [-1.0,1.0]:
		_rod(root,body,Vector3(s*0.596,1.318,0.39),Vector3(s*0.786,0.924,1.035),0.062,8)
		_rod(root,body,Vector3(s*0.579,1.313,-0.88),Vector3(s*0.729,0.876,-1.51),0.090,8)
		_rod(root,rubber,Vector3(s*0.65,1.351,-0.145),Vector3(s*0.893,0.875,-0.145),0.056,8)
		for z in [-1.49,1.45]:
			_wheel(root,Vector3(s*0.846,0.338,z),0.338,0.215,s,false)
			_wheel_trim(root,rubber,s*0.936,z,0.34,0.338,s)
		for is_front in [true,false]: doors.append(_taxi_door(root,body,glass,rubber,mirror,s,is_front))
		_rod(root,dark,Vector3(s*0.90,0.981,0.64),Vector3(s*1.067,1.02,0.69),0.045)
		_rounded(root,body,Vector3(s*1.099,1.03,0.71),Vector3(0.20,0.12,0.16),0.058)
		_rounded(root,mirror,Vector3(s*1.1,1.03,0.617),Vector3(0.148,0.073,0.027),0.013)
		_lenses(root,Vector3(s*0.68,0.72,2.231),Vector3(0.37,0.095,0.13),Color("#e9f7ff"),"Taxi front",true)
		_lenses(root,Vector3(s*0.72,0.71,-2.224),Vector3(0.33,0.088,0.122),Color("#ff414a"),"Taxi rear",false)
		_rod(root,rubber,Vector3(s*0.14,0.939,1.05),Vector3(s*0.59,1.055,0.91),0.019,8)
		_seat(root,leather,leather_inset,Vector3(s*0.37,0.63,0.25),0.57,0.53,true)
		_seat(root,leather,leather_inset,Vector3(s*0.38,0.60,-0.82),0.63,0.48,true)
	_label(root,"ТАКСИ · 214",Vector3(0,0.584,2.363),0.0022,Color("#f1f3e9"))
	_label(root,"214  •  ЛИПА",Vector3(0,0.58,-2.383),0.0024,Color("#f1f3e9"),PI)
	_rounded(root,dark,Vector3(0,0.59,2.282),Vector3(0.90,0.17,0.14),0.038)
	for i in range(4):
		_rounded(root,mirror,Vector3(0,0.53+i*0.035,2.357),Vector3(0.76-i*0.05,0.012,0.022),0.005)
	_rounded(root,dark,Vector3(0,0.55,-0.05),Vector3(1.57,0.055,2.14),0.021)
	_rounded(root,dark,Vector3(0,0.84,1.002),Vector3(1.54,0.15,0.42),0.05)
	_rounded(root,glare,Vector3(-0.36,0.943,0.84),Vector3(0.25,0.038,0.18),0.013).rotation.x = -0.43
	_rounded(root,glare,Vector3(0.17,0.945,0.84),Vector3(0.26,0.022,0.18),0.012).rotation.x = -0.55
	_rounded(root,leather_inset,Vector3(0,0.67,0.47),Vector3(0.22,0.21,0.72),0.049)
	_steering(root,dark,Vector3(-0.38,0.995,0.78),0.174)
	_loft(root,[[1.48,0.31,-0.39,0.03,0.08,0.09],[1.53,0.29,-0.35,0.01,0.08,0.08],[1.61,0.24,-0.29,-0.02,0.06,0.05]],sign,Vector3.ZERO,"TaxiSign")
	_label(root,"ТАКСИ",Vector3(0,1.565,0.02),0.00175,Color("#222526"))
	root.set_meta("doors", doors)
	root.set_meta("cabin_roof", roof)
	var preserve: Array = root.get_meta("wheels").duplicate()
	preserve.append(roof)
	for d in doors: preserve.append(d[0])
	_baked_set(root,preserve)
	_headlamp(root,2.42,0.74,false)
	return root

static func pose(vehicle: Node3D, seconds: float, moving: bool, doors: bool, night: bool):
	if not is_instance_valid(vehicle): return
	var is_bus: bool = vehicle.get_meta("vehicle_type", "") == "bus"
	var velocity: float = vehicle.get_meta("speed", 6.0)
	var openness := 0.0
	# Smooth periodic show cycle (fully open for ~2 seconds), deterministic under capture.
	if doors:
		var beat := fposmod(seconds, 5.0)
		openness = smoothstep(0.0,0.72,beat)*(1.0-smoothstep(3.1,4.1,beat))
	for wheel: Node3D in vehicle.get_meta("wheels", []):
		if moving: wheel.rotation.x = fposmod(seconds * velocity / float(wheel.get_meta("radius",0.42)), TAU)
	for door: Array in vehicle.get_meta("doors", []):
		if is_bus:
			var start: Vector3 = door[1]
			door[0].position = start + Vector3(0.10*openness,0,float(door[2])*openness)
		else:
			door[0].rotation.y = float(door[1])*openness
	if night != bool(vehicle.get_meta("night",false)):
		vehicle.set_meta("night",night)
		for item: Array in vehicle.get_meta("lenses", []):
			item[0].emission_energy_multiplier = float(item[1]) if night else 0.03
		for lamp: Light3D in vehicle.get_meta("night_lights", []):
			lamp.visible = night
