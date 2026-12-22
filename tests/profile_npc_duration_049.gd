extends SceneTree
const Routes=preload("res://npc_routes_047.gd")
const Roads=preload("res://paths.gd")
const NpcLife=preload("res://npc_life_047.gd")
func percentile(values:Array, q:float)->float:
	var sorted=values.duplicate()
	sorted.sort()
	return float(sorted[clampi(ceili(sorted.size()*q)-1,0,sorted.size()-1)])
func _initialize():
	var roads:=Roads.new()
	var routes:=Routes.new()
	var w:Dictionary={}
	NpcLife.ensure(w,480,176)
	var context={"cafe_available":true,"cafe_owner":4,"cafe_price":275,"route_capacity":func(f,t,id,r0,r1,s0,s1): return routes.duration(f,t,roads,id,r0,r1,s0,s1)}
	var times:Array=[]
	var start:=Time.get_ticks_usec()
	for minute in range(485,2401,5):
		var t:=Time.get_ticks_usec()
		NpcLife.step(w,minute,context)
		times.append((Time.get_ticks_usec()-t)/1000.0)
		# Repeated actual motion sample and upcoming route projection.
		routes.snapshot(w,{"place":"square"},minute,roads)
		routes.snapshot(w,{"place":"park"},minute,roads)
	var phase_ms:=(Time.get_ticks_usec()-start)/1000.0
	var state_hash:=JSON.stringify(w,"",true,true).sha256_text()
	var requests:Array=[]
	for i in range(40):
		for c in [["yard","cafe",17,6,0,-1,1],["market","park",9,0,0,-1,18],["square","clinic",4,0,0,-1,-1]]:
			requests.append(c)
	var pressure:Array=[]
	for x in requests:
		# Explicitly exercise cold geometry even when repeat scalar estimates
		# are available. This isn't the normal simulation FPS test.
		routes.cache.clear();routes.route_keys.clear()
		var t:=Time.get_ticks_usec()
		var _d:=routes.duration(x[0],x[1],roads,x[2],x[3],x[4],x[5],x[6])
		pressure.append((Time.get_ticks_usec()-t)/1000.0)
	print("NPC_PROFILE ",JSON.stringify({"ticks":times.size(),"npc_count":w.npc_047.agents.size(),"state_hash":state_hash,"simulation_p50_ms":percentile(times,.5),"simulation_p95_ms":percentile(times,.95),"simulation_max_ms":times.max(),"elapsed_ms":phase_ms,"forced_geometry_eviction_p50_ms":percentile(pressure,.5),"forced_geometry_eviction_p95_ms":percentile(pressure,.95),"forced_geometry_eviction_requests":pressure.size()}))
	quit(0)
