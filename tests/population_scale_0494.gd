extends SceneTree
const Ref = preload("res://../tests/npc_life_reference_0494.gd")
const Life = preload("res://npc_life_047.gd")
const Routes = preload("res://npc_routes_047.gd")
const Roads = preload("res://paths.gd")
const MINUTE := 1050

func _world(count:int)->Dictionary:
	var w := {"players":{}}
	Life.ensure(w,MINUTE)
	for id in range(176,count):
		w.npc_047.agents[str(id)] = Life.profile(id,w,MINUTE,true)
	# Deterministic completed shift fixture exercises actual settlement, unchanged
	# rules and real route calculation from the work site into the evening.
	for agent in w.npc_047.agents.values():
		if int(agent.id)%4==0 and agent.work!="":
			agent.task="work";agent.phase="active";agent.place=agent.work
			agent.from=agent.work;agent.target=agent.work;agent.is_inside=true
			agent.work_day=0;agent.worked_minutes=240;agent.paid_day=-1
			agent.until=MINUTE+5
	return w

func _ledger()->Dictionary:
	return {"wage":0,"purchase":0,"events":0}

func _context(ledger:Dictionary, routes:RefCounted, roads:RefCounted)->Dictionary:
	return {"cafe_available":false,"route_capacity":func(a,b,id,fr,to,fs,ts):return routes.duration(a,b,roads,id,fr,to,fs,ts),"event":func(kind,_a,_m,amount):
		ledger.events+=1
		if kind == "wage":ledger.wage+=amount
		if kind == "purchase":ledger.purchase+=amount}

func _stats(samples:Array)->Dictionary:
	samples.sort()
	return {"p50_us":samples[int(samples.size()/2)],"p95_us":samples[int((samples.size()-1)*0.95)],"max_us":samples[-1],"mean_us":float(samples.reduce(func(a,b):return a+b,0))/samples.size()}

func _initialize():
	var counts := [176,352,880,1760,4400,8800,10000]
	var quick := "--quick" in OS.get_cmdline_user_args()
	if quick: counts = [176,352,880,1760,4400,8800,10000]
	var roads := Roads.new()
	print("LAB synthetic isolated, actual production registry profiles/step/route navigation, headless no GPU or rendered FPS")
	for count in counts:
		var ref = _world(count)
		var opt = ref.duplicate(true)
		var la := _ledger()
		var lb := _ledger()
		var ra := Routes.new()
		var rb := Routes.new()
		var ca := _context(la,ra,roads)
		var cb := _context(lb,rb,roads)
		var a_times := []
		var b_times := []
		var start_cash := 0
		for a in ref.npc_047.agents.values():start_cash += int(a.cash)
		for tick in range(1,4 if quick else 25):
			var m := MINUTE+tick*Life.STEP
			var order := [0,1] if tick%2 == 0 else [1,0]
			for side in order:
				var t := Time.get_ticks_usec()
				if side == 0:Ref.step(ref,m,ca); a_times.append(Time.get_ticks_usec()-t)
				else:Life.step(opt,m,cb); b_times.append(Time.get_ticks_usec()-t)
			if ref != opt or la != lb:
				printerr("FAIL exact state/ledger differs ",count," ",m)
				quit(1);return
		var final_cash := 0
		for a in opt.npc_047.agents.values():final_cash += int(a.cash)
		if final_cash != start_cash+int(lb.wage)-int(lb.purchase):
			printerr("FAIL wallet reconciliation ",count," ",lb)
			quit(2);return
		var t := Time.get_ticks_usec()
		var serialized := JSON.stringify(opt.npc_047)
		var write_us := Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		var reloaded = JSON.parse_string(serialized)
		var read_us := Time.get_ticks_usec()-t
		if reloaded.agents.size()!=count:
			printerr("FAIL JSON count")
			quit(3);return
		print("SCALE ",JSON.stringify({"count":count,"ticks":a_times.size(),"reference":_stats(a_times),"candidate":_stats(b_times),"exact_state":true,"events":lb.events,"ledger":lb,"save_json_us":write_us,"load_json_us":read_us,"serialized_bytes":serialized.to_utf8_buffer().size(),"memory_static":Performance.get_monitor(Performance.MEMORY_STATIC),"routes_cached":rb.cache.size(),"duration_cached":rb.duration_cache.size()}))
	print("PASS exact state and ledger all scales (synthetic >176 not valid production saves)")
	quit(0)
