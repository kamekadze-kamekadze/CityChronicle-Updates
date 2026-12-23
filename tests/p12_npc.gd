extends SceneTree
# Runs ONLY in the scratch project made by p12_npc.py.
const Host = preload("res://host.gd")
const Life = preload("res://npc_life_047.gd")
const Routes = preload("res://npc_routes_047.gd")
const Probe = preload("res://p12_probe.gd")
func _initialize(): run.call_deferred()

func memory_kib() -> Dictionary:
	var f := FileAccess.open("/proc/self/smaps_rollup", FileAccess.READ)
	var result := {}
	if f == null: return result
	for _i in 100:
		var line := f.get_line()
		if line.is_empty(): break
		var words := line.split(" ",false)
		if words.size() > 1 and words[0] in ["Pss:","Rss:"]:
			result[words[0].trim_suffix(":")] = int(words[1])
	return result

func run():
	var env := OS.get_environment("XDG_DATA_HOME")
	if DisplayServer.get_name() != "headless" or not env.contains("cc-p12-") or FileAccess.file_exists(Host.PATH):
		quit(7); return
	seed(496)
	change_scene_to_file("res://main.tscn"); await scene_changed
	var game = current_scene
	while not game.boot_ready: await process_frame
	game.tutorial = false
	game.open_world(false)
	game.set_process(false)
	var h = game.host_server
	if h == null or h.world.npc_047.agents.size() != 176: quit(2); return
	var fixture := OS.get_environment("P12_FIXTURE")
	if FileAccess.file_exists(fixture):
		var f := FileAccess.open(fixture, FileAccess.READ)
		h.world = f.get_var(false)
	else:
		var f := FileAccess.open(fixture, FileAccess.WRITE)
		f.store_var(h.world); f.close()
	h.owner = h.world.players.keys()[0]
	h.online = {h.owner:0}
	var initial: Dictionary = h.world.duplicate(true)
	for count_string in OS.get_environment("P12_COUNTS").split(","):
		var count := int(count_string)
		for repeat in int(OS.get_environment("P12_REPS")):
			seed(496+repeat)
			h.world = initial.duplicate(true)
			for id in range(176,count): h.world.npc_047.agents[str(id)] = Life.profile(id,h.world,480,true)
			h.npc_routes = Routes.new()
			var rows := []
			for i in int(OS.get_environment("P12_STEPS")):
				var minute := 485+5*i
				h.world.seconds = (minute-480)/0.8
				Probe.reset()
				var mem := OS.get_static_memory_usage()
				var t := Time.get_ticks_usec()
				h.living_city_step(minute)
				var wall := Time.get_ticks_usec()-t
				Probe.active = false
				rows.append({"minute":minute,"us":wall,"mem_before":mem,"mem_after":OS.get_static_memory_usage(),"linux_kib":memory_kib(),"scopes":Probe.readout()})
			if h.world.npc_047.agents.size() != count: quit(3); return
			for k in h.world.npc_047.agents:
				if str(h.world.npc_047.agents[k].id) != k: quit(4); return
			# Compare logical state, including persistent actor IDs/money, across variants.
			var digest := JSON.stringify(h.world).sha256_text()
			var projections := []
			var player: Dictionary = h.world.players[h.owner].duplicate(true)
			player.erase("tx"); player.erase("tz"); player.room = 0
			for focus in ["square","park","quay"]:
				player.place = focus
				var t := Time.get_ticks_usec()
				var view: Dictionary = h.npc_routes.snapshot(h.world,player,float(h.world.npc_047.minute),h.roads)
				var elapsed := Time.get_ticks_usec()-t
				projections.append([focus,elapsed,view.size(),JSON.stringify(view).sha256_text()])
			print("P12_RESULT ",JSON.stringify({"n":count,"rep":repeat,"rows":rows,"digest":digest,"projections":projections}))
	print("P12_COMPLETE")
	quit()
