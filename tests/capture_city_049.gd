extends SceneTree
var dest: String
var failed := false
var profile := "medium"
var samples := 18
var warmup := 8
var uncapped := false
var fast_boot := false
func _initialize():
	dest = OS.get_environment("CC049_CAPTURE")
	if not OS.get_environment("CC049_PROFILE").is_empty(): profile=OS.get_environment("CC049_PROFILE")
	if not OS.get_environment("CC049_SAMPLES").is_empty(): samples=clampi(int(OS.get_environment("CC049_SAMPLES")),18,900)
	if not OS.get_environment("CC049_WARMUP").is_empty(): warmup=clampi(int(OS.get_environment("CC049_WARMUP")),8,600)
	uncapped=OS.get_environment("CC049_UNCAPPED")=="1"
	fast_boot=OS.get_environment("CC049_FAST_BOOT")=="1"
	if profile not in ["medium","ultra"]:
		quit(2);return
	if DisplayServer.get_name()=="headless" or not dest.is_absolute_path() or FileAccess.file_exists("user://quarter.json"):
		quit(2); return
	run.call_deferred()

func capture(game, key: String, pos: Vector3, target: Vector3, minute: int):
	game.camera.position = pos
	game.camera.look_at(target)
	game.district.update(game,minute,"")
	if fast_boot: RenderingServer.render_loop_enabled=true
	for _i in range(warmup): await process_frame
	var points: Array[float] = []
	var calls: Array[int] = []
	var prims: Array[int] = []
	var t := Time.get_ticks_usec()
	for _i in range(samples):
		await process_frame
		var now := Time.get_ticks_usec()
		points.append(float(now-t)/1000.0);t=now
		calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		prims.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var img := root.get_texture().get_image()
	if img == null or img.save_png(dest.path_join(key+".png")) != OK:
		failed=true; print("FAIL ",key); return
	var f := FileAccess.open(dest.path_join(key+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"frame_ms":points,"draw_calls":calls,"primitives":prims,"camera":str(game.camera.global_transform),"minute":minute,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"gpu_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"profile":profile,"settings":game.graphics_settings.values.duplicate(),"samples":samples,"warmup_frames":warmup,"fps_cap":Engine.max_fps,"vsync_mode":DisplayServer.window_get_vsync_mode(),"window_size":str(root.size),"render_scale":root.scaling_3d_scale,"simulation_paused":true,"render_loop_paused_during_boot":fast_boot,"weather":game.district.weather,"camera_fov":game.camera.fov}))
	print("CAPTURE ",key)

func run():
	DirAccess.make_dir_recursive_absolute(dest)
	if fast_boot: RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	var deadline := Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	if not game.boot_ready: quit(3);return
	game.tutorial=false;game.open_world(false)
	if not game.running or game.latest.is_empty(): quit(4);return
	await process_frame
	game.graphics_settings.choose(profile)
	if uncapped:
		Engine.max_fps=0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.set_process(false)
	# Fixed cameras and simulation paused: rendering-only, not gameplay FPS.
	game.ui.hide()
	var cases := [
		["overview",Vector3(14,26,34),Vector3(0,3,-1),720],
		["square",Vector3(10,9,13),Vector3(0,1,0),720],
		["residential",Vector3(15,10,10),Vector3(6,6,-2),720],
		["commercial",Vector3(-15,7,7),Vector3(-6,1.5,-1),720],
		["road",Vector3(-15,3.3,6),Vector3(10,0.2,9),720],
		["vegetation",Vector3(8,4,17),Vector3(0,1.5,19),720],
		["facade",Vector3(14,6,14),Vector3(6,6,-2),720],
		["entrance",Vector3(5.8,2,5.5),Vector3(6,1.5,1),720],
		["shop",Vector3(-23,4,7),Vector3(-24,1.5,18),720],
		["evening",Vector3(10,9,13),Vector3(0,1,0),1080],
		["night",Vector3(10,9,13),Vector3(0,1,0),1320],
	]
	var selected:=OS.get_environment("CC049_CASE")
	if not selected.is_empty() and not cases.any(func(c): return c[0]==selected):
		quit(2);return
	for c in cases:
		if not selected.is_empty() and c[0]!=selected: continue
		if selected.is_empty() and OS.get_environment("CC049_SHORT")=="1" and c[0] not in ["overview","square","residential","night"]: continue
		await capture(game,c[0],c[1],c[2],c[3])
	if not selected.is_empty() or OS.get_environment("CC049_SHORT")=="1": quit(1 if failed else 0);return
	var player:Node3D=game.people.get(game.me.id)
	if is_instance_valid(player):
		player.position=Vector3(0,0,0);player.rotation.y=0
		await capture(game,"player",Vector3(0,1.44,2.95),Vector3(0,1.2,0),720)
	var npc:Node3D=game.boulevard.walkers[0]
	if is_instance_valid(npc):
		npc.show();npc.position=Vector3(-1.5,0,0);npc.rotation.y=0
		await capture(game,"npc",Vector3(-1.5,1.44,2.95),Vector3(-1.5,1.2,0),720)
	for i in [1,0]:
		var car = game.boulevard.cars[i]
		car.position=Vector3(0,0,8.8);car.rotation=Vector3.ZERO
		await capture(game,"taxi" if i==1 else "bus",Vector3(4,2.8,12),Vector3(0,.7,8.8),720)
		car.position=Vector3(80+i,0,8.8)
	# Existing synthetic player's home, same session and same fixtures.
	game.ui.show()
	var host = game.host_server
	var owner: String = host.owner
	game.me.place = "home"
	game.me.room = 1
	game.queue.clear()
	game.sync_apartment()
	for _i in range(5): await process_frame
	if is_instance_valid(game.home_view) and is_instance_valid(game.home_view.flat):
		game.latest.minutes=720;game.home_view.flat.refresh_room_state()
		for _i in range(5): await process_frame
		var img:=root.get_texture().get_image()
		if img.save_png(dest.path_join("apartment.png"))!=OK: failed=true
		print("CAPTURE apartment")
	else: print("NOT CAPTURED: apartment unavailable");failed=true
	quit(1 if failed else 0)
