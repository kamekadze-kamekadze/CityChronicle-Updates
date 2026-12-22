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
	game.tutorial=false;game.nickname.text="QA taxi";game.capital.select(2);game.open_world(false)
	game.set_process(false)
	var actor:Node3D=game.people[game.me.id]
	var car:Node3D=game.boulevard.cars[1]
	# Fixture reproduces existing valid curb boarding preconditions.
	# The real taxi_trip() still performs selection/rider state update.
	actor.position=Vector3(6,.1,12.5)
	game.me.tx=24;game.me.tz=50
	game.queue=["taxi:bank"]
	car.position=Vector3(6,0,9.8)
	game.boulevard.cab=car
	game.boulevard.cab_target=6
	game.taxi_trip(actor)
	check(game.riding==car,"actual boarding state")
	check(game.boulevard.cab_target==14,"same existing destination")
	check(game.original_street_049.taxi_dwell(car),"door dwell begins")
	var model:Node3D=car.get_meta("original_483_vehicle")
	var door:Node3D=model.get_meta("doors")[2][0]
	car.set_meta("original_483_taxi_dwell_until",Time.get_ticks_msec()+500)
	game.original_street_049.tick_vehicle(car,.02,720)
	check(absf(door.rotation.y)>.2,"passenger door opens while dwelling")
	car.set_meta("original_483_taxi_dwell_until",Time.get_ticks_msec()-1)
	game.original_street_049.tick_vehicle(car,.02,720)
	check(absf(door.rotation.y)<.001,"door closes before movement")
	car.position.x=14
	game.taxi_trip(actor)
	check(game.ride_from=="arrived","same actual arrival state")
	check(game.original_street_049.taxi_dwell(car),"door dwell on drop")
	print("TAXI_INTEGRATION actual pickup/drop state, doors, route target failures=",failures)
	quit(0 if failures==0 else 4)
