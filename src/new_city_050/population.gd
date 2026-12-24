extends Node3D
## Private district Host adapter: data lifetime is independent of the meshes.
const Life=preload("res://npc_life_047.gd")
const Residents=preload("res://residents.gd")
const Appearance=preload("res://character_appearance.gd")
const Body=preload("res://character_visual.gd")
const Paths=preload("res://new_city_050/population_paths.gd")
const COUNT:=100
const VIEW_DISTANCE:=62.0
const RETAINED:=6
const LOOKAHEAD:=7.0
const INITIAL_MINUTE:=720
const STOPS:=[Vector3(-15,0,5.25),Vector3(35,0,5.25)]
const CAFE_POS:=[Vector3(-19.4,.23,-14.45),Vector3(-17.2,.23,-14.45),Vector3(-19.4,.23,-12),Vector3(-17.8,.23,-11.85),Vector3(-18.9,.23,-10.3),Vector3(-17,.23,-9.9)]
var world:Dictionary={}
var profiles:Dictionary={}
var paths:=Paths.new()
var context:Dictionary
var sim_target:=0.0
var sim_usec:=0
var steps:=0
var visuals_usec:=0
var active:Dictionary={}
var pool:Dictionary={}
var samples:Dictionary={}
var last_focus:=Vector3.INF
var selection_left:=0.0
var time_now:=0.0
var target_ids:Array=[]
var logical_public:=0
var visible_count:=0
var draw_failures:Dictionary={}
var purchase_count:=0
var wage_count:=0
var transit
var trips:Dictionary={}
var completed_trips:=0
var interior:=""
var ready_for_residents:=false
var fx={"mode":"extreme","values":{"shadows":3}}
var backlog_rebased:=false
var ledger:Dictionary={}
var health:Dictionary={}
var before_counts:Dictionary={}
var observation_camera:Camera3D

func setup(plan, initial_minute:=INITIAL_MINUTE) -> void:
	if ready_for_residents:return
	paths.setup(plan)
	world={"players":{}}
	Life.ensure(world,initial_minute,COUNT,true)
	profiles=world.npc_047.agents
	sim_target=initial_minute
	for id in COUNT:
		ledger[id]={"purchases":0,"spent":0,"wages":0,"earned":0}
		health[id]=100.0
	context={"event":_on_event,"route_capacity":_duration}
	ready_for_residents=true

func set_transport(service) -> void:
	transit=service

func set_interior(room:String) -> void:
	interior=room
	selection_left=0.0

func _on_event(kind:String, a:Dictionary, _minute:int, amount:int) -> void:
	var l:Dictionary=ledger[int(a.id)]
	if kind=="purchase":
		purchase_count+=1;l.purchases+=1;l.spent+=amount
	elif kind=="wage":
		wage_count+=1;l.wages+=1;l.earned+=amount

func _duration(from:String,to:String,id:int,_old_room:int,_new_room:int,s0:int,s1:int) -> int:
	var a:Dictionary=profiles[str(id)]
	var p:=paths.anchor_for(a,from,s0)
	var q:=paths.anchor_for(a,to,s1)
	if p.is_equal_approx(q):
		return 5 if from!=to else 0
	return maxi(1,ceili(Paths.length_m(paths.path(p,q))/13.0))

func tick(delta:float,minute:float) -> void:
	if not ready_for_residents:return
	time_now+=maxf(0.0,delta)
	selection_left-=maxf(0.0,delta)
	sim_target=maxf(sim_target,minute)
	var m:=int(world.npc_047.minute)
	sim_usec=0
	if int(sim_target)<m+Life.STEP:return
	var start:=Time.get_ticks_usec()
	# At most one real five-minute Host step per render tick, even on time jumps.
	# No timings from catch-up are silently classified as steady benchmark windows.
	for id in trips:
		var a:Dictionary=profiles[str(id)]
		if a.phase=="travel" and transit.trip_state(id) in ["riding","waiting"]:
			a.eta=maxi(int(a.eta),m+Life.STEP*2)
			a.until=a.eta
	Life.step(world,m+Life.STEP,context)
	steps+=1
	samples.clear()
	selection_left=0
	# A lab-only health indicator; wellness is not a released Host save field.
	# It never changes Host cash/needs or injects new rules into the public game.
	for id in COUNT:
		var n:Dictionary=profiles[str(id)].needs
		var stress:float=maxf(0.0,(float(n.hunger)+float(n.thirst)+float(n.energy))/3.0-76.0)
		health[id]=clampf(float(health[id]) + (.06 if stress==0 else -stress*.008),0.0,100.0)
	sim_usec=Time.get_ticks_usec()-start

func _route(a:Dictionary) -> Dictionary:
	var id:=int(a.id)
	if not samples.has(id):
		var p:=paths.anchor_for(a,str(a.from),int(a.get("from_point_slot",-1)))
		var q:=paths.anchor_for(a,str(a.target),int(a.get("point_slot",-1)))
		var route:=paths.path(p,q)
		samples[id]={"path":route,"length":Paths.length_m(route),"origin":p,"destination":q}
	return samples[id]

func _at_minute()->float:
	return minf(sim_target,float(world.npc_047.minute)+Life.STEP)

func _time_ratio(a:Dictionary)->float:
	return clampf((_at_minute()-float(a.start))/maxf(1.0,float(a.eta)-float(a.start)),0.0,1.0)

func _travel(a:Dictionary) -> Vector3:
	var r:=_route(a)
	return Paths.sample(r.path,float(r.length)*_time_ratio(a))

func _consider_transit(a:Dictionary) -> void:
	# Only real, already travelling residents board; the vehicle owns seats/tickets.
	# Transit eligibility depends on the logical leg, never on camera visibility.
	var id:=int(a.id)
	if transit==null or not is_instance_valid(transit) or a.phase!="travel" or id%9!=0 or trips.has(id):return
	var r:=_route(a)
	var origin:=0 if r.origin.x<0 else 1
	var dest:=1-origin
	if (r.destination.x<0)==(r.origin.x<0) or float(r.length)<58 or absf(float(r.origin.x)-STOPS[origin].x)>37.0:return
	if not a.task in ["work","rest_home","meal_home","sleep","hygiene","leisure"]:return
	var approach:=paths.path(r.origin,STOPS[origin])
	var egress:=paths.path(STOPS[dest],r.destination)
	trips[id]={"origin":origin,"dest":dest,"kind":"taxi" if id%27==0 else "bus","phase":"approach","approach":approach,"egress":egress,"elapsed":0.0,"approach_m":Paths.length_m(approach),"egress_m":Paths.length_m(egress),"leg":int(a.start)}

func _tick_trips(dt:float)->void:
	if transit==null or not is_instance_valid(transit):return
	for id in COUNT:
		var a:Dictionary=profiles[str(id)]
		_consider_transit(a)
		if not trips.has(id):continue
		var t:Dictionary=trips[id]
		if t.phase=="finished":
			if a.phase!="travel" or int(a.start)!=int(t.leg):trips.erase(id)
			continue
		t.elapsed+=dt
		# Hold the actual logical trip until the last walking segment ends.
		a.eta=maxi(int(a.eta),int(world.npc_047.minute)+Life.STEP*2)
		a.until=a.eta
		match str(t.phase):
			"approach":
				if float(t.elapsed)*1.65>=float(t.approach_m) and transit.request_npc_trip(id,t.kind,t.origin,t.dest):
					t.phase="waiting";t.elapsed=0.0
			"waiting","riding":
				var state:String=transit.trip_state(id)
				if state=="arrived":
					transit.consume_arrival(id)
					t.phase="egress";t.elapsed=0.0
				elif state in ["waiting","riding"]:t.phase=state
			"egress":
				if float(t.elapsed)*1.65>=float(t.egress_m):
					t.phase="finished";a.eta=int(world.npc_047.minute)+Life.STEP;a.until=a.eta;completed_trips+=1

func _position(a:Dictionary)->Vector3:
	var id:=int(a.id)
	if a.phase=="travel":
		if not interior.is_empty():return Vector3.INF
		if trips.has(id):
			var t:Dictionary=trips[id]
			match str(t.phase):
				"approach":return Paths.sample(t.approach,float(t.elapsed)*1.65)
				"waiting":return STOPS[int(t.origin)]+Vector3((id%5-2)*.48,0,.45+float(id%3)*.43)
				"riding":return Vector3.INF # Seated inside a real vehicle, not walking beside it.
				"egress","finished":return Paths.sample(t.egress,float(t.elapsed)*1.65)
		return _travel(a)
	if a.place=="cafe" and a.task in ["work","eat_cafe","order"]:
		if interior!="cafe":return Vector3.INF
		var slot:=int(a.get("place_point_slot",id))
		return CAFE_POS[posmod(slot,2) if a.task=="work" else 2+posmod(slot,4)]
	if not interior.is_empty() or bool(a.is_inside):return Vector3.INF
	var p:=paths.anchor_for(a,str(a.place),int(a.get("place_point_slot",-1)))
	return Vector3.INF if absf(p.x)>=72 else p

func _select(focus: Vector3)->void:
	var near:Array=[]
	logical_public=0
	for id in COUNT:
		var p:=_position(profiles[str(id)])
		if not p.is_finite() or absf(p.x)>=72:continue
		logical_public+=1
		var d:=p.distance_squared_to(focus)
		if d<=VIEW_DISTANCE*VIEW_DISTANCE:near.append([d,id])
	near.sort_custom(func(a,b):return a[0]<b[0] if a[0]!=b[0] else a[1]<b[1])
	target_ids.clear()
	for row in near:target_ids.append(row[1])
	# Off-camera residents retain their logical position; only visuals are retired.
	for id in active.keys():
		if id in target_ids:continue
		var rec:Dictionary=active[id]
		active.erase(id);rec.actor.hide();rec.actor.process_mode=Node.PROCESS_MODE_DISABLED
		if pool.size()>=RETAINED:
			var first=pool.keys()[0];pool[first].actor.queue_free();pool.erase(first)
		pool[id]=rec

func _uniform(a:Dictionary)->String:
	return Residents.work_uniform(int(a.id),[a.place,"На работе",a.place,1.0]) if a.task=="work" and a.phase=="active" else ""

func _build(id:int,a:Dictionary,p:Vector3)->Dictionary:
	var u:=_uniform(a)
	if pool.has(id):
		var rec:Dictionary=pool[id]
		pool.erase(id)
		if rec.uniform==u:
			rec.actor.position=p;rec.actor.process_mode=Node.PROCESS_MODE_INHERIT;rec.actor.show()
			return rec
		rec.actor.queue_free()
	var look:=Appearance.decode(a.look,a.style,Appearance.DEFAULT_PALETTE,int(a.age))
	Appearance.work_clothes(look,u)
	var actor:=Node3D.new()
	actor.name="Resident_%03d"%id
	actor.set_meta("resident_id",id);actor.set_meta("person_name",str(a.name)+" "+str(a.surname))
	actor.set_meta("qa_professional_049",true);actor.set_meta("mobile",true)
	actor.scale=Appearance.body_scale(a.style)
	actor.position=p;add_child(actor)
	var vis:=Body.new()
	vis.setup(look,fx);vis.externally_managed=true;actor.add_child(vis)
	vis.refresh_now()
	if not vis.professional_active:
		actor.hide();actor.queue_free();draw_failures[id]="professional_asset_unavailable"
		return {}
	return {"actor":actor,"vis":vis,"uniform":u}

var previous_presentation_time:=0.0
func presentation_update(focus:Vector3) -> void:
	if not ready_for_residents:return
	var began:=Time.get_ticks_usec()
	_tick_trips(maxf(0,time_now-previous_presentation_time))
	previous_presentation_time=time_now
	if selection_left<=0 or not last_focus.is_finite() or last_focus.distance_squared_to(focus)>4:
		_select(focus);selection_left=.28;last_focus=focus
	var expensive:=false
	visible_count=0
	for id in target_ids:
		var a:Dictionary=profiles[str(id)]
		var p:=_position(a)
		if not p.is_finite() or absf(p.x)>=72:continue
		var rec:Dictionary=active.get(id,{})
		if rec.is_empty() or rec.uniform!=_uniform(a):
			if expensive or draw_failures.has(id) or not is_inside_tree() or not get_viewport().get_camera_3d():continue
			if not rec.is_empty():
				rec.actor.queue_free();active.erase(id)
			expensive=true;rec=_build(id,a,p)
			if rec.is_empty():continue
			active[id]=rec
		var actor:Node3D=rec.actor
		var was:=actor.position
		actor.position=p
		var motion:=p-was
		if motion.length_squared()>.0000001:actor.rotation.y=atan2(motion.x,motion.z)
		rec.vis.explicit_motion="walk" if motion.length_squared()>.0000001 else "idle"
		rec.vis.explicit_speed=1.65 if rec.vis.explicit_motion=="walk" else 0.0
		visible_count+=1
	visuals_usec=Time.get_ticks_usec()-began

func digest()->String:
	return JSON.stringify({"state":world,"health":health,"ledger":ledger}).sha256_text()

func stats()->Dictionary:
	return {"logical":profiles.size(),"visible":visible_count,"public_eligible":logical_public,"away":COUNT-logical_public,"retained":pool.size(),"failed_rigs":draw_failures.size(),"minute":int(world.get("npc_047",{}).get("minute",0)),"backlog_minutes":maxi(0,int(sim_target)-int(world.get("npc_047",{}).get("minute",0))),"simulation_usec":sim_usec,"presentation_usec":visuals_usec,"steps":steps,"purchases":purchase_count,"wages":wage_count,"transit_active":trips.size(),"transit_arrivals":completed_trips}
