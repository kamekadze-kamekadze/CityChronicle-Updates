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
	var roads=game.host_server.roads
	var candidate:=Routes.new();candidate.reset_for(roads)
	if not candidate.catalog_matches:printerr("FAIL production signature");quit(3);return
	# Incompatible settings are rejected for newly resolved revision/grid.
	roads.grid.jumping_enabled=true
	var changed:=Routes.new();changed.reset_for(roads)
	if changed.catalog_matches:printerr("FAIL setting guard");quit(4);return
	roads.grid.jumping_enabled=false
	var probe:Vector4i=Catalog.PATHS.keys()[0]
	var sample_path:=Routes.decode_catalog(probe,Catalog.PATHS[probe])
	if sample_path.size()<2:printerr("FAIL route fixture");quit(5);return
	var probe_point:=Vector2(sample_path[sample_path.size()/2])/4.0
	var ground:float=roads.floor_y(probe_point.y,probe_point.x)
	var prior_revision:int=roads.revision
	roads.block_bounds(AABB(Vector3(probe_point.x-.05,ground+.15,probe_point.y-.05),Vector3(.1,1.,.1)))
	candidate.reset_for(roads)
	if roads.revision<=prior_revision or candidate.catalog_matches:printerr("FAIL tracked obstacle fallback");quit(6);return
	var a:=Vector2i(probe.x,probe.y);var b:=Vector2i(probe.z,probe.w)
	if candidate._route_cells(a,b)!=Routes.route_record(roads.grid.get_id_path(a,b)):printerr("FAIL actual obstacle direct fallback");quit(6);return
	roads.revision+=1;candidate.reset_for(roads)
	if candidate.catalog_matches or not roads.catalog_fingerprint().is_empty():printerr("FAIL revision fallback");quit(6);return
	if not Routes.decode_catalog(Vector4i(0,0,1,0),[1,0,2]).is_empty() or not Routes.decode_catalog(Vector4i(0,0,1,0),[2,0,1]).is_empty():
		printerr("FAIL corrupt endpoint/run");quit(8);return
	print("PASS catalog production identity, incompatible settings, tracked real obstacle and actual direct fallback, untracked revision and corrupt decode")
	quit(0)
