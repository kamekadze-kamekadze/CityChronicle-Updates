extends RefCounted
## Render-only steering over host routes. This never changes a resident's goal,
## arrival/queue state, or position used for financial and work authority.
const CLEARANCE := 0.55
const MAX_SHIFT := 0.65
const BUCKET_SIZE := 1.25
const BUCKET_BUDGET := 6
const ITERATIONS := 2
const EDGE_STEP := 0.12
var offsets: Dictionary = {}

func clear() -> void:
	offsets.clear()

static func passable(base: Vector2, target: Vector2, grid: AStarGrid2D) -> bool:
	var steps := maxi(1,ceili(base.distance_to(target)/EDGE_STEP))
	var prev := Vector2i((base*4).round())
	for step in range(1,steps+1):
		var cell := Vector2i((base.lerp(target,float(step)/steps)*4).round())
		if not grid.region.has_point(cell) or grid.is_point_solid(cell): return false
		if cell.x != prev.x and cell.y != prev.y:
			var x := Vector2i(cell.x,prev.y)
			var y := Vector2i(prev.x,cell.y)
			if not grid.region.has_point(x) or not grid.region.has_point(y) or grid.is_point_solid(x) or grid.is_point_solid(y): return false
		prev = cell
	return true

static func steer(base: Vector2, pos: Vector2, push: Vector2, grid: AStarGrid2D) -> Vector2:
	var target := base + (pos+push-base).limit_length(MAX_SHIFT)
	if passable(base,target,grid) and passable(pos,target,grid): return target
	# Not through the wall. Try the tangent or opposite passing lane.
	for way: Vector2 in [Vector2(push.x,0),Vector2(0,push.y),-push]:
		if way.is_zero_approx(): continue
		target = base + (pos+way-base).limit_length(MAX_SHIFT)
		if passable(base,target,grid) and passable(pos,target,grid): return target
	return pos

static func bucket(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x/BUCKET_SIZE),floori(point.y/BUCKET_SIZE))

## Samples are [stable id, route position, velocity, pinned].
func solve(samples: Array, grid: AStarGrid2D, dt: float) -> Dictionary:
	var positions := {}
	var relax := exp(-clampf(dt,0.0,0.25)*6.0)
	for row: Array in samples:
		var origin: Vector2 = row[1]
		var offset: Vector2 = offsets.get(row[0],Vector2.ZERO)
		var pos := origin+offset*relax
		positions[row[0]] = origin if row[3] or offset.length_squared() < 0.000004 or not passable(origin,pos,grid) else pos
	for _pass in range(ITERATIONS):
		var cells := {}
		for i in range(samples.size()):
			var cell := bucket(positions[samples[i][0]])
			if not cells.has(cell): cells[cell] = []
			if cells[cell].size() < BUCKET_BUDGET: cells[cell].append(i)
		for i in range(samples.size()):
			var a: Array = samples[i]
			var center := bucket(positions[a[0]])
			for x in range(-1,2):
				for y in range(-1,2):
					var indices = cells.get(center+Vector2i(x,y))
					if indices == null: continue
					for j: int in indices:
						if j >= i: continue
						var b: Array = samples[j]
						if a[3] and b[3]: continue
						var pa: Vector2 = positions[a[0]]
						var pb: Vector2 = positions[b[0]]
						var delta := pa-pb
						if delta.length_squared() > 1.21: continue
						var rel: Vector2 = a[2]-b[2]
						var approach := clampf(-delta.dot(rel)/rel.length_squared(),0.0,0.24) if rel.length_squared() > 0.01 else 0.0
						var future := delta + rel*approach
						var distance := minf(delta.length(),future.length()+approach*0.35)
						if distance >= CLEARANCE: continue
						var direction := delta.normalized()
						if delta.length_squared() < 0.0025 or (approach > 0.05 and absf(delta.normalized().dot(rel.normalized())) > 0.7):
							var axis: Vector2 = rel if rel.length_squared() > 0.01 else a[2]
							if axis.length_squared() < 0.01: axis = Vector2.RIGHT if int(a[0]) > int(b[0]) else Vector2.LEFT
							direction = Vector2(axis.y,-axis.x).normalized()
						var separation := direction*(CLEARANCE-distance)
						if not a[3]: positions[a[0]] = steer(a[1],pa,separation*(1.0 if b[3] else 0.5),grid)
						if not b[3]: positions[b[0]] = steer(b[1],pb,-separation*(1.0 if a[3] else 0.5),grid)
	offsets.clear()
	for row: Array in samples:
		offsets[row[0]] = positions[row[0]]-row[1]
	return positions
