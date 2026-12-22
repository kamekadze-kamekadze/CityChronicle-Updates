extends SceneTree
const Roads=preload("res://paths.gd")
const Routes=preload("res://npc_routes_047.gd")
const City=preload("res://city.gd")
func _initialize():
	var roads:=Roads.new()
	var router:=Routes.new()
	var names:=City.PLACES.keys()
	var old_us:=0
	var jump_us:=0
	var oct_us:=0
	var diff:=0
	var oct_diff:=0
	var path_diff:=0
	var n:=0
	for i in 48:
		var a=router.entrance(names[i%names.size()],roads,i)
		var b=router.entrance(names[(i*7+9)%names.size()],roads,i)
		if a==null or b==null:continue
		var t:=Time.get_ticks_usec()
		var old=roads.grid.get_id_path(a,b)
		old_us+=Time.get_ticks_usec()-t
		roads.grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		t=Time.get_ticks_usec()
		var oct=roads.grid.get_id_path(a,b)
		oct_us+=Time.get_ticks_usec()-t
		roads.grid.jumping_enabled=true
		t=Time.get_ticks_usec()
		var jump=roads.grid.get_id_path(a,b)
		jump_us+=Time.get_ticks_usec()-t
		roads.grid.jumping_enabled=false
		roads.grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_EUCLIDEAN
		var ro:=Routes.route_record(old)
		var rj:=Routes.route_record(jump)
		var rt:=Routes.route_record(oct)
		if not is_equal_approx(float(ro.get("distance",-1)),float(rj.get("distance",-1))):diff+=1;print("JUMP diff ",a," ",b," ",ro.get("distance")," ",rj.get("distance"))
		if not is_equal_approx(float(ro.get("distance",-1)),float(rt.get("distance",-1))):oct_diff+=1
		if old!=oct:path_diff+=1
		for k in range(1,jump.size()):
			var v:Vector2i=jump[k]-jump[k-1]
			var extent:=maxi(absi(v.x),absi(v.y))
			if v.x!=0 and v.y!=0 and absi(v.x)!=absi(v.y):printerr("not straight ",v);quit(2);return
			var step:=Vector2i(signi(v.x),signi(v.y))
			for j in range(1,extent+1):
				var cell:Vector2i=jump[k-1]+step*j
				if roads.grid.is_point_solid(cell):printerr("solid jump ",cell);quit(3);return
				if step.x!=0 and step.y!=0 and (roads.grid.is_point_solid(cell-Vector2i(step.x,0)) or roads.grid.is_point_solid(cell-Vector2i(0,step.y))):printerr("corner clip ",cell);quit(4);return
		n+=1
	print("JPS_PROBE count ",n," old_us ",old_us," oct_us ",oct_us," jump_us ",jump_us," length different ",diff," oct diff ",oct_diff," oct cell path diff ",path_diff)
	quit(0)
