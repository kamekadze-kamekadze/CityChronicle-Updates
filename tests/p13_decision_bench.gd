extends SceneTree
# Scratch-only driver. Compare archived P1 with an exact candidate source overlay.
const Host = preload("res://host.gd")
const Life = preload("res://npc_life_047.gd")
const Capacity = preload("res://npc_capacity_0471.gd")
const Routes = preload("res://npc_routes_047.gd")
const Probe = preload("res://p12_probe.gd")
func _initialize(): run.call_deferred()

func witness(h) -> Array:
	var book := {}
	var excluded := Life.protected_residents(h.world)
	for key in h.world.npc_047.agents:
		if not excluded.has(key): Capacity.reserve(book,h.world.npc_047.agents[key],1)
	return [JSON.stringify(h.world).sha256_text(),JSON.stringify(book).sha256_text()]

func run():
	if DisplayServer.get_name() != "headless" or not OS.get_environment("XDG_DATA_HOME").contains("cc-p13-") or FileAccess.file_exists(Host.PATH):
		quit(7); return
	seed(496)
	change_scene_to_file("res://main.tscn"); await scene_changed
	var game = current_scene
	while not game.boot_ready: await process_frame
	game.tutorial = false; game.open_world(false); game.set_process(false)
	var h = game.host_server
	if h == null or h.world.npc_047.agents.size() != 176: quit(2); return
	var fixture := OS.get_environment("P13_FIXTURE")
	if FileAccess.file_exists(fixture):
		var f := FileAccess.open(fixture,FileAccess.READ); h.world=f.get_var(false)
	else:
		var f := FileAccess.open(fixture,FileAccess.WRITE); f.store_var(h.world); f.close()
	h.owner=h.world.players.keys()[0]; h.online={h.owner:0}
	var initial: Dictionary=h.world.duplicate(true)
	for spec in OS.get_environment("P13_SIZES").split(","):
		var cfg:PackedStringArray=spec.split(":")
		var count:=int(cfg[0])
		var steps:=int(cfg[1])
		seed(int(OS.get_environment("P13_SEED")))
		h.world=initial.duplicate(true)
		for id in range(176,count): h.world.npc_047.agents[str(id)]=Life.profile(id,h.world,480,true)
		h.npc_routes=Routes.new()
		var checkpoints := {}
		checkpoints["0"]=witness(h)
		var rows: Array=[]
		for i in steps:
			var minute:=485+i*5
			h.world.seconds=(minute-480)/0.8
			Probe.reset()
			var start:=Time.get_ticks_usec()
			h.living_city_step(minute)
			var wall:=Time.get_ticks_usec()-start
			Probe.active=false
			rows.append([minute,wall,Probe.readout()])
			# Outside timed step. Frequent checks at production sizes; bounded at 10k.
			if count<=200 or i in [0,1] or ((i+1)%12)==0 or i+1==steps:
				checkpoints[str(i+1)]=witness(h)
		if h.world.npc_047.agents.size()!=count: quit(3); return
		for k in h.world.npc_047.agents:
			if str(h.world.npc_047.agents[k].id)!=k: quit(4); return
		var views := []
		var p:Dictionary=h.world.players[h.owner].duplicate(true)
		p.erase("tx");p.erase("tz");p.room=0
		for focus in ["square","park","quay"]:
			p.place=focus
			var v: Dictionary=h.npc_routes.snapshot(h.world,p,float(h.world.npc_047.minute),h.roads)
			views.append([focus,v.size(),JSON.stringify(v).sha256_text()])
		print("P13_ROW ",JSON.stringify({"n":count,"checkpoints":checkpoints,"views":views,"rows":rows}))
	print("P13_OK")
	quit()
