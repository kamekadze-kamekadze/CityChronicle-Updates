extends SceneTree
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if not ok:failures+=1;printerr("FAIL ",label)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready or not game.original_street_049.active:quit(3);return
	game.tutorial=false;game.nickname.text="QA bus";game.capital.select(2);game.open_world(false)
	game.set_process(false)
	var actor:Node3D=game.people[game.me.id]
	actor.position=Vector3(-10,.1,12.5)
	actor.set_meta("path",[])
	game.me.place="west_bus"
	game.queue=["ride"]
	var bus:Node3D=game.boulevard.cars[0]
	bus.position=Vector3(-10,0,9.8)
	bus.set_meta("wait",1.5)
	game.transit(actor)
	check(game.riding==bus and game.ride_from=="west_bus","actual bus boarding state")
	var model:Node3D=bus.get_meta("original_483_vehicle")
	var row:Array=model.get_meta("doors")[0]
	game.original_street_049.tick_vehicle(bus,.02,720)
	check(row[0].position.distance_to(row[1])>.01,"bus doors open while stopped")
	bus.set_meta("wait",0.0)
	game.original_street_049.tick_vehicle(bus,.02,720)
	check(row[0].position.distance_to(row[1])<.001,"bus doors close before travelling")
	bus.position.x=10;bus.set_meta("wait",1.5)
	game.transit(actor)
	check(game.ride_from=="arrived","same real bus alighting state")
	check(game.host_server.world.npc_047.agents.size()==176,"registry")
	print("BUS_INTEGRATION actual boarding/alighting and doors failures=",failures)
	quit(0 if failures==0 else 4)
