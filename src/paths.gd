extends RefCounted
const City = preload("res://city.gd")
const BaseMask = preload("res://navigation_base_0492.gd")
var grid = AStarGrid2D.new()
var revision := 0
# Exact ordered delta to the generated terrain mask. Static route catalogs are
# valid only against the identical map/grid/engine, never just a revision count.
const CATALOG_DELTA_LIMIT := 8192
const CATALOG_BASE_RUNS_SHA256 := "17ff2d540a987eb633bd694f620f49296f5023696c0f890914c2383d620d5011"
var catalog_mask_valid := false
var catalog_blocked := PackedInt32Array()


func _init(use_reference_mask := false):
	grid.region = Rect2i(-240, -148, 617, 405)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	# Static initial terrain is identical; all subsequent dynamic AABB
	# collisions still run through block_bounds and increment revision.
	# Regenerate and rerun tests/navigation_base_0492.gd when terrain rules
	# or City geometry constants change. Reference remains executable.
	if use_reference_mask or BaseMask.RUNS.size() % 4 != 0:
		_build_reference_mask()
		return
	for i in range(0,BaseMask.RUNS.size(),4):
		var bounds := Rect2i(BaseMask.RUNS[i],BaseMask.RUNS[i+1],BaseMask.RUNS[i+2],BaseMask.RUNS[i+3])
		if bounds.size.x <= 0 or bounds.size.y <= 0 or not grid.region.encloses(bounds):
			_build_reference_mask()
			return
		grid.fill_solid_region(bounds,true)
	catalog_mask_valid = true

func _build_reference_mask():
	for x in range(-240, 377):
		for z in range(-148, 257):
			var cell = Vector2i(x, z)
			var v = Vector2(cell) / 4
			var ax = absf(v.x)
			if v.y < -4.25 or (ax > 29 and v.y < 6.5):
				var open = ax <= 31.25 and (absf(v.y + 20) <= 1 or absf(v.y + 28) <= 1)
				if v.y <= -28 and ax <= 1.35 or v.y <= -32 and ax <= 8: open = true
				if ax > 29 and ax <= 31.25 and v.y >= -20 and v.y <= 5.75: open = v.y > -4.75 or v.y < -10.75 or ax >= 30
				if v.y <= -20 and v.y >= -28 and (ax <= 0.9 or absf(ax - 17) <= 0.9): open = true
				if v.y >= -20 and v.y <= -13 and (ax <= 1.25 or absf(ax - 17) <= 1.25): open = true
				if absf(v.y + 13) <= 1 and v.x >= -28 and v.x <= 31: open = true
				if v.y >= -13 and v.y < -4.25 and ax <= 1.25: open = true
				grid.set_point_solid(cell, not open)
				continue
			if v.x < -28 and v.y >= 26 or v.x < -29:
				var bank = (v.y >= 22.75 and v.y < 26) or (v.y >= 44.75 and v.y <= 47.5)
				var bridge = absf(v.x + 56) <= 1.5 and v.y >= 26 and v.y < 44.75
				grid.set_point_solid(cell, not (bank or bridge))
				continue
			if v.x > 28 and v.y >= 26:
				var blocked = absf(v.y - City.trail(v.x)) > 5.5
				if v.x < 31 and v.y > 61.5: blocked = true
				if absf(v.x - 66) < 2.5 and absf(v.y - 51) < 1.4: blocked = true
				if v.x > 87 and v.y < 56.5: blocked = true
				grid.set_point_solid(cell, blocked)
				continue
			if v.x > 29:
				grid.set_point_solid(cell)
				continue
			if v.y >= 26:
				var blocked = v.y < 44 and absf(ax - 21) > 1.55
				if v.y >= 44:
					blocked = ax > 28 or (v.y > 61.5 and absf(ax - 16) > 5) or (v.y > 56 and v.y < 59 and absf(ax - 7) < 4)
					if v.y >= 55.6 and v.y <= 56.8 and absf(v.x - 16) < 3.4: blocked = true
					if absf(v.y - 58) < 1 and (absf(ax - 12) < 1 or absf(ax - 20) < 1): blocked = true
					if v.y > 63 and absf(ax - 24) < 1: blocked = true
					if v.y < 45 and absf(ax - 21) > 1.55: blocked = true
				grid.set_point_solid(cell, blocked)
				continue
			if v.y >= 6.5 and v.y <= 11:
				var closed = true
				for xwalk in City.CROSSINGS:
					if absf(v.x - xwalk) <= 0.88: closed = false
				grid.set_point_solid(cell, closed)
				continue
			if v.y > 11:
				var closed = false
				if ax < 9:
					closed = Vector2(v.x / 4.35, (v.y - 19) / 2.95).length() < 1
					for tree in City.TREES:
						if v.distance_to(tree) < 0.78: closed = true
					if absf(ax - 5.6) < 0.55 and absf(v.y - 16) < 1.5: closed = true
				else:
					for id in City.SHOPS:
						var dx = absf(v.x - City.PLACES[id][1].x)
						if dx < 4.5 and v.y >= 14.5 and v.y <= 21.5:
							if dx > 3.5 or v.y > 19 or (v.y < 15.5 and dx > 1) or (dx > 2.65 and v.y > 16): closed = true
				grid.set_point_solid(cell, closed)
				continue
			var wall = (absf(v.y - 1) < 0.75 and absf(ax - 6) > 0.5 and ax >= 2 and ax <= 10) or v.y <= 1.5 and (absf(ax - 2.1) < 0.55 or absf(ax - 9.9) < 0.55)
			var fountain = v.distance_to(Vector2(0, -2)) < 2
			var bench = ax < 2 and absf(v.y - 4) < 0.85
			var counter = absf(v.x + 7) < 2.5 and v.y < -1.75
			var table = v.distance_to(Vector2(-3.5, -1.8)) < 1.26
			var bed = absf(v.x - 7) < 2 and v.y < -1.5
			var trees = absf(v.y - 5) < 0.7 and (absf(ax - 3) < 0.7 or absf(ax - 9) < 0.7)
			var appliances = (v.x > 2 and v.x < 5.4 and v.y < -3.0) or (v.x > 8.55 and v.x < 10 and v.y < -1)
			grid.set_point_solid(cell, (absf(ax - 12) < 0.7 and absf(v.y - 5) < 0.7) or (absf(ax - 5) < 0.5 and v.y > 5.25) or appliances or wall or fountain or bench or counter or table or bed or trees)

func nearest(v):
	var cell := Vector2i((v * 4).round())
	if grid.region.has_point(cell) and not grid.is_point_solid(cell): return cell
	# Search expanding square borders around the closest cell in the region.
	# An unexplored cell can only lie in one of four disjoint exterior strips;
	# their exact Euclidean distance bound proves when the winner is final.
	# Strict inequality and x-major/z-min tie handling retain the old route.
	if absi(cell.x) > 1000000 or absi(cell.y) > 1000000:
		return _nearest_full_scan(cell)
	var lo: Vector2i = grid.region.position
	var hi: Vector2i = grid.region.end - Vector2i.ONE
	var center := Vector2i(clampi(cell.x,lo.x,hi.x),clampi(cell.y,lo.y,hi.y))
	if not grid.is_point_solid(center): return center
	var max_radius := maxi(maxi(center.x-lo.x,hi.x-center.x),maxi(center.y-lo.y,hi.y-center.y))
	var best := Vector2i.ZERO
	var dist := INF
	var dx0 := cell.x-center.x
	var dz0 := cell.y-center.y
	for radius in range(1,max_radius+1):
		for side in 4:
			var horizontal := side < 2
			# Corners belong to horizontal edges only.
			var fixed := (center.y if horizontal else center.x) + (radius if side % 2 == 1 else -radius)
			var low_fixed := lo.y if horizontal else lo.x
			var high_fixed := hi.y if horizontal else hi.x
			if fixed < low_fixed or fixed > high_fixed: continue
			var middle := center.x if horizontal else center.y
			var reach := radius if horizontal else radius-1
			var low := maxi(lo.x if horizontal else lo.y,middle-reach)
			var high := mini(hi.x if horizontal else hi.y,middle+reach)
			for varying in range(low,high+1):
				var candidate := Vector2i(varying,fixed) if horizontal else Vector2i(fixed,varying)
				if grid.is_point_solid(candidate): continue
				var diff := candidate.distance_squared_to(cell)
				if diff < dist or (diff == dist and (candidate.x < best.x or (candidate.x == best.x and candidate.y < best.y))):
					dist = float(diff)
					best = candidate
		var lower := INF
		if center.x-radius > lo.x:
			var dx := cell.x-(center.x-radius-1)
			lower = minf(lower,float(dx*dx+dz0*dz0))
		if center.x+radius < hi.x:
			var dx := cell.x-(center.x+radius+1)
			lower = minf(lower,float(dx*dx+dz0*dz0))
		if center.y-radius > lo.y:
			var dz := cell.y-(center.y-radius-1)
			lower = minf(lower,float(dz*dz+dx0*dx0))
		if center.y+radius < hi.y:
			var dz := cell.y-(center.y+radius+1)
			lower = minf(lower,float(dz*dz+dx0*dx0))
		if dist < lower: return best
	return best

# Preserve existing semantics for pathological coordinates outside the
# integer-safe bounded-distance search; ordinary locations never hit this.
func _nearest_full_scan(cell: Vector2i) -> Vector2i:
	var best := Vector2i.ZERO
	var dist = INF
	for x in range(-240, 377):
		for z in range(-148, 257):
			var d := Vector2i(x, z)
			var diff = d.distance_squared_to(cell)
			if diff < dist and not grid.is_point_solid(d):
				dist = diff
				best = d
	return best

func target(p):
	if p.has("tx"): return nearest(Vector2(p.tx, p.tz) / 4)
	if p.place == "home": return nearest(City.PLACES.home[1])
	if p.place in City.NORTH or p.place == "gallery" or p.place in City.LINES or p.place in City.LINES.values(): return nearest(City.PLACES[p.place][1])
	var x = (int(p.id) - 1) % 5
	var center = City.PLACES.get(p.place, City.PLACES.square)[1]
	return nearest(center + Vector2([0, -1, 1, -2, 2][x], 0))

static func floor_y(z, x = 0):
	if x > 28 and z > 45:
		return 0.1 + clampf(z - 48, 0, 8) * 0.25 + City.ridge(x)
	return 0.1 + clampf(z - 48, 0, 8) * 0.25

func ground_hit(origin, dir):
	var prev = origin
	var above = prev.y - floor_y(prev.z, prev.x)
	for i in range(1, 241):
		var pos = origin + dir * i * 0.5
		var gap = pos.y - floor_y(pos.z, pos.x)
		if above >= 0 and gap <= 0:
			return prev.lerp(pos, above / maxf(1e-05, above - gap))
		prev = pos
		above = gap
	return null

func point(cell):
	return Vector3(cell.x * 0.25, floor_y(cell.y * 0.25, cell.x * 0.25), cell.y * 0.25)

func route(start, goal):
	var cells = grid.get_id_path(nearest(Vector2(start.x, start.z)), goal)
	var path = []
	for i in range(1, cells.size()):
		if cells[i].x in [120, 216, 276, 348] or cells[i].y in [192, 224] or i == cells.size() - 1 or cells[i] - cells[i - 1] != cells[i + 1] - cells[i]:
			path.append(point(cells[i]))
	return path



const MARGIN = 0.48
func index_scene(node):
	if node.has_meta("fx") or node.has_meta("mobile") or node.has_meta("door"): return

	if node is MeshInstance3D and (node.mesh is BoxMesh or node.mesh is CylinderMesh):
		if absf(node.global_transform.basis.z.y) < 0.001:
			block_bounds(node.global_transform * node.mesh.get_aabb())
	for child in node.get_children(): index_scene(child)

func block_bounds(box):
	var v = box.get_center()
	var ground = floor_y(v.z, v.x)
	if box.end.y <= ground + 0.14 or box.position.y >= ground + 1.94: return
	var lo = Vector2i(ceil((box.position.x - MARGIN) * 4), ceil((box.position.z - MARGIN) * 4))
	var hi = Vector2i(floor((box.end.x + MARGIN) * 4), floor((box.end.z + MARGIN) * 4))
	var area = Rect2i(lo, hi - lo + Vector2i.ONE).intersection(grid.region)
	for x in range(area.position.x, area.end.x):
		for z in range(area.position.y, area.end.y):
			var cell := Vector2i(x,z)
			if not grid.is_point_solid(cell):
				grid.set_point_solid(cell)
				if revision < CATALOG_DELTA_LIMIT:
					catalog_blocked.append(cell.x)
					catalog_blocked.append(cell.y)
				revision += 1


func catalog_fingerprint() -> String:
	# Any untracked grid edit signalled by revision must disable the catalog.
	if not catalog_mask_valid or catalog_blocked.size() != revision*2 or grid.is_dirty(): return ""
	if grid.region != Rect2i(-240,-148,617,405) or grid.diagonal_mode != AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES or grid.default_compute_heuristic != AStarGrid2D.HEURISTIC_EUCLIDEAN or grid.default_estimate_heuristic != AStarGrid2D.HEURISTIC_EUCLIDEAN or grid.cell_shape != AStarGrid2D.CELL_SHAPE_SQUARE or grid.jumping_enabled or grid.cell_size != Vector2.ONE or grid.offset != Vector2.ZERO: return ""
	var hash_ctx := HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(PackedInt32Array(BaseMask.RUNS).to_byte_array())
	if hash_ctx.finish().hex_encode() != CATALOG_BASE_RUNS_SHA256: return ""
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(("%s/%s/%d" % [str(Engine.get_version_info().get("hash","")),BaseMask.MASK_SHA256,revision]).to_utf8_buffer())
	hash_ctx.update(catalog_blocked.to_byte_array())
	return hash_ctx.finish().hex_encode()
