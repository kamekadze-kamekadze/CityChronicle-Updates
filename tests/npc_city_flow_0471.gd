extends SceneTree
const Life = preload("res://npc_life_047.gd")
const Routes = preload("res://npc_routes_047.gd")
const Capacity = preload("res://npc_capacity_0471.gd")
const Roads = preload("res://paths.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",label)

func _initialize() -> void:
	var roads := Roads.new()
	var routes := Routes.new()
	var agent := Life.profile(3,{},600)
	agent.place = "square"
	agent.target = "cafe"
	agent.from = "square"
	agent.phase = "travel"
	agent.task = "order"
	agent.point_slot = 1
	agent.start = 600
	agent.eta = 605
	var a := routes.entrance("cafe",roads,3,0,1) as Vector2i
	check(routes.duration("square","cafe",roads,3,0,0,-1,1) > 0,"initial cached route")
	roads.grid.set_point_solid(a)
	roads.revision += 1
	check(routes.duration("square","cafe",roads,3,0,0,-1,1)==-1,"cached route invalidated when spot blocked")
	var blocked := {"npc_047":{"version":1,"minute":600,"agents":{"3":agent}}}
	var ctx := {"route_capacity":func(f,t,id,r0,r1,s0,s1): return routes.duration(f,t,roads,id,r0,r1,s0,s1), "cafe_available":true}
	Life.step(blocked,605,ctx)
	check(agent.place == "square" and agent.task != "order" and not agent.has("order_id"),"blocked arrival cannot enter closed route")
	var paired := {}
	Life.ensure(paired,600,2)
	for k in paired.npc_047.agents:
		var r: Dictionary = paired.npc_047.agents[k]
		r.place = "square"
		r.task = "social"
		r.phase = "active"
		r.is_inside = false
		r.point_slot = 6+int(k)
		r.place_point_slot = r.point_slot
		r.until = 630
	var view := routes.snapshot(paired,{"place":"square"},605,roads)
	check(view.size()==2 and view["0"][15]=="talk" and view["1"][15]=="talk" and is_equal_approx(absf(view["0"][16]-view["1"][16]),PI),"paired residents face each other")
	var seats := {}
	Life.ensure(seats,600,6)
	var book := {}
	for k in seats.npc_047.agents:
		var r: Dictionary = seats.npc_047.agents[k]
		r.place = "park"
		r.task = "rest"
		r.phase = "active"
		r.is_inside = false
		var free := Capacity.vacancies(book,"rest","park",false,int(k))
		if not free.is_empty():
			r.point_slot = free[0]
			r.place_point_slot = free[0]
			Capacity.reserve(book,r,1)
		else: r.task = "leisure"
	var v := routes.snapshot(seats,{"place":"park"},605,roads)
	check(v.values().filter(func(row):return row[15]=="sit").size()==4,"four physical bench seats, overflow not seated")
	var world := {}
	Life.ensure(world,480,176)
	var counters := {}
	var peak := 0
	var ticks := []
	var initial := Time.get_ticks_usec()
	for m in range(485,3*1440+1,5):
		var begin := Time.get_ticks_usec()
		Life.step(world,m,{"cafe_available":true,"cafe_owner":4,"cafe_price":275})
		ticks.append((Time.get_ticks_usec()-begin)/1000.0)
		if m%30!=0: continue
		var count := {}
		var workers := 0
		var sleepers := 0
		for r in world.npc_047.agents.values():
			if r.task == "sleep" and r.phase == "active": sleepers += 1
			if r.task == "work" and r.phase == "active": workers += 1
			if r.task in ["order","eat_cafe"]: count[r.target] = int(count.get(r.target,0))+1
			if r.task == "order" and r.phase=="active" and int(r.until)<=m: check(false,"expired order left active")
		peak = maxi(peak,int(count.get("cafe",0)))
		if m<1440: counters[str(m)] = [workers,sleepers,int(count.get("cafe",0))]
	ticks.sort()
	check(peak <= 6 and peak>=3 and world.npc_047.agents.size()==176,"176 residents over three nights without queue overflow")
	check(Life.valid(JSON.parse_string(JSON.stringify(world.npc_047))),"long running city state survives serialization")
	check(counters.values().any(func(r):return r[0]>20) and counters.values().any(func(r):return r[1]>100),"mass shift and night activity reached")
	print("ACTIVITY ",JSON.stringify(counters))
	print("PERF ",JSON.stringify({"ticks":ticks.size(),"median_ms":ticks[ticks.size()/2],"p95_ms":ticks[ceili(ticks.size()*0.95)-1],"peak_cafe":peak,"elapsed_ms":(Time.get_ticks_usec()-initial)/1000.0}))
	if failures==0: print("PASS blocked-route recovery, real bench slots, paired facing, mass shifts and 176 residents over 3 nights")
	quit(failures)
