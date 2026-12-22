extends SceneTree
const Routes=preload("res://npc_routes_047.gd")
const Roads=preload("res://paths.gd")
var errors:=0
func check(ok:bool,label:String):
	if not ok: errors+=1;printerr("FAIL ",label)
func _initialize():
	var road:=Roads.new()
	var nav:=Routes.new()
	var a:=nav.duration("yard","cafe",road,17,6,0,-1,1)
	check(a>0,"initial route")
	# Simulate geometry eviction under bounded path pressure. A duration query
	# need not reconstruct the same path solely to estimate arrival.
	nav.cache.clear();nav.route_keys.clear()
	check(nav.duration("yard","cafe",road,17,6,0,-1,1)==a,"same duration")
	check(nav.cache.is_empty(),"scalar duration survives geometry eviction")
	var b=nav.entrance("cafe",road,17,0,1)
	road.grid.set_point_solid(b)
	road.revision+=1
	check(nav.duration("yard","cafe",road,17,6,0,-1,1)==-1,"invalidate on blocked endpoint")
	road.grid.set_point_solid(b,false);road.revision+=1
	check(nav.duration("yard","cafe",road,17,6,0,-1,1)==a,"invalidate negative entry on reopened route")
	var other:=Routes.new()
	var cases:=[["park","bakery",0,0,0,-1,-1],["yard","yard",17,6,9,-1,-1],["square","cafe",3,0,0,-1,1],["clinic","market",19,0,0,-1,-1]]
	for x in cases:
		var ref=other.route(x[0],x[1],road,x[2],x[3],x[4],x[5],x[6])
		var expect:int=-1 if ref.is_empty() else maxi(1,ceili(float(ref.distance)/Routes.METERS_PER_MINUTE))
		check(nav.duration(x[0],x[1],road,x[2],x[3],x[4],x[5],x[6])==expect,"walkable route distance unchanged")
	print("PASS bounded duration cache" if errors==0 else "FAIL duration cache")
	quit(1 if errors else 0)
