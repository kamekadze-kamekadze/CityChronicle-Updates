extends SceneTree
const City=preload("res://city.gd")
var dest:String
var game:Node
var failures:=0
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if not dest.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func capture(id:String,pos:Vector3,target:Vector3,minute:int,place:String):
	game.camera.position=pos
	game.camera.look_at(target)
	game.district.clock=-1
	game.district.update(game,minute,place)
	for i in 7:await process_frame
	var image:=root.get_texture().get_image()
	if image.save_png(dest.path_join(id+".png"))!=OK:failures+=1
	print("ACTUAL_COMMERCIAL_CAPTURE ",id," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func run():
	DirAccess.make_dir_recursive_absolute(dest)
	seed(490049)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.nickname.text="QA stores";game.capital.select(2);game.open_world(false)
	if not game.running:quit(3);return
	var h=game.host_server
	game.graphics_settings.choose("medium")
	# Actual renderer (not dummy) must report the submitted full transforms.
	for batch in (game.original_street_049.skyline_batches if "skyline_batches" in game.original_street_049 else []):
		for i in batch.multimesh.instance_count:
			var at:Vector3=batch.get_meta("original_049_tower_anchors")[i]
			var expected:Transform3D=Transform3D(Basis.IDENTITY,at)*batch.get_meta("original_049_mesh_transform")
			var actual:Transform3D=batch.multimesh.get_instance_transform(i)
			if not actual.is_equal_approx(expected):failures+=1
	print("RENDER_SKYLINE_TRANSFORMS failures=",failures)
	game.set_process(false)
	game.ui.hide()
	var mon:=root.get_node_or_null("PerformanceMonitor")
	if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=true
	if OS.get_environment("CC049_STOPS_SHORT")=="1":
		await capture("west_stop_day",Vector3(-7,4.2,10.5),Vector3(-10,1.25,13.2),720,"street")
		await capture("east_stop_day",Vector3(7,4.2,10.5),Vector3(10,1.25,13.2),720,"street")
		quit(4 if failures else 0);return
	await capture("market_bakery_day",Vector3(-20,6,6),Vector3(-20,2,17),720,"street")
	await capture("bank_clinic_day",Vector3(20,6,6),Vector3(20,2,17),720,"street")
	for id in City.SHOPS:
		if OS.get_environment("CC049_COMMERCIAL_COMPARE")=="1" and id!="market":continue
		var x:float=City.PLACES[id][1].x
		var p:Dictionary=h.world.players[h.owner]
		game.show_world(h.request({"key":h.owner,"seq":int(p.seq)+1,"action":id}))
		if game.me.place!=id:failures+=1
		game.boulevard.fronts[id].visible=false
		await capture(id+"_inside",Vector3(x+1.1,4.4,11.5),Vector3(x-.3,.8,18.5),720,id)
	if OS.get_environment("CC049_COMMERCIAL_COMPARE")=="1":
		await capture("skyline_day",Vector3(14,12,4),Vector3(0,4,-30),720,"street")
		print("COMPARE_DONE npc=",h.world.npc_047.agents.size()," failures=",failures)
		quit(4 if failures else 0);return
	await capture("west_stop_day",Vector3(-13,3.2,11.2),Vector3(-10,1.2,13.4),720,"street")
	await capture("east_arterial_day",Vector3(33,5.1,16.5),Vector3(23,1.8,8.8),720,"street")
	await capture("skyline_day",Vector3(14,12,4),Vector3(0,4,-30),720,"street")
	await capture("bank_clinic_night",Vector3(20,6,6),Vector3(20,2,17),1320,"street")
	print("COMMERCIAL_CAPTURES_DONE shops=",game.original_street_049.commercial_shops.size()," skyline=",game.original_street_049.skyline_count," npc=",h.world.npc_047.agents.size()," failures=",failures)
	quit(4 if failures else 0)
