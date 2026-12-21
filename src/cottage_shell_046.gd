extends RefCounted
## Street-scale shell from public building silhouettes only. Private
## partitions, furniture and stair coordinates are not drawn outdoors.
const Lots = preload("res://lots.gd")
const SX := 0.53
const SZ := 0.64
const HEIGHT := 2.65
const LEVEL := 2.6
const WALL := 0.12
static var shared_unit: BoxMesh
static var palette := {}

static func origin(x: float, z: float, y: float) -> Vector3:
	return Vector3((x - 7.5) * SX, y, -2.05 + (6.0 - z) * SZ)

static func piece(groups: Dictionary, name: String, center: Vector3, size: Vector3, roll := 0.0) -> void:
	if not groups.has(name): groups[name] = []
	var basis := Basis(Vector3(0, 0, 1), roll) * Basis.from_scale(size)
	groups[name].append(Transform3D(basis, center))

static func wall_piece(groups: Dictionary, name: String, at: Vector3, horizontal: bool, width: float, height: float, depth: float) -> void:
	piece(groups, name, at, Vector3(width, height, depth) if horizontal else Vector3(depth, height, width))

static func roof_height(x: float, bounds: Rect2) -> float:
	return HEIGHT + 0.16 + (bounds.size.x * 0.5 - absf(x - bounds.get_center().x)) * 0.21

static func visual_upper(record: Dictionary) -> String:
	var mask: String = record.get("upper_tiles", "")
	if mask.length() != Lots.W * Lots.D or record.get("stair", "") == "": return ""
	# Stair wells remove the interior slab, not the upper storey's roof
	# or silhouette. Use the filled outline for exterior roofing.
	var route: PackedStringArray = str(record.stair).split(",")
	if route.size() != 5: return ""
	for value in route.slice(1, 4):
		if not value.is_valid_int() or int(value) < 0 or int(value) >= mask.length(): return ""
		var index := int(value)
		mask = mask.substr(0, index) + "1" + mask.substr(index + 1)
	return mask

static func storey(pieces: Dictionary, plan: Dictionary, openings: Dictionary, wall_color: String, gabled: bool, level: int, cover: String) -> void:
	var y := level * LEVEL
	var bounds: Rect2 = Lots.bounds(plan)
	for z in range(-4, 6):
		# Merge occupied floor/roof cells into contiguous strips.
		var x := 0
		while x < Lots.W:
			if not Lots.has(plan, x, z):
				x += 1
				continue
			var stop := x + 1
			while stop < Lots.W and Lots.has(plan, stop, z): stop += 1
			var mid := (x + stop) * 0.5
			piece(pieces, "394a56", origin(mid, z + 0.5, y + 0.10), Vector3((stop - x) * SX, 0.20, SZ))
			if not cover.is_empty():
				# Lower exposed terrace roof only; covered units continue
				# seamlessly into the upper walls and stairwell.
				for l in range(x, stop):
					if cover[Lots.index(l, z)] == "0": piece(pieces, "43596a", origin(l + 0.5, z + 0.5, HEIGHT + 0.07), Vector3(SX, 0.18, SZ))
			elif gabled:
				var ridge := bounds.get_center().x
				var splits: Array[float] = [float(x)]
				if x < ridge and ridge < stop: splits.append(ridge)
				splits.append(float(stop))
				for j in range(splits.size() - 1):
					var a := splits[j]
					var b := splits[j + 1]
					var rise := roof_height(b, bounds) - roof_height(a, bounds)
					var length := (b - a) * SX
					var middle := (a + b) * 0.5
					piece(pieces, "984e40", origin(middle, z + 0.5, y + roof_height(middle, bounds)), Vector3(Vector2(length, rise).length(), 0.12, SZ), atan2(rise, length))
			else:
				piece(pieces, "43596a", origin(mid, z + 0.5, y + HEIGHT + 0.07), Vector3((stop - x) * SX, 0.18, SZ))
			x = stop
	var outline: Dictionary = Lots.outline(plan)
	for id in outline:
		var coords: PackedStringArray = id.split(",")
		var horizontal := coords[0] == "h"
		var x := int(coords[1]) + (0.5 if horizontal else 0.0)
		var z := int(coords[2]) + (0.0 if horizontal else 0.5)
		var width := SX if horizontal else SZ
		var type: String = openings.get(id, outline[id])
		if level > 0 and type == "door": type = "wall"
		var point := origin(x, z, y + HEIGHT * 0.5 + 0.20)
		if type == "window":
			var side := width * 0.12
			var glass := width - 2.0 * side
			for sign_x in [-1.0, 1.0]:
				var offset := (width - side) * 0.5 * float(sign_x)
				wall_piece(pieces, wall_color, point + (Vector3(offset, 0, 0) if horizontal else Vector3(0, 0, offset)), horizontal, side, HEIGHT, WALL)
			wall_piece(pieces, wall_color, origin(x, z, y + 0.59), horizontal, glass, 0.78, WALL)
			wall_piece(pieces, wall_color, origin(x, z, y + 2.535), horizontal, glass, 0.63, WALL)
			wall_piece(pieces, "385b70", origin(x, z, y + 1.60), horizontal, glass, 1.24, 0.045)
			wall_piece(pieces, "eee3cc", origin(x, z, y + 0.97), horizontal, glass, 0.07, 0.18)
		elif type == "door":
			wall_piece(pieces, wall_color, origin(x, z, y + 2.54), horizontal, width, 0.62, WALL)
			wall_piece(pieces, "75543f", origin(x, z, y + 1.19), horizontal, width - 0.06, 1.98, 0.065)
		else:
			wall_piece(pieces, wall_color, point, horizontal, width, HEIGHT, WALL)
		if gabled:
			var fill := roof_height(x, bounds) - HEIGHT
			# Vertical closures stay under the pitched roof; do not impose street colliders.
			wall_piece(pieces, wall_color, origin(x, z, y + HEIGHT + 0.10 + fill * 0.5), horizontal, width, maxf(fill - 0.09, 0.03), WALL)
static func add(parent: Node3D, record: Dictionary, house_color: String) -> void:
	var tiles: String = record.get("tiles", "")
	if tiles.length() != Lots.W * Lots.D: return
	var openings: Dictionary = record.get("facade_openings", {})
	var upper_openings: Dictionary = record.get("upper_facade_openings", {})
	var upper := visual_upper(record)
	var gabled: bool = record.get("extras", {}).has("roof")
	var pieces := {}
	storey(pieces, Lots.plan(tiles), openings, house_color, gabled and upper.is_empty(), 0, upper)
	if not upper.is_empty(): storey(pieces, Lots.plan(upper), upper_openings, house_color, gabled, 1, "")
	var shell := Node3D.new()
	shell.name = "FootprintShell"
	shell.set_meta("windows", openings.size() + upper_openings.size())
	shell.set_meta("levels", 1 if upper.is_empty() else 2)
	parent.add_child(shell)
	if shared_unit == null: shared_unit = BoxMesh.new()
	for hex in pieces:
		if not palette.has(hex):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(hex)
			mat.roughness = 0.85
			palette[hex] = mat
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shared_unit
		batch.instance_count = pieces[hex].size()
		for i in range(batch.instance_count): batch.set_instance_transform(i, pieces[hex][i])
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = batch
		visual.material_override = palette[hex]
		shell.add_child(visual)
