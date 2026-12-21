extends SceneTree

const NPC = preload("res://npc_life_047.gd")
const Social = preload("res://npc_social_047.gd")

func clock_ms(start: int) -> float: return float(Time.get_ticks_usec() - start) / 1000.0

func run(count: int, days: int) -> Dictionary:
	var world := {"estate":{}, "players":{}, "seconds":0.0}
	var before := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	NPC.ensure(world,480,count)
	var context := {"cafe_available":false,"bread_price":25,"grocery_price":85}
	var times: Array[float] = []
	var start := Time.get_ticks_usec()
	var total_ticks := days * 1440 / 5
	for step in range(1,total_ticks+1):
		var m := 480 + step * 5
		var started := Time.get_ticks_usec()
		NPC.step(world,m,context)
		Social.tick(world,m)
		times.append(clock_ms(started))
	var runtime := clock_ms(start)
	var valid := NPC.valid(world.npc_047) and Social.valid(world.npc_047)
	var agents: Dictionary = world.npc_047.agents
	var minimum := 999999999
	var total := 0
	for agent in agents.values():
		minimum = mini(minimum,int(agent.cash))
		total += int(agent.cash)
	var size := JSON.stringify(world.npc_047).to_utf8_buffer().size()
	var memory := int(Performance.get_monitor(Performance.MEMORY_STATIC)) - before
	times.sort()
	return {"count":count,"days":days,"ticks":total_ticks,"mean_ms":runtime/total_ticks,"median_ms":times[times.size()/2],
		"p95_ms":times[mini(times.size()-1,int(ceil(0.95*times.size())-1))],"max_ms":times.back(),"npc_snapshot_bytes":size,
		"static_delta_bytes":memory,"total_wallet":total,"minimum_wallet":minimum,"valid":valid}

func _initialize():
	var ok := true
	for count in [10,25,50,100,200]:
		var row := run(count,1)
		print("NPC_PROFILE ",JSON.stringify(row))
		ok = ok and row.valid and int(row.minimum_wallet) >= 0
	for days in [7,30]:
		var row := run(176,days)
		print("NPC_PROFILE ",JSON.stringify(row))
		ok = ok and row.valid and int(row.minimum_wallet) >= 0
	if ok: print("PASS bounded population; 1, 7 and 30 game days, 10–200 logical actors")
	quit(0 if ok else 1)
