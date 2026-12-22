extends SceneTree
## Software/headless diagnostic. Real production world and logic; never
## exported. No drawing or GPU timings are inferred from these frame times.
var frames:Array[float]=[]
const Telemetry=preload("res://perf/performance_monitor.gd")
var sample_count:=600
var mode:="full"
var output:=""
func _initialize():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	mode=OS.get_environment("CC494_SCENARIO")
	if not OS.get_environment("CC494_FRAMES").is_empty():sample_count=clampi(int(OS.get_environment("CC494_FRAMES")),100,10000)
	output=OS.get_environment("CC494_OUTPUT")
	if output.is_empty() or not mode in ["full","static","logic","monitor_off","no_shadows","no_local_lights","ui"]:quit(2);return
	run.call_deferred()
func measure(n:int)->Array[float]:
	var result:Array[float]=[]
	for _i in n:
		var start:=Time.get_ticks_usec()
		await process_frame
		result.append((Time.get_ticks_usec()-start)/1000.0)
	return result
func run():
	seed(494)
	# Fixed simulation step from CLI; measure actual monotonic host intervals.
	var started:=Time.get_ticks_usec()
	change_scene_to_file("res://main.tscn");await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	var boot_us:=Time.get_ticks_usec()-started
	game.tutorial=false
	game.graphics_settings.choose("ultra")
	game.open_world(false)
	while game.me.is_empty() or game.host_server==null:await process_frame
	await measure(120)
	var residents:int=game.host_server.world.npc_047.agents.size()
	if residents!=176 or not game.original_street_049.active:quit(3);return
	var monitor=root.get_node_or_null("PerformanceMonitor")
	if mode=="static":game.set_process(false)
	elif mode=="logic":game.set_process(false)
	elif mode=="no_shadows":
		for light in game.find_children("*","Light3D",true,false):light.shadow_enabled=false
	elif mode=="no_local_lights":
		for light in game.find_children("*","OmniLight3D",true,false):light.hide()
		for light in game.find_children("*","SpotLight3D",true,false):light.hide()
	elif mode=="ui":
		game.open_mobile()
	elif mode=="monitor_off":
		monitor.disabled=true;monitor.set_process(false);Telemetry.active=null
	# Rendering-only variants are deliberately unscored headless: only
	# visibility state counts; lighting can update during full sim.
	var t:=Time.get_ticks_usec()
	var samples:Array[float]=[]
	var cpu:Array[float]=[]
	for i in sample_count:
		var q:=Time.get_ticks_usec()
		if mode=="logic":game.host_server.tick(1.0/60.0)
		await process_frame
		samples.append((Time.get_ticks_usec()-q)/1000.0)
		cpu.append(1000.0*Performance.get_monitor(Performance.TIME_PROCESS))
	var elapsed:=Time.get_ticks_usec()-t
	var m:Dictionary=monitor.report()
	var static_mem:int=OS.get_static_memory_usage()
	var r:Dictionary={"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"scenario":mode,"sample_count":sample_count,"boot_us":boot_us,"elapsed_us":elapsed,"samples":samples,"process_samples":cpu,"events":m.get("events",[]),"nodes":game.find_children("*","Node",true,false).size(),"meshes":game.find_children("*","MeshInstance3D",true,false).size(),"residents":residents,"memory_static":static_mem,"summary":m.get("summary",{}),"steady":m.get("steady_summary",{}),"features":m.get("production_features",{})}
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify(r));f.close()
	print("WORLD_BENCH_0494 ",mode," frames=",sample_count," elapsed_us=",elapsed," boot_us=",boot_us," residents=",residents," nodes=",r.nodes," memory=",static_mem)
	quit()
