extends SceneTree
const Routes = preload("res://npc_routes_047.gd")
const Roads = preload("res://paths.gd")
var failed := 0
func check(condition: bool, label: String) -> void:
	if not condition:
		failed += 1
		print("FAIL ", label)
func _initialize() -> void:
	var navigation := Routes.new()
	var grid := Roads.new()
	for targets in [["yard","cafe"],["cafe","market"],["market","roses"],["court","bank"],["atelier","park"]]:
		var info: Dictionary = navigation.route(targets[0], targets[1], grid)
		check(not info.is_empty(), "reachable " + str(targets))
		for cell in info.get("cells",[]):
			check(grid.grid.region.has_point(cell) and not grid.grid.is_point_solid(cell), "real walkable cell")
	check(navigation.duration("yard","forged",grid) == -1, "no unknown place")
	var agent := {"id":17,"name":"Проверка","phase":"travel","place":"yard","from":"yard","target":"cafe","start":480,"eta":540,"task":"food","is_inside":false,"style":[0,0,0,0,0,0,0],"look":1}
	var a: Vector2 = navigation.position(agent,480,grid)
	var b: Vector2 = navigation.position(agent,510,grid)
	var c: Vector2 = navigation.position(agent,540,grid)
	check(a.distance_to(b) > 3 and b.distance_to(c) > 3, "progress traverses path instead of jump")
	# Two houses in the same district alias still have different real entrances.
	var doors := {"id":17,"phase":"travel","place":"yard","from":"yard","target":"yard","start":480,"eta":500,"from_home_id":6,"target_home_id":9}
	var door_a: Vector2 = navigation.position(doors,480,grid)
	var door_b: Vector2 = navigation.position(doors,500,grid)
	check(door_a.distance_to(Vector2(-27,-20)) < 1.0 and door_b.distance_to(Vector2(-22,-20)) < 1.0,"same alias routes to distinct actual North Street approaches")
	check(navigation.duration("yard","yard",grid,17,6,9) >= 2,"same district house commute takes time")
	doors.phase = "active"
	doors.place_home_id = 9
	doors.home_id = 6
	check(navigation.position(doors,502,grid).distance_to(door_b) < 0.01,"arrival remains at the sampled doorstep even after reassignment")
	var overflow := {"id":17,"place":"yard","home":"yard","home_id":97,"is_inside":true,"task":"sleep"}
	check(navigation.position(overflow,502,grid).distance_to(Vector2(-23,-28)) < 1.0,"communal overflow uses original district entrance")
	var world := {"npc_047":{"agents":{"17":agent,"18":agent.duplicate(true)}}}
	world.npc_047.agents["18"].is_inside = true
	world.npc_047.agents["18"].phase = "act"
	var snapshot := navigation.snapshot(world,{"place":"yard","tx":b.x*4,"tz":b.y*4},510,grid)
	check(snapshot.has("17") and not snapshot.has("18"), "near bounded projection and logical interior hidden")
	var row: Array = snapshot.get("17",[])
	check(row.size() >= 9 and row[5] and row[4].size()==2,"wire row has position + motion")
	for key in [0,5,71,175]:
		navigation.route("park","bakery",grid,key)
	check(navigation.cache.size() <= Routes.CACHE_LIMIT, "capped route cache")
	if failed == 0: print("PASS authoritative walkable NPC routes, motion + visibility and bounded cache")
	quit(failed)
