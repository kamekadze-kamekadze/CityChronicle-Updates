extends SceneTree
# Supplement to isolated-process clean A/B. Same immutable road layout, independent
# world, Host, route caches, indices and decision classes. Executes synchronously.
const A = preload("res://host.gd")
const B = preload("res://p14_alt_host.gd")
const Life = preload("res://npc_life_047.gd")
const Capacity = preload("res://npc_capacity_0471.gd")
func _initialize(): run.call_deferred()

func witness(h) -> Array:
	var book := {}
	var skip := Life.protected_residents(h.world)
	for key in h.world.npc_047.agents:
		if not skip.has(key): Capacity.reserve(book,h.world.npc_047.agents[key],1)
	return [JSON.stringify(h.world).sha256_text(),JSON.stringify(book).sha256_text()]

func run():
	if DisplayServer.get_name() != "headless" or not OS.get_environment("XDG_DATA_HOME").contains("cc-p14-i-") or FileAccess.file_exists(A.PATH):
		quit(7); return
	seed(496)
	change_scene_to_file("res://main.tscn"); await scene_changed
	var game=current_scene
	while not game.boot_ready: await process_frame
	game.tutorial=false; game.open_world(false); game.set_process(false)
	var origin=game.host_server
	var path := OS.get_environment("P14_FIXTURE")
	var initial: Dictionary
	if FileAccess.file_exists(path):
		var f:=FileAccess.open(path,FileAccess.READ); initial=f.get_var(false)
	else:
		initial=origin.world.duplicate(true)
		var f:=FileAccess.open(path,FileAccess.WRITE); f.store_var(initial);f.close()
	if initial.npc_047.agents.size()!=176: quit(2);return
	var pair:=int(OS.get_environment("P14_PAIR"))
	for spec in OS.get_environment("P14_MATRIX").split(","):
		var nums:=spec.split(":")
		var n:=int(nums[0]);var steps:=int(nums[1])
		seed(504+int(pair/2))
		var world=initial.duplicate(true)
		for id in range(176,n):world.npc_047.agents[str(id)]=Life.profile(id,world,480,true)
		var ha=A.new(origin.roads);var hb=B.new(origin.roads)
		var hosts=[ha,hb]
		for host in hosts:
			host.world=world.duplicate(true);host.owner=world.players.keys()[0];host.online={host.owner:0}
		var rows:=[];var states:=[]
		for i in steps:
			var minute:=485+i*5
			var times:=[0,0]
			for seat in 2:
				var v:=posmod(seat+i+pair,2);var host=hosts[v]
				host.world.seconds=(minute-480)/0.8
				var t:=Time.get_ticks_usec()
				host.living_city_step(minute)
				times[v]=Time.get_ticks_usec()-t
			rows.append([minute,times[0],times[1]])
			var state:=witness(ha)
			if state!=witness(hb):printerr("different state ",n," @ ",minute);quit(8);return
			states.append(state)
		var views:=[]
		for focus in ["square","park","quay"]:
			var v:=[]
			for host in hosts:
				var player:Dictionary=host.world.players[host.owner].duplicate(true)
				player.erase("tx");player.erase("tz");player.room=0;player.place=focus
				var projection:Dictionary=host.npc_routes.snapshot(host.world,player,float(host.world.npc_047.minute),host.roads)
				v.append(JSON.stringify(projection).sha256_text())
			if v[0]!=v[1]:quit(9);return
			views.append(v[0])
		print("P14_I ",JSON.stringify({"n":n,"rows":rows,"states":states,"views":views}))
	print("P14_I_OK");quit()
