extends SceneTree
## Synthetic host-authoritative route, actual game _process and rendering.
## Never use a user profile: abort if prior save exists.
var dest:String
var game:Node
var host
var owner:String
var profile:="medium"
var errors:Array[String]=[]
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	profile=OS.get_environment("CC049_PROFILE") if not OS.get_environment("CC049_PROFILE").is_empty() else "medium"
	if DisplayServer.get_name()=="headless" or not dest.is_absolute_path() or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func check(ok:bool,label:String):
	if not ok:errors.append(label);printerr("FAIL ",label)
func command(action:String)->Dictionary:
	var seq:=int(host.world.players[owner].seq)+1
	var response:Dictionary=host.request({"key":owner,"seq":seq,"action":action})
	check(not response.has("error") and response.get("me",{}).get("seq",-1)==seq,"host command "+action)
	if not response.get("me",{}).is_empty():game.show_world(response)
	return response
func memory()->Dictionary:
	var d={"rss_kib":null,"pss_kib":null,"engine_gpu_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
	for row in [["/proc/self/status","VmRSS:","rss_kib"],["/proc/self/smaps_rollup","Pss:","pss_kib"]]:
		var f:=FileAccess.open(row[0],FileAccess.READ)
		if f==null:continue
		for i in 256:
			var l:=f.get_line()
			if l.is_empty() and f.eof_reached():break
			if l.begins_with(row[1]):
				var parts:=l.replace("\t"," ").split(" ",false)
				if parts.size()>1:d[row[2]]=int(parts[1])
				break
	return d
func segment(name:String,frames:int,wait_motion:=false):
	var ms:Array[float]=[]
	var draws:Array[int]=[]
	var primitives:Array[int]=[]
	var t:=Time.get_ticks_usec()
	for i in range(frames):
		await process_frame
		var n:=Time.get_ticks_usec();ms.append(float(n-t)/1000.0);t=n
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	# Record transition and route completion separately, do not remove long frames.
	var waited:=0
	if wait_motion:
		while game.moving() and waited<180:
			await process_frame
			var n:=Time.get_ticks_usec();ms.append(float(n-t)/1000.0);t=n
			draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			waited+=1
	var img:=root.get_texture().get_image()
	if img: img.save_png(dest.path_join(name+".png"))
	var f:=FileAccess.open(dest.path_join(name+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"phase":name,"frame_ms":ms,"draw_calls":draws,"primitives":primitives,"memory":memory(),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"profile":profile,"settings":game.graphics_settings.values.duplicate(),"minute":game.latest.get("minutes"),"location":game.me.get("place"),"room":game.me.get("room"),"motion_incomplete":game.moving(),"npc_registry":host.world.npc_047.agents.size(),"autosave_diagnostics":host.autosave_diagnostics.duplicate()}))
	f.close()
	print("LIVE_ROUTE ",name," frames=",ms.size()," location=",game.me.get("place")," moving=",game.moving())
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
	game.tutorial=false;game.nickname.text="QA route";game.capital.select(2)
	game.open_world(false)
	if not game.running:quit(4);return
	host=game.host_server;owner=host.owner
	game.graphics_settings.choose(profile)
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=true
	for i in 36:await process_frame
	await segment("square",36)
	var cell:Vector2i=game.roads.nearest(Vector2(2.25,8.8))
	command("go:%d:%d"%[cell.x,cell.y])
	await segment("walk_street",36,true)
	check(game.me.get("place")=="street","actual street path target")
	command("cafe")
	check(game.me.get("place")=="cafe","cafe transition")
	if game.original_street_049.active:check(game.original_street_049.cafe.is_visible_in_tree(),"original cafe interior visible")
	await segment("cafe",36,true)
	command("market")
	check(game.me.get("place")=="market","shop transition")
	await segment("shop",36,true)
	command("test_cash_30") # synthetic isolated fixture, never the owner's world
	command("estate:rent:7")
	await segment("apartment",48,true)
	check(is_instance_valid(game.home_view),"apartment created")
	command("leave_flat")
	await segment("exit_apartment",36,true)
	command("enter_flat")
	await segment("reenter_apartment",36,true)
	command("leave_flat")
	await segment("exit_again",36,true)
	host.request_autosave()
	await segment("autosave",36)
	check(host.world.npc_047.agents.size()==176,"176 residents retained")
	print("LIVE_ROUTE_DONE errors=",errors)
	quit(0 if errors.is_empty() else 1)
