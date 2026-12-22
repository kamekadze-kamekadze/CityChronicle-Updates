extends SceneTree
const Lots=preload("res://lots.gd")
const Host=preload("res://host.gd")
var dest:String
var game
var host
var owner:String
func _initialize():
	dest=OS.get_environment("CC049_CAPTURE")
	if not dest.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists(Host.PATH):quit(2);return
	run.call_deferred()
func cmd(action:String)->Dictionary:
	return host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":action})
func run():
	DirAccess.make_dir_recursive_absolute(dest)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.open_world(false)
	host=game.host_server;owner=host.owner
	cmd("test_cash_30")
	var bought:=cmd("estate:land:30")
	var rev:int=int(bought.estate["30"].construction_revision)
	cmd("estate:plot_checked:30:%d:%s"%[rev,Lots.rect(15,10)])
	for item in ["garden","roof","facade_mixed","fence","patio"]:cmd("estate:"+item+":30")
	cmd("estate:visit:30")
	cmd("supply:window:5")
	cmd("build:window:h:7:-4:0")
	var outside:=cmd("leave_flat")
	game.show_world(outside)
	for i in 8:await process_frame
	game.set_process(false)
	game.ui.hide()
	var monitor:=root.get_node_or_null("PerformanceMonitor")
	if monitor and "_panel" in monitor and is_instance_valid(monitor._panel):monitor._panel.set_mode("hidden")
	game.graphics_settings.choose("medium")
	game.apply_graphics()
	var cottage:Node3D=game.cottages.roots[0]
	var garden:Node3D=cottage.get_node_or_null("OriginalGarden049")
	var shell:Node3D=cottage.get_node_or_null("FootprintShell")
	if garden==null or shell==null or not shell.get_meta("original_049_facade",false):printerr("PROPERTY_NOT_READY");quit(3);return
	print("ACTUAL_PROPERTY_GARDEN ",garden.get_meta("original_049_plant_counts",{})," facade=",shell.get_meta("facade_style")," openings=",shell.get_meta("windows"))
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=true
	for row in [["property_day",720,Vector3(-21,7.6,60.2),Vector3(-26,2.3,63.8)],["property_garden",720,Vector3(-34,11,72),Vector3(-31.1,2.3,71.)],["property_evening",1100,Vector3(-21,7.6,60.2),Vector3(-26,2.3,63.8)]]:
		game.camera.position=row[2]
		game.camera.look_at(Vector3(-26,3.5,67.8))
		game.cottages.visibility(row[3],game.camera.position)
		game.district.clock=-1
		game.district.update(game,row[1],"porch")
		for i in 10:await process_frame
		var img:=root.get_texture().get_image()
		if img.save_png(dest.path_join(row[0]+".png"))!=OK:quit(4);return
		print("ACTUAL_PROPERTY_CAPTURE ",row[0]," visible=",cottage.visible)
	print("ACTUAL_PROPERTY_DONE npc=",host.world.npc_047.agents.size())
	quit()
