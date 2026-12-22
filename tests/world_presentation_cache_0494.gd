extends SceneTree
const Paths=preload("res://paths.gd")
const Cache=preload("res://world_presentation_0494.gd")
func _initialize():
	var r=Paths.new()
	var cache=Cache.new()
	var p:Dictionary={"id":1,"place":"square"}
	# Locate an actual blocked cell close to a walkable area; target() must
	# use exact nearest and the bounded cache must preserve the exact answer.
	var blocked:=Vector2i.ZERO
	for x in range(-20,20):
		for y in range(-20,20):
			var cell=Vector2i(x,y)
			if r.grid.is_point_solid(cell):
				blocked=cell
				break
		if blocked!=Vector2i.ZERO:break
	p.tx=blocked.x;p.tz=blocked.y
	var expected:=Vector2i(r.target(p))
	var before=[];var after=[]
	for rep in 3:
		var start:=Time.get_ticks_usec()
		for i in 100:assert(r.target(p)==expected)
		before.append(Time.get_ticks_usec()-start)
		start=Time.get_ticks_usec()
		for i in 100:assert(cache.target(r,p)==expected)
		after.append(Time.get_ticks_usec()-start)
	var first_misses:int=cache.misses
	p.tx+=1
	assert(cache.target(r,p)==r.target(p) and cache.misses==first_misses+1)
	r.block_bounds(AABB(Vector3(15,0,10),Vector3(1,2,1)))
	assert(cache.target(r,p)==r.target(p) and cache.misses==first_misses+2)
	for i in 100:
		p.id=i
		assert(cache.target(r,p)==r.target(p))
	assert(cache.goals.size()<=cache.MAX_GOALS)
	var estate={"one":{"owner":1,"furniture":[1,2,3]}}
	assert(cache.refresh_needed(["square",0,estate]))
	assert(not cache.refresh_needed(["square",0,estate.duplicate(true)]))
	estate.one.furniture.append(4)
	assert(cache.refresh_needed(["square",0,estate]))
	assert(not cache.refresh_needed(["square",0,estate]))
	cache.clear()
	assert(cache.refresh_needed(["square",0,estate]))
	print("PASS world presentation exact route revision & detached estate signature. 100 targets us old=",before," cached=",after)
	quit()
