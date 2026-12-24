extends SceneTree
## Run twice in fresh processes: -- baseline and -- prepared. No GPU/FPS inference.
const Art=preload("res://new_city_050/district_art.gd")
func _initialize()->void:run.call_deferred()
func run()->void:
	var use_prefetch:bool="prepared" in OS.get_cmdline_user_args()
	var art:=Art.new();var t:=Time.get_ticks_usec();var h:=art.build_horizon();root.add_child(h)
	var horizon_us:=Time.get_ticks_usec()-t;var rows:Array=[]
	for pass_i in 3:
		art.sync_residency({"1:1":0,"2:1":0})
		for id:String in ["1:1","2:1"]:
			var poll_max:=0;var start:=Time.get_ticks_usec()
			if use_prefetch:
				while true:
					var before:=Time.get_ticks_usec();var state:=art.prepare_cell(id,0)
					poll_max=maxi(poll_max,Time.get_ticks_usec()-before)
					if state:break
					if Time.get_ticks_usec()-start>15000000:printerr("async timeout");quit(1);return
					await process_frame
			var prepared_at:=Time.get_ticks_usec()
			var cell:=art.build_cell(id,0)
			if not cell:printerr("failed cell ",id);quit(1);return
			root.add_child(cell)
			rows.append({"pass":pass_i,"id":id,"prepare_wall_us":prepared_at-start,"max_poll_main_us":poll_max,"activation_main_us":Time.get_ticks_usec()-prepared_at})
			cell.free()
	art.sync_residency({})
	var stats:=art.resource_stats()
	print("LANDMARK_ACTIVATION ",JSON.stringify({"mode":"prepared" if use_prefetch else "baseline","renderer":RenderingServer.get_current_rendering_method(),"horizon_main_us":horizon_us,"rows":rows,"resources_after_evict":stats}))
	h.free()
	quit(0 if stats.errors.is_empty() and stats.resident_landmark_packs==0 else 1)
