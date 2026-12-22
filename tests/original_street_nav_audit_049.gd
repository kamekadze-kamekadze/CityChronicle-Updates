extends SceneTree
## Audits authored solid prop anchors against existing authoritative grid.
## No changes to the grid, saves, player progress, occupation or economy.
## This is an explicit failure detector, not a route approval certificate.
const City=preload("res://city.gd")
const Life=preload("res://life.gd")
var errors:=0
func _initialize(): run.call_deferred()
func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	if not game.boot_ready or not game.original_street_049.active:quit(2);return
	var roads=game.roads
	var obstacles:Dictionary={}
	for x in [-12,-9,-3,3,9,12]:obstacles["tree_%d"%x]=Vector2(x,5)
	for pt in [Vector2(-10.8,5.75),Vector2(10.8,5.75),Vector2(-11,11.45),Vector2(11,11.45),Vector2(0,4),Vector2(8.31,12.86),Vector2(11.66,12.86),Vector2(8.31,13.75),Vector2(11.66,13.75),Vector2(-8.28,2.41),Vector2(-3.92,2.41),Vector2(-8.5,5.65),Vector2(-3.5,5.65),Vector2(3.5,5.65),Vector2(8.5,5.65)]:obstacles[str(pt)]=pt
	var mismatches:Array[String]=[]
	for k in obstacles:
		var p:Vector2=obstacles[k]
		var c:Vector2i=Vector2i((p*4).round())
		var solid:bool=roads.grid.is_point_solid(c)
		print("OBSTACLE ",k," pos=",p," solid=",solid)
		if not solid:mismatches.append(k)
	var origin:=Vector3(0,.1,0.9)
	for name in ["square","cafe","home","west_bus","east_bus","east_exit","west_exit","market","park"]:
		if not City.PLACES.has(name):continue
		var goal:Vector2i=roads.nearest(City.PLACES[name][1])
		var route:Array=roads.route(origin,goal)
		print("REACH ",name," goal=",goal," points=",route.size())
		if name=="east_exit" and goal!=Vector2i(40,50):errors+=1;printerr("FAIL east exit moved")
		if route.is_empty():errors+=1
	print("NAV_AUDIT revision=",roads.revision," open_obstacle_anchors=",mismatches," unreachable=",errors)
	quit(4 if not mismatches.is_empty() or errors else 0)
