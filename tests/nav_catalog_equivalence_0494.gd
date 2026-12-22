extends SceneTree
const Routes=preload("res://npc_routes_047.gd")
const Catalog=preload("res://npc_static_route_catalog_0494.gd")
func _initialize():run.call_deferred()
func run():
	if DisplayServer.get_name()!="headless" or FileAccess.file_exists("user://quarter.json"):
		printerr("Use an isolated empty test user directory and headless mode");quit(7);return
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	var deadline:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(2);return
	game.tutorial=false;game.open_world(false);game.set_process(false)
	var host=game.host_server
	var roads=host.roads
	var candidate:=Routes.new();var reference:=Routes.new();reference.catalog_enabled=false
	if roads.catalog_fingerprint()!=Catalog.FINGERPRINT:printerr("FAIL fingerprint ",roads.catalog_fingerprint()," expected ",Catalog.FINGERPRINT);quit(3);return
	var decode_us:=0
	var astar_us:=0
	for key in Catalog.PATHS:
		var t:=Time.get_ticks_usec()
		var a:Array[Vector2i]=roads.grid.get_id_path(Vector2i(key.x,key.y),Vector2i(key.z,key.w))
		astar_us+=Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		var b:=Routes.decode_catalog(key,Catalog.PATHS[key])
		decode_us+=Time.get_ticks_usec()-t
		if a!=b:printerr("FAIL exact path ",key);quit(4);return
	var base:Dictionary=host.world.duplicate(true)
	var wa:Dictionary=base.duplicate(true);var wb:Dictionary=base.duplicate(true)
	var ta:=[];var tb:=[]
	var full_day := "--full-day" in OS.get_cmdline_user_args()
	for m in range(485,1925 if full_day else 605,5):
		for side in ([0,1] if m%2==0 else [1,0]):
			host.world=wa if side==0 else wb
			host.npc_routes=reference if side==0 else candidate
			host.world.seconds=(m-480)/0.8
			var t:=Time.get_ticks_usec();host.living_city_step(m)
			if side==0:ta.append(Time.get_ticks_usec()-t)
			else:tb.append(Time.get_ticks_usec()-t)
		if wa!=wb or reference.cache!=candidate.cache or reference.duration_cache!=candidate.duration_cache:
			printerr("FAIL actual host world/route equivalence minute ",m," cache ",reference.cache.size()," ",candidate.cache.size());quit(5);return
	print("CATALOG_BENCH ",JSON.stringify({"fingerprint":roads.catalog_fingerprint(),"direct_routes":Catalog.PATHS.size(),"astar_us":astar_us,"decode_us":decode_us,"hits":candidate.catalog_hits,"baseline":ta,"candidate":tb,"exact":true}))
	# Validate same configuration and real new blocked cells force fallback.
	var probe: Vector4i = Catalog.PATHS.keys()[0]
	var sample_path:=Routes.decode_catalog(probe,Catalog.PATHS[probe])
	if sample_path.size()<2:printerr("FAIL catalog obstacle probe");quit(6);return
	var probe_point:=Vector2(sample_path[sample_path.size()/2])/4.0
	var ground:float=roads.floor_y(probe_point.y,probe_point.x)
	var prior_revision:int=roads.revision
	roads.block_bounds(AABB(Vector3(probe_point.x-.05,ground+.15,probe_point.y-.05),Vector3(.1,1.,.1)))
	candidate.reset_for(roads)
	if roads.revision<=prior_revision or candidate.catalog_matches:printerr("FAIL tracked obstacle fallback");quit(6);return
	var a:=Vector2i(probe.x,probe.y);var b:=Vector2i(probe.z,probe.w)
	if candidate._route_cells(a,b)!=Routes.route_record(roads.grid.get_id_path(a,b)):printerr("FAIL actual obstacle direct fallback");quit(6);return
	# Explicit external mutation increments revision without tracked bounds; fail closed.
	roads.revision+=1;candidate.reset_for(roads)
	if candidate.catalog_matches or not roads.catalog_fingerprint().is_empty():printerr("FAIL revision fallback");quit(6);return
	print("PASS exact host world, route arrays, directed path corpus and revision fallback")
	quit(0)
