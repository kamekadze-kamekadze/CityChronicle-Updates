extends SceneTree
## Uses real production skyline anchor layout and the exact production
## visibility state machine; synthetic copies use lightweight Node3D handles.
## Measures CPU selection only, not geometry residency nor rendering.
const Lod=preload("res://original_skyline_lod_049.gd")
var failures:=0
func _initialize():run.call_deferred()
func require_ok(ok:bool,what:String):
	if not ok:failures+=1;printerr("FAIL ",what)
func legacy(lod, camera:Vector3):
	if not lod.active or camera.distance_squared_to(lod.last_camera)<.04:return
	lod.last_camera=camera
	for cell in lod.cells.values():
		var d:=INF
		for p in cell.anchors:d=minf(d,Vector2(camera.x-p.x,camera.z-p.z).length())
		var far:bool=lod.is_far(d,cell.is_far)
		if far!=cell.is_far:cell.is_far=far;cell.near.visible=not far;cell.far.visible=far
func make_copy(source, factor:int,root_:Node3D):
	var lod=Lod.new()
	lod.active=true
	for copy in factor:
		# Exact multiples of CELL preserve original tile assignment.
		var offset:=Vector3(320*(copy%10),0,320*int(copy/10))
		for tile in source.cells:
			var orig:Dictionary=source.cells[tile]
			var n:=Node3D.new();var f:=Node3D.new();root_.add_child(n);root_.add_child(f);f.hide()
			var points:Array=[]
			for p in orig.anchors:points.append(p+offset)
			lod.cells[Lod.tile_of(points[0])]={"near":n,"far":f,"anchors":points,"is_far":false}
	return lod
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	game.set_process(false)
	var source=game.original_street_049.skyline_lod
	require_ok(source.active and source.cells.size()>0,"production cells")
	var routes:Array[Vector3]=[]
	var rng:=RandomNumberGenerator.new();rng.seed=494
	for i in 600:
		var p:=Vector3(float(i%150)-75,8,float(i%90)-45)
		if i%25==0:p+=Vector3(rng.randi_range(0,9)*320,0,rng.randi_range(0,4)*320)
		routes.append(p)
	for factor in [1,2,5,10,25,50]:
		var fixture:=Node3D.new();root.add_child(fixture)
		var a=make_copy(source,factor,fixture);var b=make_copy(source,factor,fixture)
		require_ok(a.cells.size()==source.cells.size()*factor,"exact replicated cell count")
		var old_times:Array[int]=[];var new_times:Array[int]=[];var max_examined:=0;var max_near:=0
		for trial in 3:
			var old_total:=0;var new_total:=0
			for i in routes.size():
				var t:=Time.get_ticks_usec();legacy(a,routes[i]);old_total+=Time.get_ticks_usec()-t
				t=Time.get_ticks_usec();b.update(routes[i]);new_total+=Time.get_ticks_usec()-t
				if i>0:max_examined=maxi(max_examined,b.last_cells_examined)
				var count_near:=0
				for cell in b.cells.values():
					if not cell.is_far:count_near+=1
				max_near=maxi(max_near,count_near)
				for tile in a.cells:
					var ac:Dictionary=a.cells[tile];var bc:Dictionary=b.cells[tile]
					if ac.is_far!=bc.is_far or ac.near.visible!=bc.near.visible or ac.far.visible!=bc.far.visible:
						require_ok(false,"visibility/hysteresis mismatch");break
			old_times.append(old_total);new_times.append(new_total)
		print("SKYLINE_SCALE_0494 factor=",factor," cells=",a.cells.size()," routes=600 old_us=",old_times," new_us=",new_times," max_examined=",max_examined," max_near=",max_near)
		fixture.free()
	print("SKYLINE_SCALE_DONE failures=",failures)
	quit(0 if failures==0 else 4)
