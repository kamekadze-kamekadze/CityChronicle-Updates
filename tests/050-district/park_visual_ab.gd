extends SceneTree
## Same real world, camera, lighting, player & NPCs for both captures.
## Use software Vulkan only as a visual check; no FPS interpretation.
const Art=preload("res://new_city_050/district_art.gd")
func _initialize()->void:run.call_deferred()
func draw_still()->void:RenderingServer.force_draw(false)
func _still(path:String)->bool:
	for i in 2:await process_frame
	call_deferred("draw_still")
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	return image!=null and not image.is_empty() and image.save_png(path)==OK
func run()->void:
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
	var settled:=false
	for i in 400:
		await process_frame
		if i>=30 and w.stream.stats().queued==0:settled=true;break
	if not settled:quit(5);return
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
	print("PARK_VISUAL_AB ",JSON.stringify({"cells":original.size(),"adapter":RenderingServer.get_video_adapter_name(),"target":"real same-scene player/NPC freeze; day+night"}))
	quit(0)
