extends SceneTree
# Isolated client traffic microbenchmark, not a Host.step child and not a full frame.
const Host = preload("res://host.gd")
func _initialize(): run.call_deferred()
func run():
	if DisplayServer.get_name()!="headless" or not OS.get_environment("XDG_DATA_HOME").contains("cc-p12-") or FileAccess.file_exists(Host.PATH):
		quit(7); return
	seed(496)
	change_scene_to_file("res://main.tscn"); await scene_changed
	var game=current_scene
	while not game.boot_ready: await process_frame
	game.tutorial=false; game.open_world(false); game.set_process(false)
	var b=game.boulevard
	if b.cars.size()<1 or game.host_server.world.npc_047.agents.size()!=176:
		quit(2); return
	for i in 30: b.traffic(1.0/60)
	var samples: Array=[]
	for i in 120:
		var t:=Time.get_ticks_usec()
		b.traffic(1.0/60)
		samples.append(Time.get_ticks_usec()-t)
	print("P12_TRAFFIC ", JSON.stringify({"cars":b.cars.size(),"pedestrians":game.people.size()+b.walkers.size(),"crossing":b.crowd.crossing.size(),"us":samples,"registry":176}))
	quit()
