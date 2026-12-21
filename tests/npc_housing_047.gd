extends SceneTree
const Homes = preload("res://npc_housing_047.gd")
var failures := 0
func test(ok: bool, label: String):
	if not ok:
		print("FAIL ",label); failures += 1

func _initialize():
	var agents := {}
	for id in 176:
		agents[str(id)] = {"id":id,"home":"yard","home_id":80,"place":"yard","from":"yard","target":"yard","start":100,
			"task":"rest_home","phase":"active","is_inside":true,"until":110,"cash":625,"needs":{"energy":53}}
	var state := {"agents":agents}
	var world := {"npc_047":state,"players":{"p":{"id":1,"room":2,"return_room":3,"household":{"id":"20"},"lineage":[{"id":"21"}]}},"estate":{"1":{"owner":1},"5":{"owner":1,"lease":{"tenant":"22","next":800,"paid":1}}}}
	var estate: Dictionary = world.estate.duplicate(true)
	test(Homes.reconcile(world,100),"assign initial accommodations")
	test(world.estate == estate,"does not alter titles, prices or any record in the property registry")
	test(agents["22"].home_kind=="lease" and int(agents["22"].home_id)==5 and agents["22"].home=="home","preserves existing tenant's right")
	var blocked := agents.values().filter(func(a): return a.home_kind=="public_unit" and a.home_id in [1,2,3,5])
	test(blocked.is_empty(),"never claims owned, leased or currently occupied player accommodations")
	test(agents["20"].home_kind=="household" and agents["21"].home_kind=="household","family and lineage maintain prior rules")
	test(agents.values().filter(func(a): return a.home_kind=="communal").size() > 0 and Homes.valid(state),"explicit overflow and bounded valid private assignments")
	test(not Homes.reconcile(world,105),"mutations bounded to cadence")
	var before: int = agents["22"].home_id
	world.estate["5"].lease.paid = 7; world.estate["5"].lease.next = 120
	agents["22"].is_inside = true
	test(Homes.reconcile(world,125),"moves resident when lease expires")
	test(agents["22"].home_kind!="lease" and int(agents["22"].home_id)!=before and not agents["22"].is_inside,"relocated inhabitant cannot enter previous private home")
	test(agents["22"].cash==625 and agents["22"].needs.energy==53,"relocation retains finances and physiological state")
	for a in agents.values():
		if a.home_kind=="public_unit":
			var old_room: int = int(a.home_id)
			a.phase = "travel"; a.task = "sleep"; a.target = a.home
			var target: String = a.target
			world.estate[str(old_room)] = {"owner":1}
			Homes.reconcile(world,145,true)
			test(a.home_id!=old_room and a.target==target and a.task=="rest" and not a.is_inside,"no teleport or unlawful entry in flight")
			break
	test(Homes.valid(JSON.parse_string(JSON.stringify(state))),"legacy metadata round-trips with the current save")
	if failures == 0: print("PASS actual estate rights, tenant preservation, capacity and safe relocation")
	quit(failures)
