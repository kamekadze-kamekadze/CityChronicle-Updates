extends SceneTree
const Paths=preload("res://paths.gd")
func _initialize():run.call_deferred()
func exhaustive(p, v:Vector2)->Vector2i:
	var cell=Vector2i((v*4).round())
	if p.grid.region.has_point(cell) and not p.grid.is_point_solid(cell):return cell
	var best=Vector2i.ZERO
	var dist=INF
	for x in range(-240,377):
		for z in range(-148,257):
			var d=Vector2i(x,z)
			var diff=d.distance_squared_to(cell)
			if diff<dist and not p.grid.is_point_solid(d):
				dist=diff
				best=d
	return best
func percentile(v:Array,p:float)->float:
	var a:=v.duplicate()
	a.sort()
	return a[maxi(0,ceili(a.size()*p)-1)]
func run():
	var p=Paths.new()
	var random:=RandomNumberGenerator.new()
	random.seed=492
	var points:Array[Vector2]=[Vector2(0,-2),Vector2(-60,-37),Vector2(94,64),Vector2(-70,80),Vector2(110,-50),Vector2(-1000,1000),Vector2(1000,-1000)]
	for i in 80:
		points.append(Vector2(random.randf_range(-65,99),random.randf_range(-41,68)))
	var fast: Array=[]
	var slow: Array=[]
	var blocked_count:=0
	for v in points:
		var cell:=Vector2i((v*4).round())
		var blocked:bool=not p.grid.region.has_point(cell) or p.grid.is_point_solid(cell)
		var t:=Time.get_ticks_usec()
		var a:Vector2i=p.nearest(v)
		var took:=Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		var b:Vector2i=exhaustive(p,v)
		var reference:=Time.get_ticks_usec()-t
		assert(a==b,"nearest mismatch %s %s %s"%[v,a,b])
		if blocked:
			fast.append(took);slow.append(reference);blocked_count+=1
	# Equal squared distances, lexicographic x-major tie breaking.
	p.grid.fill_solid_region(p.grid.region,true)
	for c in [Vector2i(-2,0),Vector2i(0,-2),Vector2i(0,2),Vector2i(2,0)]:p.grid.set_point_solid(c,false)
	assert(p.nearest(Vector2.ZERO)==Vector2i(-2,0))
	p.grid.set_point_solid(Vector2i(-2,0),true)
	assert(p.nearest(Vector2.ZERO)==Vector2i(0,-2))
	p.grid.fill_solid_region(p.grid.region,true)
	assert(p.nearest(Vector2.ZERO)==Vector2i.ZERO)
	print("492_NEAREST ",JSON.stringify({"samples":points.size(),"blocked":blocked_count,"candidate_p50_us":percentile(fast,.5),"candidate_p95_us":percentile(fast,.95),"candidate_max_us":fast.max(),"exhaustive_p50_us":percentile(slow,.5),"exhaustive_p95_us":percentile(slow,.95),"exhaustive_max_us":slow.max()}))
	quit()
