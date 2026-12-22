extends RefCounted
## Street-scale shell from public building silhouettes only. Private
## partitions, furniture and stair coordinates are not drawn outdoors.
const Lots = preload("res://lots.gd")
const Surfaces049 = preload("res://surface_library_048.gd")
const Art049=preload("res://original_furniture_049.gd")
const SX := 0.53
const SZ := 0.64
const HEIGHT := 2.65
const LEVEL := 2.6
const WALL := 0.12
const FACADE_TINT := {"facade_brick": "ad654e", "facade_wood": "ae815f", "facade_plaster": "e0ded3",
	"facade_stone": "8a9193", "facade_mixed": "d4dedb"}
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

static func roof_height(x: float, bounds: Rect2, style: String = "roof") -> float:
	return HEIGHT + 0.16 + ((x - bounds.position.x) * 0.18 if style == "roof_shed"
		else (bounds.size.x * 0.5 - absf(x - bounds.get_center().x)) * 0.21)

static func facade_texture(style: String, hex: String) -> ImageTexture:
	var img := Image.create_empty(48, 48, false, Image.FORMAT_RGB8)
	var tint := Color(hex)
	for y in 48:
		for x in 48:
			var band := y / 8 if style == "facade_wood" else y / 12
			var stagger := 6 if band % 2 == 1 else 0
			var seam := y % 8 == 0 if style == "facade_wood" else (
				y % 12 == 0 or (x + stagger) % (16 if style == "facade_stone" else 12) == 0)
			if style == "facade_plaster": seam = false
			var grain := float((x * 17 + y * 13 + x * y * 7) % 17) / 17.0
			var variation := 0.025 + grain * (0.11 if style in ["facade_wood", "facade_stone"] else 0.055)
			var pixel := tint.darkened(variation)
			if seam: pixel = tint.darkened(0.28) if style == "facade_wood" else tint.lightened(0.22)
			if style == "facade_mixed" and y < 20: pixel = Color("606d74").lightened(grain * 0.08)
			img.set_pixel(x, y, pixel)
	return ImageTexture.create_from_image(img)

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

static func storey(pieces: Dictionary, plan: Dictionary, openings: Dictionary, wall_color: String, roof_style: String, level: int, cover: String, professional:=false,gables:Array=[]) -> void:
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
			elif not roof_style.is_empty():
				var ridge := bounds.get_center().x
				var splits: Array[float] = [float(x)]
				if roof_style == "roof" and x < ridge and ridge < stop: splits.append(ridge)
				splits.append(float(stop))
				for j in range(splits.size() - 1):
					var a := splits[j]
					var b := splits[j + 1]
					var rise := roof_height(b, bounds, roof_style) - roof_height(a, bounds, roof_style)
					var length := (b - a) * SX
					var middle := (a + b) * 0.5
					piece(pieces, "4e616e" if roof_style == "roof_shed" else "984e40", origin(middle, z + 0.5, y + roof_height(middle, bounds, roof_style)), Vector3(Vector2(length, rise).length(), 0.12, SZ), atan2(rise, length))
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
		if professional:
			# Preserve the exact occupied-cell outline and opening; add a
			# narrow real sill/frame and facade plinth using 483 materials.
			if type!="door":
				wall_piece(pieces,"orig_plinth",origin(x,z,y+.32),horizontal,width,.26,WALL+.028)
			if type=="window":
				var pane_width:=width*.76
				for sign_x in [-1.,1.]:
					var off:float=(pane_width-.035)*.5*float(sign_x)
					var side_point:=origin(x,z,y+1.60)+(Vector3(off,0,0) if horizontal else Vector3(0,0,off))
					wall_piece(pieces,"orig_frame",side_point,horizontal,.035,1.28,WALL+.038)
				for yy in [y+.98,y+2.22]:
					wall_piece(pieces,"orig_frame",origin(x,z,yy),horizontal,pane_width,.038,WALL+.038)
				wall_piece(pieces,"orig_sill",origin(x,z,y+.94),horizontal,pane_width+.04,.065,WALL+.13)
			elif type=="door":
				for off in [-width*.5+.038,width*.5-.038]:
					var side_point:=origin(x,z,y+1.19)+(Vector3(off,0,0) if horizontal else Vector3(0,0,off))
					wall_piece(pieces,"orig_frame",side_point,horizontal,.035,2.04,WALL+.04)
				wall_piece(pieces,"orig_frame",origin(x,z,y+2.205),horizontal,width,.055,WALL+.045)
		if not roof_style.is_empty():
			var fill := roof_height(x, bounds, roof_style) - HEIGHT
			# Close the actual inclined roof against its original footprint.
			# The legacy boxes made visibly stepped stair-shaped gables.
			if professional and horizontal:
				var cuts:Array[float]=[x-.5]
				var ridge:float=bounds.get_center().x
				if roof_style=="roof" and x-.5<ridge and ridge<x+.5:cuts.append(ridge)
				cuts.append(x+.5)
				for j in range(cuts.size()-1):
					var a:float=cuts[j];var b:float=cuts[j+1]
					var bottom:=y+HEIGHT+.14
					var high_a:=maxf(bottom+.025,y+roof_height(a,bounds,roof_style)-.015)
					var high_b:=maxf(bottom+.025,y+roof_height(b,bounds,roof_style)-.015)
					gables.append([origin(a,z,bottom),origin(b,z,bottom),high_a,high_b])
			else:
				wall_piece(pieces, wall_color, origin(x, z, y + HEIGHT + 0.10 + fill * 0.5), horizontal, width, maxf(fill - 0.09, 0.03), WALL)
static func add(parent: Node3D, record: Dictionary, house_color: String, existing: Node3D = null, professional:=false, quality:Dictionary={}) -> void:
	var tiles: String = record.get("tiles", "")
	if tiles.length() != Lots.W * Lots.D: return
	var openings: Dictionary = record.get("facade_openings", {})
	var upper_openings: Dictionary = record.get("upper_facade_openings", {})
	var upper := visual_upper(record)
	var extras: Dictionary = record.get("extras", {})
	var roof_style := "roof_shed" if extras.has("roof_shed") else "roof" if extras.has("roof") else ""
	var facade := facade_style(extras)
	var wall_key := "facade_wall"
	var pieces := {}
	var gables:Array=[]
	storey(pieces, Lots.plan(tiles), openings, wall_key, roof_style if upper.is_empty() else "", 0, upper,professional,gables)
	if not upper.is_empty(): storey(pieces, Lots.plan(upper), upper_openings, wall_key, roof_style, 1, "",professional,gables)
	var shell := existing if existing != null else Node3D.new()
	var old_geometry := shell.get_children()
	shell.name = "FootprintShell"
	shell.set_meta("roof_style", roof_style)
	shell.set_meta("facade_style", facade)
	shell.set_meta("windows", openings.size() + upper_openings.size())
	shell.set_meta("levels", 1 if upper.is_empty() else 2)
	shell.set_meta("original_049_facade",professional)
	shell.set_meta("original_049_quality",quality.duplicate())
	if existing == null: parent.add_child(shell)
	if shared_unit == null: shared_unit = BoxMesh.new()
	for hex in pieces:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shared_unit
		batch.instance_count = pieces[hex].size()
		for i in range(batch.instance_count): batch.set_instance_transform(i, pieces[hex][i])
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = batch
		if hex == wall_key:
			visual.set_meta("facade_wall", true)
			visual.material_override = professional_facade(facade,house_color,quality) if professional else facade_material(facade, house_color)
		elif professional and hex=="orig_plinth":
			visual.set_meta("orig_plinth",true)
			visual.material_override=professional_plinth(facade,house_color,quality)
		elif professional:
			match hex:
				"orig_frame","385b70":
					visual.material_override=professional_glass() if hex=="385b70" else professional_trim()
				"orig_sill","394a56","43596a","4e616e","984e40":
					visual.material_override=Art049.finish_material("stone",Color("b4aa96") if hex=="orig_sill" else Color(hex),quality)
				"75543f":visual.material_override=Art049.finish_material("oak",Color("75543f"),quality)
				_:visual.material_override=material(hex)
		else: visual.material_override = material(hex)
		shell.add_child(visual)
	if not gables.is_empty():
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in gables:
			var a:Vector3=row[0];var b:Vector3=row[1]
			var top_a:=Vector3(a.x,float(row[2]),a.z)
			var top_b:=Vector3(b.x,float(row[3]),b.z)
			var off:=Vector3(0,0,WALL*.5)
			var vertices:Array[Vector3]=[a-off,b-off,top_b-off,top_a-off,a+off,b+off,top_b+off,top_a+off]
			# Godot's clockwise winding; both faces closed and non-overlapping.
			for face in [[0,1,2,3],[7,6,5,4],[0,4,5,1],[3,2,6,7],[0,3,7,4],[1,5,6,2]]:
				for i in [face[0],face[1],face[2],face[0],face[2],face[3]]:
					var v:Vector3=vertices[i]
					surface.set_uv(Vector2(v.x,v.y))
					surface.add_vertex(v)
		surface.generate_normals()
		var visual:=MeshInstance3D.new()
		visual.name="OriginalSlopedGable"
		visual.mesh=surface.commit()
		visual.material_override=professional_facade(facade,house_color,quality)
		visual.set_meta("facade_wall",true)
		visual.set_meta("original_049_sloped_gable",true)
		shell.add_child(visual)
	for previous in old_geometry:
		shell.remove_child(previous)
		previous.queue_free()

static func facade_style(extras: Dictionary) -> String:
	for key in FACADE_TINT:
		if extras.has(key): return key
	return ""

static func material(key: String) -> StandardMaterial3D:
	if not palette.has(key):
		var mat := StandardMaterial3D.new()
		if key.contains(":"):
			mat.albedo_texture = facade_texture(key.get_slice(":", 1), key.get_slice(":", 0))
		else:
			mat.albedo_color = Color(key)
		mat.roughness = 0.85
		palette[key] = mat
	return palette[key]

static func facade_material(style: String, house_color: String) -> StandardMaterial3D:
	if style == "facade_mixed": return material(str(FACADE_TINT[style]) + ":" + style)
	var key: String = {"facade_brick":"brick","facade_wood":"wood","facade_plaster":"plaster","facade_stone":"concrete","facade_mixed":"plaster"}.get(style,"")
	if key.is_empty(): return material(house_color)
	return Surfaces049.surface(key,Color(FACADE_TINT[style]),key)

static var original_frame:StandardMaterial3D
static var original_glazing:StandardMaterial3D
static func professional_trim()->StandardMaterial3D:
	if original_frame==null:
		original_frame=StandardMaterial3D.new()
		original_frame.albedo_color=Color("343d42")
		original_frame.roughness=.54
		original_frame.metallic=.42
	return original_frame
static func professional_glass()->StandardMaterial3D:
	if original_glazing==null:
		original_glazing=StandardMaterial3D.new()
		original_glazing.albedo_color=Color("68848a")
		original_glazing.roughness=.22
		original_glazing.metallic=.60
	return original_glazing
static func professional_facade(style:String,house_color:String,quality:Dictionary)->StandardMaterial3D:
	var kind:String={"facade_brick":"brick","facade_wood":"oak","facade_plaster":"plaster","facade_stone":"stone","facade_mixed":"plaster"}.get(style,"brick")
	var tint:=Color(FACADE_TINT.get(style,house_color))
	return Art049.finish_material(kind,tint,quality)
static func professional_plinth(style:String,house_color:String,quality:Dictionary)->StandardMaterial3D:
	# Mixed is a real upper plaster/lower stone finish. Other styles keep
	# their chosen material on the narrow plinth, avoiding a uniform style.
	return Art049.finish_material("stone",Color("8a9193"),quality) if style=="facade_mixed" else professional_facade(style,house_color,quality)
static func update_facade(shell: Node3D, style: String, house_color: String) -> bool:
	if shell.get_meta("facade_style", "") == style: return false
	for child in shell.get_children():
		if child is GeometryInstance3D and child.has_meta("facade_wall"):
			child.material_override = professional_facade(style,house_color,shell.get_meta("original_049_quality",{})) if shell.get_meta("original_049_facade",false) else facade_material(style, house_color)
		elif child is MultiMeshInstance3D and child.has_meta("orig_plinth"):
			child.material_override=professional_plinth(style,house_color,shell.get_meta("original_049_quality",{}))
	shell.set_meta("facade_style", style)
	return true
