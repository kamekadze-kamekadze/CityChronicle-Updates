extends SceneTree
## Production crowd path in main.tscn using a controlled public snapshot
## of twenty actual persistent residents. No duplicate/new resident authority.
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,s:String):
	if not ok:failures+=1;printerr("FAIL ",s)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var end:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<end:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false;game.open_world(false);game.set_process(false)
	game.graphics_settings.choose("ultra")
	var crowd=game.boulevard.crowd
	var actual:Dictionary=game.host_server.world.npc_047.agents
	var public:Dictionary={}
	for i in range(8,28):
		var r:Dictionary=actual[str(i)]
		var index:=i-8
		var x:float=-5.0+float(index%5)*2.4
		var z:float=2.4+float(index/5)*1.1
		var point:Vector2i=game.roads.nearest(Vector2(x,z))
		var goal:Vector2i=game.roads.nearest(Vector2(x+.65,z))
		var p:Vector3=game.roads.point(point)
		var q:Vector3=game.roads.point(goal)
		public[str(i)]=["square","В пути","square",.4,[p.x,p.z],true,false,[q.x,q.z],1.,r.name,r.look,r.style,r.age,"",[[q.x,q.z,1.0]]]
	game.latest.npc_047=public
	var focus:=Vector3(0,.1,4.)
	var peak_created:=0
	var peak_rebuilds:=0
	for frame in 40:
		var before:int=crowd.modern.size()
		crowd.tick(game,.04,focus)
		peak_created=maxi(peak_created,crowd.modern.size()-before)
		peak_rebuilds=maxi(peak_rebuilds,crowd.professional_rebuilds)
		await process_frame
	check(crowd.visible_ids.size()>=18,"existing visible population preserved")
	check(crowd.professional_pending==0,"no prior visual lane after warmup")
	check(crowd.professional_visible==crowd.visible_ids.size(),"all visible production actors professional")
	check(crowd.lane_count==0,"legacy lane empty after controlled warmup")
	# Profile changes on all already-created actors must also honor
	# the actual visual rebuilding budget, not merely dictionary growth.
	game.graphics_settings.set_custom("shadows",0)
	for tick in 30:
		crowd.tick(game,.04,focus)
		peak_rebuilds=maxi(peak_rebuilds,crowd.professional_rebuilds)
		await process_frame
	check(peak_rebuilds<=2,"actual rig rebuild budget includes profile change")
	check(crowd.professional_upgrade_pending==0,"all queued graphic updates complete")
	check(crowd.professional_visible==crowd.visible_ids.size(),"no visible old fallback during profile handoff")
	check(peak_created<=2,"existing creation budget stays <=2")
	var far:=0
	for id in crowd.modern:
		var v=crowd.modern[id].visual
		check(v.professional_active,"actual crowd actor "+str(id))
		if v.lod==2:far+=1
	check(far>0,"professional distant LOD actually in use")
	check(actual.size()==176,"176 logical residents remain")
	print("ORIGINAL_CROWD visible=",crowd.visible_ids.size()," professional=",crowd.professional_visible," pending=",crowd.professional_pending," far_lod=",far," peak_new_per_tick=",peak_created," peak_rig_rebuilds_per_tick=",peak_rebuilds," registry=",actual.size()," failures=",failures)
	var out:=OS.get_environment("CC049_CAPTURE")
	if not out.is_empty() and DisplayServer.get_name()!="headless":
		game.graphics_settings.choose("ultra")
		for tick in 30:
			crowd.tick(game,.04,focus)
			await process_frame
		check(crowd.professional_visible==crowd.visible_ids.size(),"ultra reselect preserves professional coverage")
		DirAccess.make_dir_recursive_absolute(out)
		game.ui.hide()
		Engine.max_fps=0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var mon:=root.get_node_or_null("PerformanceMonitor")
		if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
		for label in game.find_children("*","Label3D",true,false):
			if label.get_parent().has_meta("mobile"):label.hide()
		game.camera.position=Vector3(8,4.5,12)
		game.camera.look_at(Vector3(0,1.1,4.))
		game.district.clock=-1;game.district.update(game,720,"square")
		for frame in 20:await process_frame
		var frame_ms:Array[float]=[]
		var ts:=Time.get_ticks_usec()
		for sample in 18:
			await process_frame
			var now:=Time.get_ticks_usec();frame_ms.append(float(now-ts)/1000.);ts=now
		var f:=FileAccess.open(out.path_join("crowd.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify({"scene":"res://main.tscn","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"profile":game.graphics_settings.mode,"fixed_camera":true,"synthetic_public_snapshot":true,"frames":frame_ms,"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"visible":crowd.visible_ids.size(),"professional":crowd.professional_visible,"pending":crowd.professional_pending}))
		f.close()
		var image:=root.get_texture().get_image()
		if image.save_png(out.path_join("crowd.png"))!=OK:failures+=1
	quit(4 if failures else 0)
