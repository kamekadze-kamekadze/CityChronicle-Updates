extends SceneTree
const Host=preload("res://host.gd")
const Paths=preload("res://paths.gd")
func _initialize():run.call_deferred()
func percentile(v:Array,p:float)->float:
	var a:=v.duplicate()
	a.sort()
	return a[maxi(0,ceili(a.size()*p)-1)]
func run():
	var shared=Paths.new()
	shared.block_bounds(AABB(Vector3(15,0,10),Vector3(1,2,1)))
	assert(shared.revision>0)
	var measurements:Array=[]
	var reuse:=OS.get_cmdline_user_args().has("reuse")
	var script=load("res://host.gd")
	for i in 12:
		var t:=Time.get_ticks_usec()
		var host
		if reuse:
			host=script.new(shared)
		else:
			host=Host.new()
			host.roads=shared
		var elapsed:=Time.get_ticks_usec()-t
		assert(host.roads==shared and host.roads.grid==shared.grid and host.roads.revision==shared.revision)
		if i>=2:measurements.append(elapsed)
	assert(Host.new().roads.grid!=shared.grid)
	print("492_HOST_GRID ",JSON.stringify({"mode":"reuse" if reuse else "discarded_grid","n":measurements.size(),"p50_us":percentile(measurements,.5),"p95_us":percentile(measurements,.95),"max_us":measurements.max(),"samples":measurements}))
	quit()
