extends Node3D
## Isolated in-memory district authority. No production Host, save or LAN writes.
## Stops are on the forward side of one closed route; vehicles never teleport back.
var vehicles:Script # exact production coachwork, loaded only for a visible district
const STOPS := [Vector3(-15,0,5),Vector3(35,0,5)]
const TITLES := ["Кафе «Липа»","Центральный парк"]
const BUS_FARE := 15 # explicitly a lab tariff, not an amendment to production prices
const BUS_SEATS := 11 # one additional seat is reserved for the player
const FREE := -2 # resident ID 0 is valid
const PLAYER := -1
const LEFT := -55.0
const RIGHT := 57.0
const SPAN := RIGHT-LEFT
const DWELL := 3.5
const TAXI_WAIT := 22.0
var wallet := 5000
var fare_total := 0
var payments := 0
var completed := 0
var bus_s := 28.0
var taxi_s := 96.0
var bus_stop := -1
var bus_next := 0
var bus_wait := 0.0
var taxi_stop := -1
var taxi_wait := 0.0
var taxi_id := FREE
var taxi_next := -1
var night := false
var jobs := {}
var next_ticket := 1
var bus:Node3D
var taxi:Node3D
var bus_point := Vector3.ZERO
var taxi_point := Vector3.ZERO
var _clock := 0.0

func setup(render_models:bool=true)->void:
	if render_models:
		vehicles=load("res://benchmark/vehicles_483.gd") as Script
		bus=vehicles.build_bus()
		taxi=vehicles.build_taxi()
		bus.scale=Vector3.ONE*.86
		taxi.scale=Vector3.ONE*.90
		add_child(bus)
		add_child(taxi)
	_place()

static func nearest_stop(pos:Vector3)->int:
	return 0 if pos.distance_squared_to(STOPS[0])<pos.distance_squared_to(STOPS[1]) else 1

static func at_stop(pos:Vector3,idx:int)->bool:
	return idx in [0,1] and pos.distance_to(STOPS[idx])<=4.0

static func quote(kind:String,a:int,b:int)->int:
	if a not in [0,1] or b not in [0,1] or a==b:return -1
	if kind=="bus":return BUS_FARE
	if kind=="taxi":return 20+ceili(STOPS[a].distance_to(STOPS[b])*.40)
	return -1

func request(id:int,kind:String,a:int,b:int)->bool:
	if id<PLAYER or jobs.size()>=101 or jobs.has(id):return false
	var price:=quote(kind,a,b)
	if price<0 or (id==PLAYER and wallet<price):return false
	jobs[id]={"ticket":next_ticket,"kind":kind,"a":a,"b":b,"price":price,"state":"waiting","paid":false}
	next_ticket+=1
	return true

func request_npc_trip(id:int,kind:String,origin:int,destination:int)->bool:
	return id>=0 and request(id,kind,origin,destination)

func trip_state(id:int)->String:
	return str(jobs[id].state) if jobs.has(id) else ""

func rider_position(id:int)->Variant:
	if trip_state(id)!="riding":return null
	return bus_point if jobs[id].kind=="bus" else taxi_point

func consume_arrival(id:int)->Variant:
	if trip_state(id)!="arrived":return null
	var at:Vector3=STOPS[int(jobs[id].b)]
	jobs.erase(id)
	return at

func cancel_npc_trip(id:int)->bool:
	return id>=0 and cancel(id)

func cancel(id:int)->bool:
	if trip_state(id) not in ["waiting","arrived"]:return false
	jobs.erase(id)
	if id==taxi_id:
		taxi_id=FREE
		taxi_next=-1
		taxi_wait=0.0
	return true

func _pay(id:int)->bool:
	var j:Dictionary=jobs[id]
	if j.paid:return true
	if id==PLAYER:
		if wallet<int(j.price):return false
		wallet-=int(j.price)
		fare_total+=int(j.price)
		payments+=1
	j.paid=true
	return true

func _board(id:int)->bool:
	if trip_state(id)!="waiting":return false
	var j:Dictionary=jobs[id]
	if j.kind=="bus" and not _pay(id):return false
	j.state="riding"
	if j.kind=="taxi":
		taxi_next=int(j.b)
		taxi_wait=.9
	return true

func board_player(pos:Vector3)->bool:
	if trip_state(PLAYER)!="waiting":return false
	var j:Dictionary=jobs[PLAYER]
	if not at_stop(pos,int(j.a)):return false
	if j.kind=="bus":
		if bus_stop!=int(j.a) or bus_wait<=0:return false
	elif taxi_id!=PLAYER or taxi_stop!=int(j.a) or taxi_wait<=0:return false
	return _board(PLAYER)

func _alight(id:int)->void:
	if trip_state(id)!="riding":return
	if jobs[id].kind=="taxi" and not _pay(id):return
	jobs[id].state="arrived"
	if id==PLAYER:completed+=1

func _serve_bus(idx:int)->void:
	for id in jobs:
		var j:Dictionary=jobs[id]
		if j.kind=="bus" and j.state=="riding" and j.b==idx:_alight(id)
	var occupied:=0
	for id in jobs:
		var j:Dictionary=jobs[id]
		if id!=PLAYER and j.kind=="bus" and j.state=="riding":occupied+=1
	for id in jobs:
		var j:Dictionary=jobs[id]
		if occupied>=BUS_SEATS:break
		if id!=PLAYER and j.kind=="bus" and j.state=="waiting" and j.a==idx:
			if _board(id):occupied+=1

func _dispatch_taxi()->void:
	if taxi_id!=FREE:return
	# Stable request order, player priority while the vehicle is unassigned only.
	var pick:=FREE
	if jobs.has(PLAYER) and jobs[PLAYER].kind=="taxi" and jobs[PLAYER].state=="waiting":pick=PLAYER
	else:
		for id in jobs:
			if jobs[id].kind=="taxi" and jobs[id].state=="waiting":
				pick=int(id)
				break
	if pick!=FREE:
		taxi_id=pick
		taxi_next=int(jobs[pick].a)
		taxi_wait=0
		taxi_stop=-1

static func _perimeter(r:float)->float:return 2*SPAN+TAU*r

static func _point(s:float,r:float)->Vector3:
	var v:=fposmod(s,_perimeter(r))
	if v<SPAN:return Vector3(LEFT+v,.035,r)
	v-=SPAN
	if v<PI*r:return Vector3(RIGHT+sin(v/r)*r,.035,cos(v/r)*r)
	v-=PI*r
	if v<SPAN:return Vector3(RIGHT-v,.035,-r)
	v-=SPAN
	return Vector3(LEFT-sin(v/r)*r,.035,-cos(v/r)*r)

func _distance(s:float,idx:int,r:float)->float:
	return fposmod(float(STOPS[idx].x)-LEFT-s,_perimeter(r))

func bus_eta_seconds(stop:int)->int:
	if stop not in [0,1]:return -1
	if bus_stop==stop and bus_wait>0:return 0
	var d:=_distance(bus_s,stop,1.45)
	# Present stop's remaining dwell; one intervening stop if going the long way.
	var dwell:=bus_wait
	if bus_next!=stop:dwell+=DWELL
	return ceili(d/6.8+dwell)

func tick(delta:float)->void:
	if delta<=0:return
	_clock+=delta
	if bus_wait>0:
		bus_wait=maxf(0,bus_wait-delta)
		if bus_wait==0:bus_stop=-1
	else:
		var need:=_distance(bus_s,bus_next,1.45)
		var move:=minf(6.8*delta,need)
		bus_s=fposmod(bus_s+move,_perimeter(1.45))
		if need<=move+.0001:
			bus_stop=bus_next
			bus_next=1-bus_next
			bus_wait=DWELL
			_serve_bus(bus_stop)
	_dispatch_taxi()
	if taxi_id!=FREE:
		if taxi_wait>0:
			taxi_wait=maxf(0,taxi_wait-delta)
			if taxi_wait==0:
				if trip_state(taxi_id)=="waiting":cancel(taxi_id)
				taxi_stop=-1
		elif taxi_next>=0:
			var need:=_distance(taxi_s,taxi_next,3.65)
			var move:=minf(9.0*delta,need)
			taxi_s=fposmod(taxi_s+move,_perimeter(3.65))
			if need<=move+.0001:
				taxi_stop=taxi_next
				if trip_state(taxi_id)=="riding":
					_alight(taxi_id)
					taxi_id=FREE
					taxi_next=-1
				elif taxi_id==PLAYER:taxi_wait=TAXI_WAIT
				else:_board(taxi_id)
	_place()

func _place()->void:
	bus_point=_point(bus_s,1.45)
	taxi_point=_point(taxi_s,3.65)
	if is_instance_valid(bus):
		bus.position=bus_point
		var next:=_point(bus_s+.03,1.45)-bus_point
		bus.rotation.y=atan2(next.x,next.z)
		vehicles.pose(bus,_clock if bus_wait<=0 else 2.0,bus_wait<=0,bus_wait>0,night)
	if is_instance_valid(taxi):
		taxi.position=taxi_point
		var next:=_point(taxi_s+.03,3.65)-taxi_point
		taxi.rotation.y=atan2(next.x,next.z)
		vehicles.pose(taxi,2.0 if taxi_wait>0 else _clock,taxi_id!=FREE and taxi_wait<=0,taxi_wait>0,night)

func player_hint()->String:
	if not jobs.has(PLAYER):return ""
	var j:Dictionary=jobs[PLAYER]
	if j.state=="arrived":return "Вы прибыли • "+TITLES[j.b]
	if j.state=="riding":return "В пути: "+TITLES[j.b]
	var available:bool=bus_wait>0 and bus_stop==j.a if j.kind=="bus" else taxi_wait>0 and taxi_stop==j.a and taxi_id==PLAYER
	var caption:="Можно садиться" if available else "Ожидание"
	if not available and j.kind=="bus":caption="Автобус 07 · через %d с"%bus_eta_seconds(int(j.a))
	return caption + " • " + TITLES[j.a]
