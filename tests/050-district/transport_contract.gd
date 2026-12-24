extends SceneTree
## Queue, payment and arrival tests exercise the same authority as the mobile controller.
## No simulated timings are used as render or physical performance evidence.
const T=preload("res://new_city_050/transport.gd")
var failures:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL transport: ",msg)
func _initialize()->void:run.call_deferred()

func until_arrival(t,id:int,at:Vector3)->bool:
	for _n in 3000:
		t.tick(.05)
		if id==T.PLAYER:t.board_player(at)
		if t.trip_state(id)=="arrived":return true
	return false

func run()->void:
	var t=T.new()
	root.add_child(t)
	t.setup(false)
	check(t.quote("taxi",0,1)==40 and t.quote("bus",1,0)==15,"published isolated quotes")
	check(not t.request(-9,"taxi",0,1) and not t.request(1,"bus",1,1),"invalid requests")
	check(t.bus_eta_seconds(0)<t.bus_eta_seconds(1) and t.bus_eta_seconds(5)==-1,"valid schedule ETA")
	var opening:int=t.wallet
	for loop in 12:
		for kind in ["bus","taxi"]:
			var a:=0 if kind=="bus" else 1
			var b:=1-a
			var balance:int=t.wallet
			check(t.request(T.PLAYER,kind,a,b),"order once: "+kind)
			check(not t.request(T.PLAYER,kind,a,b),"duplicate order refused")
			check(not t.board_player(T.STOPS[1-a]),"cannot board from different curb")
			var boarded:=false
			for _n in 3000:
				t.tick(.05)
				if t.board_player(T.STOPS[a]):
					boarded=true
					check(not t.board_player(T.STOPS[a]),"second board refused")
					check(not t.cancel(T.PLAYER),"cannot cancel en route")
					check(t.rider_position(T.PLAYER) is Vector3,"attached to moving car")
					var expected:int=balance if kind=="taxi" else balance-T.BUS_FARE
					check(t.wallet==expected,"correct collection phase")
				if t.trip_state(T.PLAYER)=="arrived":break
			check(boarded and t.trip_state(T.PLAYER)=="arrived","reached selected destination")
			check(t.wallet==balance-t.quote(kind,a,b),"single net charge")
			check(t.consume_arrival(T.PLAYER)==T.STOPS[b] and t.consume_arrival(T.PLAYER)==null,"single alight at real stop")
	check(t.payments==24 and t.completed==24 and t.wallet==opening-660,"12 full circuits and correct ledger")
	check(t.request(T.PLAYER,"taxi",0,1) and t.cancel(T.PLAYER) and t.payments==24,"cancel waiting taxi for free")
	t.wallet=1
	check(not t.request(T.PLAYER,"bus",0,1) and t.trip_state(T.PLAYER)=="","insufficient funds: no orphan")
	check(t.request_npc_trip(0,"taxi",1,0),"resident 0 accepted")
	check(until_arrival(t,0,Vector3.ZERO) and t.consume_arrival(0)==T.STOPS[0],"id zero served and released")
	for id in 100:
		check(t.request_npc_trip(id,"bus",0,1),"accepted persistent resident "+str(id))
	check(not t.request_npc_trip(0,"bus",0,1),"no duplicate resident")
	var high:=0
	var arrivals:=0
	for _n in 15000:
		t.tick(.05)
		var aboard:=0
		for id in 100:
			if t.trip_state(id)=="riding":aboard+=1
			if t.trip_state(id)=="arrived" and t.consume_arrival(id)==T.STOPS[1]:arrivals+=1
		high=maxi(high,aboard)
		if arrivals==100:break
	check(arrivals==100 and high==T.BUS_SEATS and t.jobs.is_empty(),"100 real IDs served at capacity without stale tickets")
	check(t.payments==24 and t.wallet==1,"NPC trips cannot touch player account")
	print("DISTRICT_TRANSIT ",JSON.stringify({"checks":checks,"errors":failures,"paid_legs":t.payments,"paid_total":t.fare_total,"npc_bus_arrivals":arrivals,"max_npc_aboard":high}))
	t.free()
	quit(1 if failures else 0)
