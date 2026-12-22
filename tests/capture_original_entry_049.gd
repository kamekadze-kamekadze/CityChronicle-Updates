extends SceneTree
## Production crowd path in main.tscn using a controlled public snapshot
## of twenty actual persistent residents. No duplicate/new resident authority.
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,s:String):
	if not ok:failures+=1;printerr("FAIL ",s)
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	var end:=Time.get_ticks_msec()+90000
	while not game.boot_ready and Time.get_ticks_msec()<end:await process_frame
	if not game.boot_ready:quit(3);return
	game.tutorial=false;game.open_world(false);game.set_process(false)
	game.graphics_settings.choose("ultra")
	game.delay=1000.0
	var crowd=game.boulevard.crowd
	var actual:Dictionary=game.host_server.world.npc_047.agents
	var public:Dictionary={}
	for i in range(8,14):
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
	var gate = game.get("original_entry_gate_049")
	check(gate != null and gate.active,"first accepted world snapshot immediately covers old visual lane")
	if gate == null:quit(4);return
	game.tracking=false
	game.focus=Vector3(0,.1,4.)
	var out:=OS.get_environment("CC049_CAPTURE")
	if not out.is_absolute_path() or DisplayServer.get_name()=="headless":quit(2);return
	game._process(.04)
	check(gate.active and crowd.professional_pending>0,"first frame covered")
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join("entry_loading.png"))==OK,"loading screenshot")
	RenderingServer.render_loop_enabled=false
	for i in 20:
		game._process(.04)
		if not gate.active:break
		await process_frame
	check(not gate.active and gate.result=="ready","entry gate ready after actual visible rigs")
	check(crowd.professional_visible==6 and crowd.professional_pending==0,"six real actors and no legacy")
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join("entry_ready.png"))==OK,"ready screenshot")
	print("ENTRY_RENDER ticks=",gate.ticks," wall_ms=",gate.elapsed_ms," visible=",crowd.professional_visible," errors=",failures)
	quit(4 if failures else 0)
