extends SceneTree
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
	var router=host.npc_routes
	var roads=host.roads
	var timings:=[]
	var full_day := "--full-day" in OS.get_cmdline_user_args()
	for m in range(485,1925 if full_day else 605,5):
		host.world.seconds=(m-480)/0.8
		var t:=Time.get_ticks_usec()
		host.living_city_step(m)
		timings.append(Time.get_ticks_usec()-t)
	var fingerprint:String=roads.catalog_fingerprint()
	if fingerprint.is_empty():printerr("FAIL empty signature ",roads.revision);quit(3);return
	var out:=FileAccess.open("/tmp/pop0494-static-route-catalog-full.txt" if full_day else "/tmp/pop0494-static-route-catalog.txt",FileAccess.WRITE)
	out.store_line("extends RefCounted")
	out.store_line("# Direct AStar results only, generated in actual production main scene with original routes, 485-600 or 485-1920 minutes (headless fixture).")
	out.store_line("const FINGERPRINT := "+JSON.stringify(fingerprint))
	out.store_line("const PATHS := {")
	var cells_total:=0
	for key in router.catalog_capture:
		var path:Array[Vector2i]=router.catalog_capture[key]
		# Run lengths encode the exact ordered grid path, not a newly computed approximation.
		var values:Array[int]=[]
		if not path.is_empty():
			var last:Vector2i=path[0]
			var direction:=Vector2i.ZERO
			var run_length:=0
			for i in range(1,path.size()):
				var d:=path[i]-last
				if run_length>0 and d!=direction:
					values.append_array([direction.x,direction.y,run_length])
					run_length=0
				run_length+=1;direction=d;last=path[i]
			if run_length>0:values.append_array([direction.x,direction.y,run_length])
		cells_total+=path.size()
		out.store_line("	Vector4i(%d,%d,%d,%d): %s,"%[key.x,key.y,key.z,key.w,str(values) if not path.is_empty() else "null"])
	out.store_line("}")
	print("CATALOG ",JSON.stringify({"fingerprint":fingerprint,"revision":roads.revision,"routes":router.catalog_capture.size(),"cells":cells_total,"timing_us":timings}))
	quit(0)
