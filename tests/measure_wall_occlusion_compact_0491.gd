extends SceneTree
const Occlusion=preload("res://original_wall_occlusion_0491.gd")
var game:Node
var report:Dictionary={}
var out:=OS.get_environment("CC049_CAPTURE")
func _initialize(): run.call_deferred()
func capture(tag:String):
	for i in 3:await process_frame
	var rows:Array=[]
	for i in 3:
		var t:=Time.get_ticks_usec()
		await process_frame
		rows.append({"ms":float(Time.get_ticks_usec()-t)/1000.,"dc":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"setup_cpu_ms":RenderingServer.get_frame_setup_time_cpu(),"cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()),"gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())})
	report[tag]=rows
	var img:=root.get_texture().get_image()
	img.save_png(out.path_join(tag+".png"))
	print("OCC_COMPACT ",tag," ",JSON.stringify(rows))
func run():
	if FileAccess.file_exists("user://quarter.json") or DisplayServer.get_name()=="headless":quit(2);return
	seed(490049)
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game=current_scene
	while not game.boot_ready: await process_frame
	game.set_process(false)
	game.ui.hide()
	game.tutorial=false
	var mon:=root.get_node_or_null("PerformanceMonitor")
	if mon and "_panel" in mon and is_instance_valid(mon._panel):mon._panel.set_mode("hidden")
	game.camera.position=Vector3(8,4.5,12)
	game.camera.look_at(Vector3(0,1.1,4.))
	game.original_street_049.skyline_lod.update(game.camera.global_position)
	game.district.clock=-1
	game.district.update(game,720,"street")
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var oc:=Occlusion.new()
	var s=game.original_street_049
	print("OCC_COMPACT_READY quality=",game.graphics_settings.mode," adapter=",RenderingServer.get_video_adapter_name())
	root.use_occlusion_culling=false
	await capture("A")
	var t:=Time.get_ticks_usec()
	oc.install([s.house,s.cafe]+s.residential+s.commercial_shops.values()+s.landscape_art.buildings)
	report["build_us"]=Time.get_ticks_usec()-t
	root.use_occlusion_culling=true
	for i in 5:await process_frame
	await capture("B")
	root.use_occlusion_culling=false
	await capture("A2")
	report["meta"]={"scene":"actual main.tscn menu-world visual scene; no synthetic crowd","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"resolution":str(root.size),"mode":game.graphics_settings.mode,"occluders":oc.nodes.size(),"triangles":oc.triangles}
	var f:=FileAccess.open(out.path_join("measure.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	quit()
