extends SceneTree
const Life=preload("res://npc_life_047.gd")
const Routes=preload("res://npc_routes_047.gd")
const Roads=preload("res://paths.gd")
const City=preload("res://city.gd")
const Capacity=preload("res://npc_capacity_0471.gd")
var failures:=0
func check(ok:bool, message:String):
	if not ok:
		failures += 1
		print("FAIL ",message)
func _initialize():
	var roads:=Roads.new()
	var routes:=Routes.new()
	var world:Dictionary={}
	Life.ensure(world,480,176,true)
	var context := {
		"route_capacity": func(f,t,id,r0,r1,s0,s1): return routes.duration(f,t,roads,id,r0,r1,s0,s1),
		"route_minutes_for": func(f,t,id,r0,r1,s0,s1): return routes.duration(f,t,roads,id,r0,r1,s0,s1)}
	var migration:Dictionary={}
	Life.ensure(migration,1600,176)
	var wakeable:=0
	for a in migration.npc_047.agents.values():
		a.task="sleep"; a.phase="active"; a.is_inside=true; a.eta=1240; a.start=1240; a.until=1900
		if Life.early_wake(a)>=0 and Life.early_wake(a)<=165:
			a.needs.energy=5; a.needs.social=95; a.needs.rest=70; a.needs.comfort=20
			wakeable+=1
	check(wakeable>=8,"multiple eligible long-sleep migrants")
	Life.step(migration,1605,context)
	var claims:Dictionary={}
	var migrated:=0
	for a in migration.npc_047.agents.values():
		if a.task=="sleep":continue
		migrated+=1
		var place:=Capacity.claim_key(a)
		var pool:=Capacity.pool(str(a.task),place,false)
		if pool.is_empty() or int(a.get("point_slot",-1))<0:continue
		var claim:="%s/%d"%[place,int(a.point_slot)]
		check(not claims.has(claim),"simultaneous legacy wakes never double-book "+claim)
		claims[claim]=true
	check(migrated>=8 and claims.size()>=3,"real capacity reservations after long-sleep migration")
	var identity:Dictionary={}
	for key in world.npc_047.agents:
		var a:Dictionary=world.npc_047.agents[key]
		identity[key]=[int(a.id),a.name,a.surname,int(a.schedule.start),int(a.schedule.end),int(a.schedule.days),int(a.schedule.wake),int(a.schedule.bed),a.job,a.work]
	var night_min:=176
	var day_peak:=0
	var traveling_night:=0
	var fast_tested:=false
	for m in range(485,8*1440+1,5):
		Life.step(world,m,context)
		if m%180!=0: continue
		var public:Dictionary={}
		for place in City.PLACES:
			for id in routes.snapshot(world,{"place":place},m,roads):
				public[id]=true
		var sleeping:=0
		var outdoors:=0
		var traveling:=0
		for id in world.npc_047.agents:
			var a:Dictionary=world.npc_047.agents[id]
			check(identity[id]==[int(a.id),a.name,a.surname,int(a.schedule.start),int(a.schedule.end),int(a.schedule.days),int(a.schedule.wake),int(a.schedule.bed),a.job,a.work],"persistent ID/contract %s"%id)
			if a.task=="sleep" and a.phase=="active": sleeping+=1
			if a.phase=="travel": traveling+=1
			if a.phase=="travel" or not a.is_inside: outdoors+=1
			if public.has(id):
				check(a.phase=="travel" or not a.is_inside,"no sleeping ghosts %s"%id)
		print("HOUR ",JSON.stringify({"t":m,"hour":posmod(m,1440)/60,"outside":outdoors,"sleeping":sleeping,"navigation":traveling,"actual_public":public.size()}))
		if m>=1440 and posmod(m,1440) in [0,180]:
			night_min=mini(night_min,public.size())
			traveling_night+=traveling
			check(public.size()>=3,"night streets not empty at %d, actual=%d"%[m,public.size()])
			check(sleeping>=80,"majority of residents naturally sleeping")
		elif posmod(m,1440) in [540,720,900]:
			day_peak=maxi(day_peak,public.size())
		if m==1620:
			var grouped:Dictionary=world.duplicate(true)
			var normal:Dictionary=world.duplicate(true)
			for tick in range(m+5,m+181,5): Life.step(normal,tick,context)
			for tick in range(m+15,m+181,15): Life.step(grouped,tick,context)
			check(JSON.stringify(normal,"",true)==JSON.stringify(grouped,"",true),"x1/x3 cadence preserves authoritative world")
			fast_tested=true
			world.npc_047=JSON.parse_string(JSON.stringify(world.npc_047))
			check(Life.valid(world.npc_047),"old save schema remains valid after reload")
	check(world.npc_047.agents.size()==176,"all 176 persistent IDs preserved")
	check(day_peak>night_min,"city naturally more populated by day")
	check(fast_tested,"grouped time stepping tested")
	check(traveling_night>0,"overnight residents actually navigate, not decoration")
	if failures==0: print("PASS day/night 176 persistent IDs, original contracts, route snapshots and serialization")
	quit(failures)

