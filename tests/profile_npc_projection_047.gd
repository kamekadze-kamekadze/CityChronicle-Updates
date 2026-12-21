extends SceneTree
const Routes = preload("res://npc_routes_047.gd")
const Roads = preload("res://paths.gd")
const Life = preload("res://npc_life_047.gd")
const PLACES := ["yard","linden","cafe","market","park","bakery","square","bank","clinic","orchard","birch"]
func _initialize():
	var grid := Roads.new()
	var routes := Routes.new()
	var results := []
	for count in [10,25,50,100,176,200]:
		var world := {}
		Life.ensure(world,480,count)
		for i in count:
			var a: Dictionary = world.npc_047.agents[str(i)]
			a.phase = "travel"
			a.task = "work"
			a.place = PLACES[posmod(i*13,PLACES.size())]
			a.from = a.place
			a.target = PLACES[posmod(i*3+1,PLACES.size())]
			a.start = 700
			a.eta = 700+maxi(1,routes.duration(a.place,a.target,grid,i))
			a.is_inside = false
		var actor := {"place":"square","tx":8,"tz":8}
		for j in 12: routes.snapshot(world,actor,708.0+j*0.125,grid)
		var values: Array[int] = []
		var max_rows := 0
		var max_json := 0
		var static_before := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		for j in 128:
			var start := Time.get_ticks_usec()
			var rows := routes.snapshot(world,actor,708.0+j*0.125,grid)
			values.append(Time.get_ticks_usec()-start)
			max_rows = maxi(max_rows,rows.size())
			max_json = maxi(max_json,JSON.stringify(rows).to_utf8_buffer().size())
		values.sort()
		var m := {"agents":count,"samples":values.size(),"median_us":values[values.size()/2],"p95_us":values[ceili(values.size()*0.95)-1],"max_rows":max_rows,"max_json_bytes":max_json,
			"path_cache":routes.cache.size(),"static_start":static_before,"static_end":int(Performance.get_monitor(Performance.MEMORY_STATIC))}
		results.append(m)
	print("PASS NPC projection benchmark ",JSON.stringify(results))
	quit()
