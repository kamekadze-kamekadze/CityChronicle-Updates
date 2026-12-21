extends SceneTree
const Routes = preload("res://npc_routes_047.gd")
var failed := 0
func check(condition: bool, label: String):
	if not condition:
		failed += 1
		print("FAIL ",label)
func row(name: String, x: float, z: float, goal: float) -> Array:
	return ["square","В пути","square",0.4,[x,z],true,false,[goal,z],1.0,name,1,[0,1,2,1,1,2,1,0],27,"",[[goal,z,1.0]]]
func _initialize():
	run.call_deferred()
func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.set_process(false)
	game.running = true
	var focus := Vector3(1.5,0.1,2.0)
	var street := {"0":row("Вера Орлова",2.8,2.2,4.0),"8":row("Катя Лебедева",3.5,2.8,5.0)}
	game.latest = {"minutes":550,"npc_047":street}
	game.boulevard.sync_walkers(0.0,focus)
	var before: Vector3 = game.boulevard.walkers[0].position
	game.boulevard.sync_walkers(0.5,focus)
	check(game.boulevard.walkers[0].visible and game.boulevard.walkers[0].position.x>before.x+0.3,"rigged named inhabitant moves on received path")
	var crowd = game.boulevard.crowd
	crowd.tick(game,0.1,focus)
	check(crowd.authoritative and crowd.circuits.is_empty(),"authority mode skips anonymous lazy route construction")
	check(crowd.visible_ids == [0],"named and anonymous cohorts are disjoint; no duplicates")
	check(crowd.modern.has(0),"near inhabitant keeps detail budget and gets skeletal actor")
	var a: Vector3 = crowd.visible_positions[0] if not crowd.visible_positions.is_empty() else Vector3.ZERO
	crowd.tick(game,0.2,focus)
	check(not crowd.visible_positions.is_empty() and crowd.visible_positions[0].x>a.x,"crowd position interpolates real planned motion")
	game.latest.npc_047 = {}
	game.boulevard.sync_walkers(0.1,focus)
	crowd.tick(game,0.1,focus)
	check(not game.boulevard.walkers[0].visible and crowd.visible_ids.is_empty(),"out-of-view IDs don't produce duplicates or resurrections")
	var bad := row("Строка",1.0,2.0,3.0)
	bad[14] = ["invalid"]
	check(not Routes.valid_public_row(bad),"malformed route data gets ignored")
	if failed == 0: print("PASS authoritative route rendering, skeletal nearby inhabitant, no duplicate or empty fallback")
	quit(failed)
