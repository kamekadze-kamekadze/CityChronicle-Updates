extends SceneTree
## Same real world, camera, lighting, player & NPCs for both captures.
## Use software Vulkan only as a visual check; no FPS interpretation.
const Art=preload("res://new_city_050/district_art.gd")
func _initialize()->void:run.call_deferred()
func draw_still()->void:RenderingServer.force_draw(false)
func _still(path:String)->bool:
	var started:=Time.get_ticks_msec()
	for i in 2:await process_frame
	call_deferred("draw_still")
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var ok:=image!=null and not image.is_empty() and image.save_png(path)==OK
	print("PARK_STILL ",path.get_file()," render_wall_ms=",Time.get_ticks_msec()-started," saved=",ok)
	return ok

# CI-only orderly teardown of the actual test scene. Stop producers before
# completing outstanding ResourceLoader handles; queued but unrequested work
# isn't started at shutdown. Keep all errors and let the outer timeout fail.
func drain_test_scene(w:Node, started:int)->bool:
	w.process_mode=Node.PROCESS_MODE_DISABLED
	var latest_population=w.get("population").get("resources")
	var latest_art=w.get("art")
	var latest_cafe=w.get("cafe")
	var pending:Array[String]=[]
	for p in latest_population.get("pending").keys():pending.append(str(p))
	for p in latest_art.get("_requests").keys():pending.append(str(p))
	var cafe_path:=str(latest_cafe.get("_request"))
	if not cafe_path.is_empty():pending.append(cafe_path)
	print("DISTRICT_CLEANUP_BEGIN elapsed_ms=",Time.get_ticks_msec()-started," pending=",JSON.stringify(pending))
	var deadline:=Time.get_ticks_msec()+60000
	while not pending.is_empty():
		if Time.get_ticks_msec()>=deadline:
			printerr("DISTRICT_CLEANUP timeout waiting for ",pending)
			return false
		for i in range(pending.size()-1,-1,-1):
			var path:String=pending[i]
			var status:=ResourceLoader.load_threaded_get_status(path)
			if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
			if status!=ResourceLoader.THREAD_LOAD_LOADED:
				printerr("DISTRICT_CLEANUP failed request ",path," status=",status)
				return false
			if ResourceLoader.load_threaded_get(path)==null:
				printerr("DISTRICT_CLEANUP null resource ",path)
				return false
			pending.remove_at(i)
		if not pending.is_empty():await create_timer(.01).timeout
	# Drop auxiliary RefCounted handles before the scene is freed, then flush
	# the render server after actual removal rather than quitting mid-frame.
	latest_population=null;latest_art=null;latest_cafe=null
	w.queue_free()
	for i in 3:await process_frame
	if is_instance_valid(w):
		printerr("DISTRICT_CLEANUP scene was not freed")
		return false
	print("DISTRICT_CLEANUP scene freed elapsed_ms=",Time.get_ticks_msec()-started)
	# Only teardown: restore Godot\'s normal render loop after freeing the scene.
	# Disabling the loop was necessary for fast software stills, not standard play.
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	if RenderingServer.has_method("force_sync"):RenderingServer.call("force_sync")
	print("DISTRICT_CLEANUP_COMPLETE elapsed_ms=",Time.get_ticks_msec()-started)
	return true

func run()->void:
	var started:=Time.get_ticks_msec()
	var out:=OS.get_environment("CITY050_VISUAL_OUT")
	if not out.is_absolute_path() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	if change_scene_to_file("res://new_city_050/district.tscn")!=OK:quit(3);return
	var deadline:=Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if current_scene!=null and current_scene.get("ready_for_play"):break
	var w=current_scene
	if w==null or not w.get("ready_for_play") or w.variant!="stock":quit(4);return
	w.play.player.position=Vector3(29,0,20);w.play.yaw=-PI*.43;w.play.pitch=.25
	w.minute=780.;w.update_light()
	# 400 accelerated ticks are NOT a resource-loading deadline. The packed
	# scene has real asynchronous GLB/PBR preparation and software-RD work.
	var settled:=false
	var ticks:=0
	var next_progress:=0
	var settle_deadline:=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<settle_deadline:
		await process_frame
		ticks+=1
		var state:Dictionary=w.stream.stats()
		var preparation:Dictionary=state.get("resource_preparation",{})
		if Time.get_ticks_msec()>=next_progress:
			print("PARK_SETTLE elapsed_ms=",Time.get_ticks_msec()-started," ticks=",ticks," queued=",state.queued," loaded=",state.loaded," in_flight=",preparation.get("in_flight",-1)," error_count=",state.build_errors)
			next_progress=Time.get_ticks_msec()+5000
		if int(state.build_errors)>0 or not preparation.get("errors",{}).is_empty():break
		if ticks>=30 and int(state.queued)==0 and int(state.loaded)>0:
			settled=true;break
	if not settled:
		printerr("PARK_SETTLE_FAILED ",JSON.stringify(w.stream.stats()))
		var clean:=await drain_test_scene(w,started)
		print("PARK_SETTLE_FAILURE_CLEANUP ",clean)
		quit(5);return
	print("PARK_SETTLED elapsed_ms=",Time.get_ticks_msec()-started," ticks=",ticks," stats=",JSON.stringify(w.stream.stats()))
	w.set_process(false);w.play.set_physics_process(false)
	# Fixed camera focus keeps the water out of this orthographic park
	# foreground check. Keep the actual scene and all existing NPC/transports.
	for n in w.get_children():
		if n is CanvasLayer:n.hide()
	var original:Dictionary=w.stream._resident
	var art:=Art.new();art.set_park_optimization(true);art.set_night(w.night)
	var replacements:Dictionary={}
	if not await _still(out.path_join("park_day_stock.png")):quit(6);return
	for id in original:
		var rec:Dictionary=original[id];var fresh:=art.build_cell(String(id),int(rec.level))
		if fresh==null:quit(7);return
		w.stream.add_child(fresh);rec.node.hide();fresh.visible=true;replacements[id]=fresh
	if not await _still(out.path_join("park_day_spatial.png")):quit(8);return
	for id in replacements:replacements[id].hide();original[id].node.show()
	w.minute=1320.;w.update_light();art.set_night(true)
	if not await _still(out.path_join("park_night_stock.png")):quit(9);return
	for id in replacements:replacements[id].show();original[id].node.hide()
	if not await _still(out.path_join("park_night_spatial.png")):quit(10);return
	var evidence:Dictionary={"cells":original.size(),"adapter":RenderingServer.get_video_adapter_name(),"target":"real same-scene player/NPC freeze; day+night","elapsed_ms":Time.get_ticks_msec()-started}
	print("PARK_CAPTURE_COMPLETE ",JSON.stringify(evidence))
	# Replacement roots are owned by w.stream; release test-only cache refs.
	original={};replacements.clear();art=null
	if not await drain_test_scene(w,started):quit(11);return
	print("PARK_VISUAL_AB ",JSON.stringify(evidence))
	quit(0)
