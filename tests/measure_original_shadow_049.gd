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
	# Frozen camera and same simulated poses. Temporary diagnostics only,
	# never written to graphics settings or release code.
	var original=game.original_street_049
	var sun:DirectionalLight3D=game.get_node("Sun")
	root_sets["architecture"]=[original.house,original.cafe]+original.residential+original.commercial_shops.values()+original.landscape_art.buildings
	root_sets["vegetation"]=original.street_trees+[original.landscape_art.forest,original.landscape_art.trail,original.landscape_art.garden]
	root_sets["street"]=[original.setting]+original.street_modules+original.landscape_art.fixtures
	# Every diagnostic restores exact cast mode, including DOUBLE_SIDED.
	var inventory:Dictionary={}
	for key in root_sets:
		var nodes:Array[GeometryInstance3D]=[]
		for top in root_sets[key]:
			if is_instance_valid(top):
				for n in top.find_children("*","GeometryInstance3D",true,false):
					if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and n.is_visible_in_tree():
						nodes.append(n)
		inventory[key]=nodes.size()
	print("SHADOW_ROOT_INVENTORY ",inventory," sun=",sun.shadow_enabled," cascades=",sun.directional_shadow_mode)
	await capture("baseline",4,false)
	var original_sun:=sun.shadow_enabled
	sun.shadow_enabled=false
	await capture("no_sun_shadow_DIAGNOSTIC",4,false)
	sun.shadow_enabled=original_sun
	for key in root_sets:
		var changed:Dictionary={}
		for top in root_sets[key]:
			if not is_instance_valid(top):continue
			for n in top.find_children("*","GeometryInstance3D",true,false):
				if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and n.is_visible_in_tree():
					changed[n]=n.cast_shadow
					n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await capture("no_"+key+"_shadow_DIAGNOSTIC",4,false)
		for n in changed:n.cast_shadow=changed[n]
	await capture("restored",4,false)
	report["metadata"]={"scene":"res://main.tscn","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"visible_residents":20,"packed":packed,"registry":actual.size(),"skyline_lod":original.skyline_lod.active,"far_cells":original.skyline_lod.cells.size(),"far_tris":original.skyline_lod.far_triangles,"nav_revision":game.roads.revision,"errors":errors,"resolution":str(root.size),"participants":inventory,"shadow_distance":sun.directional_shadow_max_distance,"cascades":sun.directional_shadow_mode,"diagnostic_only":true,"restored":sun.shadow_enabled==original_sun}
	var f:=FileAccess.open(out.path_join("measure.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "));f.close()
	print("SHADOW_MEASURE_DONE ",report.metadata)
	quit(4 if errors else 0)
