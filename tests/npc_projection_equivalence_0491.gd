extends SceneTree
const Original = preload("res://../tests/npc_routes_reference_0491.gd")
const Candidate = preload("res://npc_routes_047.gd")
const Roads = preload("res://paths.gd")
const Life = preload("res://npc_life_047.gd")
const PLACES := ["yard","linden","cafe","market","park","bakery","square","bank","clinic","orchard","birch"]

func _initialize():
	var roads := Roads.new()
	var old := Original.new()
	var new := Candidate.new()
	var w: Dictionary={}
	Life.ensure(w,480,176)
	for i in 176:
		var a: Dictionary = w.npc_047.agents[str(i)]
		a.phase = "travel"
		a.task = "work"
		a.place = PLACES[posmod(i*13,PLACES.size())]
		a.from = a.place
		a.target = PLACES[posmod(i*3+1,PLACES.size())]
		a.start = 700
		a.eta = 700+maxi(1,old.duration(a.place,a.target,roads,i))
		a.is_inside = false
	var views: Array = [{"place":"square","tx":8,"tz":8},{"place":"park"},{"place":"market"},{"place":"home","room":2}]
	var checked := 0
	var hash_samples := []
	for m in [699.0,700.0,708.125,711.25,719.5,730.0,760.0,790.0]:
		for person in views:
			var a := old.snapshot(w,person,m,roads)
			var b := new.snapshot(w,person,m,roads)
			if a != b:
				printerr("FAIL snapshot changed at ",m," ",person)
				quit(1);return
			hash_samples.append(JSON.stringify(a,"",true,true).sha256_text())
			checked += 1
	print("GOLDEN_SNAPSHOT_HASHES ",JSON.stringify(hash_samples))
	var probe := {"id":17,"phase":"travel","place":"yard","from":"yard","target":"cafe","from_home_id":6,"point_slot":1,"start":700,"eta":740}
	old.sample(probe,712.5,roads)
	new.sample(probe,712.5,roads)
	if not new.sample_memo.has(17):
		printerr("FAIL resolution memo not populated");quit(2);return
	var cell := new.entrance("cafe",roads,17,0,1) as Vector2i
	roads.grid.set_point_solid(cell)
	roads.revision += 1
	if old.sample(probe,712.5,roads)!=new.sample(probe,712.5,roads) or new.sample_memo.has(17):
		printerr("FAIL revision invalidation");quit(3);return
	roads.grid.set_point_solid(cell,false)
	roads.revision += 1
	if old.sample(probe,712.5,roads)!=new.sample(probe,712.5,roads):
		printerr("FAIL reopened endpoint");quit(4);return
	new.cache.clear();new.route_keys.clear()
	old.cache.clear();old.route_keys.clear()
	if old.sample(probe,712.5,roads)!=new.sample(probe,712.5,roads):
		printerr("FAIL geometry eviction");quit(5);return
	for i in 300:
		probe.id=i
		new.sample(probe,712.5,roads)
	if new.sample_memo.size()!=Candidate.SAMPLE_MEMO_LIMIT:
		printerr("FAIL memo cap ",new.sample_memo.size());quit(6);return
	var ta: Array[int] = []
	var tb: Array[int] = []
	for i in 120:
		var minute := 700.0+i*.125
		var person: Dictionary = views[i%3]
		for pair in ([old,new] if i%2==0 else [new,old]):
			var t := Time.get_ticks_usec()
			pair.snapshot(w,person,minute,roads)
			var elapsed := Time.get_ticks_usec()-t
			if pair==old: ta.append(elapsed)
			else: tb.append(elapsed)
	ta.sort()
	tb.sort()
	print("NPC_PAIR_BENCH us median ",ta[60]," -> ",tb[60]," p95 ",ta[113]," -> ",tb[113])
	print("PASS exact old/new wire snapshot equality ",checked," views, registry ",w.npc_047.agents.size())
	quit(0)
