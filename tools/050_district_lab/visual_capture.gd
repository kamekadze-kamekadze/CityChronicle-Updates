extends SceneTree
## Off-device preview of the actual district, not an Android performance test.
func draw_still()->void:RenderingServer.force_draw(false)
func _initialize()->void:run.call_deferred()
func run()->void:
	var out:=OS.get_environment("CITY050_VISUAL_OUT")
	if not out.is_absolute_path() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile":quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK or change_scene_to_file("res://new_city_050/district.tscn")!=OK:quit(3);return
	for i in 30:
		await process_frame
		if current_scene!=null and current_scene.get("ready_for_play"):break
	var w=current_scene
	if w==null or not w.get("ready_for_play"):quit(4);return
	for record in [["day_quay",Vector3(7,0,34),-.30,.21],["street_day",Vector3(-15,0,6),.06,.15],["street_night",Vector3(-15,0,6),.06,.15],["cafe_night",Vector3(-17.17,0,-6.45),.05,.25]]:
		w.play.player.position=record[1];w.play.yaw=record[2];w.play.pitch=record[3]
		if record[0]=="street_night":w.minute=1320.0;w.update_light()
		if record[0]=="cafe_night":
			var deadline:=Time.get_ticks_msec()+30000
			while Time.get_ticks_msec()<deadline:
				await process_frame
				if w.cafe.ready_for_entry():break
			w.play._interaction()
			if not w.play.is_inside():printerr("Café not entered");quit(5);return
		# Wait until authored visual cells for the located camera are ready.
		var deadline:=Time.get_ticks_msec()+30000
		var ready:=false
		for i in 2400:
			await process_frame
			var state:Dictionary=w.stream.stats()
			if state.get("queued",1)==0 and i>=8:ready=true;break
			if Time.get_ticks_msec()>deadline:break
		if not ready:printerr("Visual cells never settled for ",record[0]);quit(7);return
		call_deferred("draw_still")
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image==null or image.is_empty() or image.save_png(out.path_join(record[0]+".png"))!=OK:quit(6);return
		print("DISTRICT050_SOURCE_FRAME ",JSON.stringify({"name":record[0],"shot_size":[image.get_width(),image.get_height()],"camera":str(w.play.get_camera().global_transform),"phase":w.phase,"renderer":RenderingServer.get_video_adapter_name()}))
	print("PASS district four software Vulkan source frames");quit()
