extends SceneTree
const City=preload("res://city.gd")
func _initialize():run.call_deferred()
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var grid:AStarGrid2D=game.roads.grid
	var bytes:=PackedByteArray()
	bytes.resize(grid.region.size.x*grid.region.size.y)
	var idx:=0
	for y in range(grid.region.position.y,grid.region.end.y):
		for x in range(grid.region.position.x,grid.region.end.x):
			bytes[idx]=1 if grid.is_point_solid(Vector2i(x,y)) else 0
			idx+=1
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	var endpoints:Dictionary={}
	var reachable:Dictionary={}
	for id in City.PLACES:
		var goal:Vector2i=game.roads.nearest(City.PLACES[id][1])
		endpoints[id]=str(goal)
		reachable[id]=not game.roads.route(Vector3(0,.1,2),goal).is_empty()
	game.open_world(false)
	print("NAV_DIGEST ",hash.finish().hex_encode()," region=",grid.region," revision=",game.roads.revision," npc=",game.host_server.world.npc_047.agents.size()," flag=",game.original_street_049.active)
	print("ENDPOINTS ",JSON.stringify(endpoints))
	print("REACHABLE ",JSON.stringify(reachable))
	quit()
