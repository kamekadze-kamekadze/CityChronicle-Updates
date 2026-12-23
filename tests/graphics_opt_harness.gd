extends SceneTree
const REPORT = preload("res://diagnostics/graphics_report.gd")
var failures:=0
func check(value:bool,why:String):
	if not value:
		failures+=1
		printerr("FAIL ",why)
func _initialize():
	run.call_deferred()
func run():
	var s=REPORT.summarize({"frame_ms":[16,33.3,33.4,50,51,100,101,251]})
	check(s.get("over_33")==6 and s.get("over_50")==4 and s.get("over_100")==2,"all long frames counted strictly, including overlapping classes")
	var a=Image.create(16,16,false,Image.FORMAT_RGB8)
	a.fill(Color.BLACK)
	var b=a.duplicate()
	b.set_pixel(3,2,Color.WHITE)
	var runner=load("res://diagnostics/graphics_diagnostic.gd")
	if runner==null or not runner.can_instantiate():
		check(false,"lab script compiles");quit(1);return
	var lab=runner.new()
	if not lab.has_method("visual_comparison"):
		check(false,"visual comparator is installed");lab.free();quit(1);return
	check(lab.visual_comparison(a,a,a).status=="exact","identical raw controls/candidate")
	check(lab.visual_comparison(a,b,a).status=="review_difference","one changed pixel remains visible to gate")
	check(lab.visual_comparison(a,b,b).status=="unstable_controls","unmatched visual controls cannot approve graphics")
	check(lab.visual_comparison(a,null,a).status=="unavailable","unavailable capture is not parity")
	check(lab.image_capture_issue(a,Vector2i(16,16)).is_empty(),"readback dimensions valid")
	check(not lab.image_capture_issue(a,Vector2i(17,16)).is_empty(),"unexpected readback width rejected")
	check(lab.image_capture_issue(a,Vector2i(32,32),Vector2i(16,16)).is_empty(),"actual raw RD dimensions accepted when output texture is larger")
	check(not lab.image_capture_issue(null,Vector2i(16,16)).is_empty(),"empty readback rejected")
	check(lab.lane_factors(780,0)==["sun_shadows","vegetation","buildings"],"day individual factors")
	check(lab.lane_factors(1320,1)==["buildings","vegetation","night_lights"],"night counterbalance")
	lab.smoke=false
	check(not lab.combined_blocker(780).is_empty(),"no speculative combined benchmark")
	lab.free()
	if "--compare-real-fixture" in OS.get_cmdline_user_args():
		await real_city()
	if failures==0:print("PASS graphics_opt_harness")
	quit(1 if failures else 0)

func real_city():
	if OS.get_environment("XDG_DATA_HOME").get_file()!="citychronicle-graphics-diagnostic":
		check(false,"isolated XDG required");return
	var lab=load("res://diagnostics/graphics_diagnostic.gd").new()
	seed(lab.FIXTURE_SEED)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	var limit:=Time.get_ticks_msec()+120000
	while not game.boot_ready and Time.get_ticks_msec()<limit:await process_frame
	if not game.boot_ready:check(false,"main scene boot");lab.free();return
	game.process_mode=Node.PROCESS_MODE_DISABLED
	seed(lab.FIXTURE_SEED)
	var h=lab.FixtureHost.new(game.roads)
	h.owner=lab.OWNER;h.world.estate={};h.prepare_living_city()
	game.host_server=h;game.running=true;game.tutorial=false
	game.show_world(h.request({"key":lab.OWNER,"name":"Диагностика","start":h.prices.start[0],"look":0,"npc_view_047":true}))
	lab.root_view=root;lab.game=game;lab.host=h
	# Block automatic runner with its actual desktop guard (no smoke flag); it is inert.
	root.add_child(lab)
	for minute in [780,1320]:
		lab.current_minute=minute
		for m in range(int(h.world.npc_047.minute)+5,minute+1,5):
			h.world.seconds=(m-480)/0.8
			h.living_city_step(m)
		game.show_world(h.request({"key":lab.OWNER,"npc_view_047":true}))
		var before=JSON.stringify(h.world.npc_047).sha256_text()
		await lab.configure_extreme()
		check(lab.abort_reason.is_empty() and lab.quality_matches(),"unchanged Extreme fixture "+str(minute))
		for key in lab.lane_factors(minute,0):
			var impl=lab.candidate_for(key)
			if impl==null:check(false,"candidate missing "+key);continue
			var d:Dictionary=impl.prepare(game)
			print("COMPARE_FIXTURE ",minute,"/",key," ",d)
			check(d.get("ready",false) and d.get("affected",0)>0,"production target "+key)
			if d.get("ready",false):
				check(impl.set_enabled(true),"activate "+key)
				if impl.has_method("sync_frame"):impl.sync_frame(game.camera)
				check(impl.set_enabled(false),"restore "+key)
			impl.dispose()
		check(JSON.stringify(h.world.npc_047).sha256_text()==before and h.world.npc_047.agents.size()==176 and not FileAccess.file_exists("user://quarter.json"),"no resident mutation or save "+str(minute))
	lab.free()
