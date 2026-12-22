extends SceneTree
## The actual main.tscn, synthetic host only. Stage two existing vehicles
## on their actual road lanes for comparable visual captures (not gameplay FPS).
var dest:String
var game:Node
var failed:=false
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if not dest.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func capture(name:String,pos:Vector3,target:Vector3,minute:int,place: String=""):
	game.camera.position=pos
	game.camera.look_at(target)
	game.district.clock=-1
	game.district.update(game,minute,place)
	print("FOG_STATE ",name," mode=",game.camera.environment.fog_mode," density=",game.camera.environment.fog_density," energy=",game.camera.environment.fog_light_energy)
	for i in 16: await process_frame
	var points:Array[float]=[]
	var t:=Time.get_ticks_usec()
	for i in 18:
		await process_frame
		var n:=Time.get_ticks_usec()
		points.append(float(n-t)/1000.0);t=n
	var img:=root.get_texture().get_image()
	if img.save_png(dest.path_join(name+".png"))!=OK:failed=true
	var f:=FileAccess.open(dest.path_join(name+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"entry_scene":"res://main.tscn","synthetic_host":true,"fixed_camera":true,"stage_existing_traffic":true,"profile":game.graphics_settings.mode,"settings":game.graphics_settings.values,"minute":minute,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"frame_ms":points,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"gpu_memory_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"nav_revision":game.roads.revision,"npc":game.host_server.world.npc_047.agents.size(),"original_street":game.original_street_049.enabled()}))
	f.close()
	print("ACTUAL_MAIN_CAPTURE ",name," mean=",points.reduce(func(a,b):return a+b,0.0)/points.size())
func run():
	DirAccess.make_dir_recursive_absolute(dest)
	seed(490049)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not game.boot_ready and Time.get_ticks_msec()<deadline:await process_frame
	if not game.boot_ready:quit(3);return
	seed(490049)
	game.profile.set_value("local","owner","004900490049004900490049004900490049004900490049")
	game.tutorial=false
	game.nickname.text="QA"
	game.capital.select(2)
	game.open_world(false)
	if not game.running:quit(4);return
	var h=game.host_server
	var p:Dictionary=h.world.players[h.owner]
	p.style=[1,0,0,1,0,0,0,0]
	p.look=0
	game.show_world(h.request({"key":h.owner,"seq":int(p.seq)+1,"action":""}))
	game.graphics_settings.choose("medium")
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.set_process(false)
	game.ui.hide()
	var mon:=root.get_node_or_null("PerformanceMonitor")
	if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
	# Existing cars on existing lanes, no new vehicle in gameplay inventory.
	var bus:Node3D=game.boulevard.cars[0]
	var taxi:Node3D=game.boulevard.cars[1]
	bus.position=Vector3(-3.1,0,7.65);bus.rotation.y=0
	taxi.position=Vector3(6.5,0,9.8);taxi.rotation.y=PI
	RenderingServer.render_loop_enabled=true
	if OS.get_environment("CC049_RESIDENTIAL_CAPTURE")=="1":
		await capture("north_street",Vector3(2,6,-8),Vector3(-10,2,-16.5),720)
		await capture("north_entry",Vector3(-8,2.1,-22.5),Vector3(-5,1.8,-16.5),720)
		await capture("north_night",Vector3(2,6,-8),Vector3(-10,2,-16.5),1320)
		await capture("overview",Vector3(15,15,28),Vector3(0,4,4),720)
		print("ACTUAL_MAIN_RESIDENTIAL_DONE npc=",h.world.npc_047.agents.size()," residential=",game.original_street_049.residential.size()," failed=",failed)
		quit(1 if failed else 0)
		return
	await capture("overview",Vector3(15,15,28),Vector3(0,4,4),720)
	await capture("street",Vector3(7,7,18),Vector3(0,2,4),720)
	await capture("bus",Vector3(2.5,3.2,12.2),Vector3(-3.1,1.1,7.65),720)
	await capture("taxi",Vector3(3.8,2.6,11.6),Vector3(6.5,.8,9.8),720)
	var actor:Node3D=game.people.get(game.me.id)
	if is_instance_valid(actor):
		var visual=actor.get_node_or_null("CharacterVisual")
		if visual:
			visual.override_level=0;visual.refresh_now()
			print("ACTUAL_PLAYER professional=",visual.professional_active," sex=",visual.look.sex," age_band=",visual.look.band," outfit=",visual.look.outfit)
		actor.position=Vector3(0,0.1,1.8)
		actor.rotation.y=0
		await capture("player",Vector3(0,1.45,3.5),Vector3(0,1.25,1.8),720)
	var seq:int=int(h.world.players[h.owner].seq)+1
	game.show_world(h.request({"key":h.owner,"seq":seq,"action":"cafe"}))
	await capture("cafe_interior",Vector3(-4.2,5.5,4.3),Vector3(-6.0,1.3,-2),720,"cafe")
	seq=int(h.world.players[h.owner].seq)+1
	game.show_world(h.request({"key":h.owner,"seq":seq,"action":"square"}))
	await capture("night",Vector3(15,15,28),Vector3(0,4,4),1320)
	print("ACTUAL_MAIN_DONE npc=",h.world.npc_047.agents.size()," revision=",game.roads.revision," failed=",failed)
	quit(1 if failed else 0)
