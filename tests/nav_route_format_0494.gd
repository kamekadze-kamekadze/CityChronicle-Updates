extends SceneTree
const Roads=preload("res://paths.gd")
const Routes=preload("res://npc_routes_047.gd")
const City=preload("res://city.gd")
func _initialize():run.call_deferred()
static func original(cells:Array[Vector2i])->Dictionary:
	if cells.is_empty():return {}
	var corners:=PackedVector2Array([Vector2(cells.front())/4.0])
	var lengths:=PackedFloat32Array([0.0])
	var total:=0.0
	for i in range(1,cells.size()):
		if i<cells.size()-1 and cells[i]-cells[i-1]==cells[i+1]-cells[i]:continue
		var p:=Vector2(cells[i])/4.0
		total+=corners[-1].distance_to(p)
		corners.append(p)
		lengths.append(total)
	return {"cells":cells,"corners":corners,"distance":total,"lengths":lengths}
static func optimized(cells:Array[Vector2i])->Dictionary:
	if cells.is_empty():return {}
	var corners:=PackedVector2Array([Vector2(cells[0])/4.0])
	var lengths:=PackedFloat32Array([0.0])
	var total:=0.0
	var previous:Vector2i=cells[0]
	var direction:=Vector2i.ZERO
	for i in range(1,cells.size()):
		var cell:Vector2i=cells[i]
		var next_direction:=cell-previous
		if i>1 and next_direction!=direction:
			var point:=Vector2(previous)/4.0
			total+=corners[-1].distance_to(point)
			corners.append(point);lengths.append(total)
		previous=cell
		direction=next_direction
	if cells.size()>1:
		var point:=Vector2(previous)/4.0
		total+=corners[-1].distance_to(point)
		corners.append(point);lengths.append(total)
	return {"cells":cells,"corners":corners,"distance":total,"lengths":lengths}
func stats(a:Array)->Dictionary:
	a.sort();return {"median_us":a[a.size()/2],"max_us":a[-1],"total_us":a.reduce(func(x,y):return x+y,0)}
func run():
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(2);return
	game.tutorial=false;game.open_world(false);game.set_process(false)
	var roads=game.roads
	var router:=Routes.new()
	var names:=City.PLACES.keys()
	var astar:=[]
	var paths:=[]
	var nonempty:=0
	var cell_count:=0
	for i in 120:
		var a=router.entrance(names[i%names.size()],roads,i)
		var b=router.entrance(names[(i*7+9)%names.size()],roads,i)
		if a==null or b==null:continue
		var t:=Time.get_ticks_usec()
		var path:Array[Vector2i]=roads.grid.get_id_path(a,b)
		astar.append(Time.get_ticks_usec()-t)
		paths.append(path)
		cell_count+=path.size()
		if not path.is_empty():nonempty+=1
		if original(path)!=optimized(path):printerr("FAIL path format ",a," ",b);quit(1);return
	var a_times:=[]
	var b_times:=[]
	for pass_id in 16:
		for path in paths:
			for side in ([0,1] if pass_id%2==0 else [1,0]):
				var t:=Time.get_ticks_usec()
				if side==0:original(path);a_times.append(Time.get_ticks_usec()-t)
				else:optimized(path);b_times.append(Time.get_ticks_usec()-t)
	print("ROUTE_FORMAT ",JSON.stringify({"grid_revision":roads.revision,"paths":paths.size(),"nonempty":nonempty,"cells":cell_count,"astar":stats(astar),"baseline":stats(a_times),"candidate":stats(b_times),"samples":a_times.size(),"exact":true}))
	quit(0)
