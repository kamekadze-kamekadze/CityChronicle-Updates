extends SceneTree
## Deterministic logical throughput (headless), not FPS or physical Android.

const Sim = preload("res://npc_life_047.gd")
const MINUTES_DAY := 1440

func wallet_total(world: Dictionary) -> int:
	var sum := 0
	for agent in world.npc_047.agents.values(): sum += int(agent.cash)
	return sum

func _initialize():
	var failures := 0
	for count in [10,25,50,100,200]:
		var world := {"players": {}}
		Sim.ensure(world,0,count)
		var opened := wallet_total(world)
		var ledger := {"payroll":0,"shopping":0}
		var context := {"cafe_available":false,"event":func(kind,_agent,_minute,amount):
			if kind == "wage": ledger.payroll += amount
			elif kind == "purchase": ledger.shopping += amount}
		var before := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		var start := Time.get_ticks_usec()
		var previous := 0
		for day in [1,7,30]:
			for m in range(previous+Sim.STEP,day*MINUTES_DAY+1,Sim.STEP):
				Sim.step(world,m,context)
			previous = day*MINUTES_DAY
			var runtime := Time.get_ticks_usec()-start
			var memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))-before
			var bytes := JSON.stringify(world.npc_047).to_utf8_buffer().size()
			var final := wallet_total(world)
			var ok: bool = final == opened + int(ledger.payroll) - int(ledger.shopping) and Sim.valid(world.npc_047) and world.npc_047.minute == previous
			print("NPC_BENCH " + JSON.stringify({"npc":count,"days":day,"usec":runtime,"memory_delta_bytes":memory,"serialized_bytes":bytes,"start_cash":opened,"payroll":ledger.payroll,"shopping":ledger.shopping,"cash":final,"valid":ok}))
			if not ok: failures += 1
	if failures == 0: print("PASS NPC population load 10/25/50/100/200; 1/7/30 days; all city-wallet totals reconciled")
	quit(failures)
