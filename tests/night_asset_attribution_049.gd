extends "capture_city_049.gd"
## Intentionally changes visual content ONLY in synthetic diagnostic scenes.
## Results isolate sensitivity to a group; not a production preset or acceptance.
func run():
	DirAccess.make_dir_recursive_absolute(dest)
	if fast_boot: RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g=current_scene
	var deadline:=Time.get_ticks_msec()+180000
	while not g.boot_ready and Time.get_ticks_msec()<deadline: await process_frame
	if not g.boot_ready: quit(3);return
	g.tutorial=false;g.open_world(false)
	if not g.running: quit(4);return
	await process_frame
	g.graphics_settings.choose(profile)
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g.set_process(false)
	g.ui.hide()
	var groups:Dictionary={"house":[],"trees":[],"traffic":[]}
	for n in g.find_children("*","Node3D",true,false):
		if n.has_meta("city_art_049"):
			var label:String=str(n.get_meta("city_art_049"))
			if label=="house": groups.house.append(n)
			elif label in ["taxi","bus"]: groups.traffic.append(n)
		elif str(n.name).begins_with("CityArt049Tree_"): groups.trees.append(n)
	for key in groups:
		if groups[key].is_empty(): printerr("Missing test group ",key);quit(5);return
	var previous:Dictionary={}
	var pos:=Vector3(10,9,13)
	var target:=Vector3(0,1,0)
	await capture(g,"intact_start",pos,target,1320)
	for key in ["house","trees","traffic"]:
		previous.clear()
		for n in groups[key]:
			previous[n]=n.visible
			n.hide()
		await capture(g,"without_"+key,pos,target,1320)
		for n in previous: n.visible=previous[n]
	await capture(g,"intact_end",pos,target,1320)
	quit(1 if failed else 0)
