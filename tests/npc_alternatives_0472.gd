extends SceneTree
const Life = preload("res://npc_life_047.gd")
const Capacity = preload("res://npc_capacity_0471.gd")
var errors := 0
var route_calls := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		print("FAIL ",label)

func fixture(id := 2) -> Dictionary:
	var a := Life.profile(id,{},600)
	for n in a.needs: a.needs[n] = 0
	a.needs.fun = 45
	a.needs.rest = 90
	a.needs.comfort = 80
	a.traits.patient = 10
	a.favorite = "square"
	a.home = "yard"
	a.work = ""
	a.place = "square"
	a.target = "square"
	a.phase = "active"
	a.task = "leisure"
	a.point_slot = 12
	a.place_point_slot = 12
	a.until = 600
	return a

func park_full() -> Dictionary:
	return {"park":{18:1,19:1,20:1,21:1},"square":{6:1,7:1,8:1,9:1,10:1,11:1,18:1,19:1,20:1,21:1}}

func _initialize():
	var a := fixture()
	var book := park_full()
	var ctx := {"capacity_book":book,"route_capacity":func(_from,to,_id,_fr,_tr,_fs,_ts):
		if to != "court" and to != "square": return -1
		return 10}
	Life.plan(a,605,ctx)
	check(a.target == "court" and a.phase == "travel" and a.task in ["rest","leisure","social"],"full benches choose reachable new outdoor activity instead of restarting current leisure")
	var retry := fixture()
	var inaccessible := {"capacity_book":park_full(),"route_capacity":func(_from,_to,_id,_fr,_tr,_fs,_ts):
		route_calls += 1
		return -1}
	Life.plan(retry,605,inaccessible)
	check(retry.task == "wait" and retry.until > 605 and retry.until <= 635,"no alternatives produces an explicit bounded retry, not fake leisure or fake arrival")
	check(retry.target == retry.place and retry.place == "square","unreachable goal never changes location")
	var old_calls := route_calls
	var later := int(retry.until)
	Life.plan(retry,later,inaccessible)
	check(route_calls == old_calls and retry.task == "wait","backoff defers route finding and does not restart leisure in place")
	check(Life.valid(JSON.parse_string(JSON.stringify({"version":1,"minute":later,"agents":{"2":retry}}))),"waiting state and optional cooldown survive decoded saves")
	var reopen := fixture()
	var free_book := park_full()
	var reopen_ctx := {"capacity_book":free_book,"closed":["cafe","market","bakery"],"route_capacity":func(_f,_t,_i,_r,_q,_s,_u): return 6}
	Life.plan(reopen,605,reopen_ctx)
	check(reopen.target != "park" or reopen.task != "rest","no overbooking when every bench is occupied")
	free_book.park.erase(21)
	reopen.phase = "active"
	reopen.task = "wait"
	reopen.place = "park"
	Life.plan(reopen,610,reopen_ctx)
	check(reopen.target == "park" and reopen.task == "rest" and reopen.point_slot == 21,"one released bench is a valid next decision without modifying reservations")
	var impatient := fixture()
	var patient := fixture()
	patient.traits.patient = 95
	Life.wait_in_place(impatient,605)
	Life.wait_in_place(patient,605)
	check(impatient.until < patient.until and patient.until <= 635,"patience influences bounded fallback wait")
	var residents := {}
	Life.ensure(residents,600,10)
	for id in residents.npc_047.agents:
		residents.npc_047.agents[id] = fixture(int(id))
	for id in range(3):
		var occupant: Dictionary = residents.npc_047.agents[str(id)]
		occupant.place = "park"
		occupant.task = "rest"
		occupant.point_slot = 18+id
		occupant.place_point_slot = 18+id
		occupant.until = 645
	Life.step(residents,605,{"route_capacity":func(_f,_t,_i,_r,_q,_s,_u): return 6})
	var newly_admitted := 0
	var departures := 0
	for id in range(3,10):
		var r: Dictionary = residents.npc_047.agents[str(id)]
		if r.target == "park" and r.task=="rest": newly_admitted += 1
		elif r.target != "square" or r.task != "leisure": departures += 1
	check(newly_admitted == 1 and departures == 6,"ten-resident contention reserves one newly free seat and reroutes all six others")
	if errors == 0: print("PASS alternatives, bounded retries, clean save roundtrip, newly released place and ten-resident contention")
	quit(errors)
