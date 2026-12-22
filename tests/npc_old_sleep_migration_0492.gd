extends SceneTree
const Old=preload("res://../tests/npc_night_reference_0491.gd")
const Life=preload("res://npc_life_047.gd")
const Routes=preload("res://npc_routes_047.gd")
const Roads=preload("res://paths.gd")
const City=preload("res://city.gd")
func _initialize():
	var roads:=Roads.new()
	var routes:=Routes.new()
	var world:Dictionary={}
	Old.ensure(world,480,176,true)
	var ctx:Dictionary={
		"route_capacity":func(f,t,id,r0,r1,s0,s1):return routes.duration(f,t,roads,id,r0,r1,s0,s1),
		"route_minutes_for":func(f,t,id,r0,r1,s0,s1):return routes.duration(f,t,roads,id,r0,r1,s0,s1)}
	for m in range(485,1621,5): Old.step(world,m,ctx)
	var before:=0
	var old_contracts:Dictionary={}
	for id in world.npc_047.agents:
		var a:Dictionary=world.npc_047.agents[id]
		if a.task=="sleep" and a.phase=="active":before+=1
		old_contracts[id]=[int(a.cash),int(a.paid_day),a.schedule.duplicate(),a.task,int(a.eta)]
	print("OLD sleeping=",before)
	world.npc_047=JSON.parse_string(JSON.stringify(world.npc_047))
	if not Life.valid(world.npc_047): quit(2);return
	var woken:=0
	for m in range(1625,1681,5):
		Life.step(world,m,ctx)
		var public:Dictionary={}
		for place in City.PLACES:
			for id in routes.snapshot(world,{"place":place},m,roads):public[id]=true
		for id in public:
			var a:Dictionary=world.npc_047.agents[id]
			if old_contracts[id][3]=="sleep":
				if m-int(old_contracts[id][4])<360:
					print("FAIL early old sleeper woke at ",m," (started ",old_contracts[id][4],")")
					quit(3);return
		woken=maxi(woken,public.size())
		print("MIGRATION minute=",m," public=",public.size())
	if woken<3 or world.npc_047.agents.size()!=176:quit(4);return
	print("PASS old 0491 world migrated without prematurely waking sleepers")
	quit(0)

