extends SceneTree
## Controlled one-variable diagnostics on real main.tscn; fixed route table of real
## resident profiles, same 0.04s visual simulation ticks, identical camera.
## Software adapter timing; not a physical Android benchmark.
var game:Node
var crowd
var out:String
var errors:=0
var focus:=Vector3(0,.1,4.)
var report:Dictionary={}
var root_sets:Dictionary={}
func _initialize():
	out=OS.get_environment("CC049_CAPTURE")
	if not out.is_absolute_path() or DisplayServer.get_name()=="headless" or FileAccess.file_exists("user://quarter.json"):quit(2);return
	run.call_deferred()
func tick():
	crowd.tick(game,.04,focus)
	for id in crowd.modern:
		var v=crowd.modern[id].visual
		v.set_process(false)
		v._process(.04)
func view_at(pos:Vector3,target:Vector3):
	game.camera.position=pos
	game.camera.look_at(target)
	game.original_street_049.skyline_lod.update(pos)
	game.district.clock=-1
	game.district.update(game,720,"street")
func capture(label:String,n:int,motion:bool):
	for i in 3:
		if motion:tick()
		await process_frame
	var data:Array=[]
	var before:=Time.get_ticks_usec()
	for i in n:
		if motion:tick()
		await process_frame
		var now:=Time.get_ticks_usec()
		data.append({"ms":float(now-before)/1000.,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)})
		before=now
	var image:=root.get_texture().get_image()
	if image==null or image.save_png(out.path_join(label+".png"))!=OK:errors+=1
	report[label]=data
	print("OPT_CAPTURE ",label," sample=",data.size()," last=",data[-1])
func run():
	seed(490049)
	RenderingServer.render_loop_enabled=false
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	while not game.boot_ready:await process_frame
	game.tutorial=false;game.open_world(false);game.set_process(false)
	game.graphics_settings.choose("ultra")
	crowd=game.boulevard.crowd
	var actual:Dictionary=game.host_server.world.npc_047.agents
	var pub:Dictionary={}
	for i in range(8,28):
		var r:Dictionary=actual[str(i)]
		var k:int=i-8
		var x:float=-5.0+float(k%5)*2.4
		var z:float=2.4+float(k/5)*1.1
		var point:Vector2i=game.roads.nearest(Vector2(x,z))
		var goal:Vector2i=game.roads.nearest(Vector2(x+.65,z))
		var p:Vector3=game.roads.point(point);var q:Vector3=game.roads.point(goal)
		pub[str(i)]=["square","В пути","square",.4,[p.x,p.z],true,false,[q.x,q.z],1.,r.name,r.look,r.style,r.age,"",[[q.x,q.z,1.0]]]
	game.latest.npc_047=pub
	view_at(Vector3(8,4.5,12),Vector3(0,1.1,4.))
	for i in 40:
		tick()
		await process_frame
	if crowd.visible_ids.size()!=20 or crowd.professional_visible!=20 or crowd.professional_pending!=0:printerr("BAD_CROWD ",crowd.visible_ids.size()," ",crowd.professional_visible);errors+=1
	var packed:=0
	for item in crowd.modern.values():
		if item.visual.model.get_meta("professional_049_packed",false):packed+=1
	var expected_pack:bool=game.original_street_049.skyline_lod.requested() and "--original-crowd-pack-049" in OS.get_cmdline_user_args()
	if expected_pack and packed<10:printerr("PACK_NOT_ACTIVE ",packed);errors+=1
	print("OPT_CROWD_READY visible=",crowd.visible_ids.size()," professional=",crowd.professional_visible," packed=",packed)
	game.ui.hide()
	var mon:=root.get_node_or_null("PerformanceMonitor")
	if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
	for label in game.find_children("*","Label3D",true,false):
		if label.get_parent().has_meta("mobile"):label.hide()
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=true
	var original=game.original_street_049
	var sun:DirectionalLight3D=game.get_node("Sun")
	var cfg={}
	for mode in ["minimum","low","medium","high","ultra","extreme"]:
		RenderingServer.render_loop_enabled=false
		game.graphics_settings.choose(mode)
		view_at(Vector3(8,4.5,12),Vector3(0,1.1,4.))
		for i in 24:
			tick()
			await process_frame
		if crowd.professional_pending!=0 or crowd.professional_visible!=crowd.visible_ids.size():errors+=1
		var v:Dictionary=game.graphics_settings.values
		if v!=game.graphics_settings.PRESETS[mode]:errors+=1
		if game.camera.far!=v.distance or sun.shadow_enabled!=(v.shadows>0) or not is_equal_approx(root.scaling_3d_scale,float(v.scale)/100.):errors+=1
		cfg[mode]={"values":v.duplicate(),"real_scale":root.scaling_3d_scale,"real_shadow":sun.shadow_enabled,"visible_residents":crowd.visible_ids.size(),"professional":crowd.professional_visible,"registry":actual.size()}
		Engine.max_fps=0
		RenderingServer.render_loop_enabled=true
		await capture(mode+"_day",2,false)
		game.district.clock=-1
		game.district.update(game,1320,"street")
		await capture(mode+"_night",2,false)
	report["metadata"]={"scene":"res://main.tscn","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"registry":actual.size(),"skyline_lod":original.skyline_lod.active,"nav_revision":game.roads.revision,"errors":errors,"resolution":str(root.size),"profiles":cfg,"method":"fixed camera and snapshot, two frames per condition; illustrative only"}
	var f:=FileAccess.open(out.path_join("measure.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "));f.close()
	print("ALL_PROFILES_DONE ",report.metadata)
	quit(4 if errors else 0)
