extends SceneTree

const REPORT=preload("res://diagnostics/graphics_report.gd")
var fails:=0
func check(ok:bool,label:String):
	if not ok:printerr("FAIL ",label);fails+=1

func _initialize():
	test.call_deferred()

func test():
	var lab=load("res://diagnostics/graphics_diagnostic.gd").new()
	check(lab.lane_factors(780,0).has("vegetation_hidden_sun_off"),"day factorial both")
	check(lab.lane_factors(1320,0).has("bank_off") and lab.lane_factors(1320,0).has("night_receiver_candidate"),"night ablations and genuine candidate")
	check(lab.lane_factors(1320,0)!=lab.lane_factors(1320,1),"counterbalance")
	var image=Image.create(16,16,false,Image.FORMAT_RGB8)
	check(lab.image_capture_issue(image,Vector2i(30,24),Vector2i(16,16))=="","raw RD and output can differ")
	var data:Array=[]
	for f in ["bank_off","street_off","all_off","sun_off","vegetation_hidden","vegetation_hidden_sun_off"]:
		var gain:int={"bank_off":5,"street_off":4,"all_off":8,"sun_off":7,"vegetation_hidden":6,"vegetation_hidden_sun_off":10}[f]
		data.append({"factor":f,"condition":"same","renderer":"mobile","render_size":[2712,1220],"output_size":[2712,1220],"fps_cap":60,"minute":1320 if f in ["bank_off","street_off","all_off"] else 780,"repetition":0,"thermal":null,"heat_unknown":true,"reason":"","frame_control_ms":30,"gpu_control_ms":30,"frame_gain_ms":gain*0.5,"gpu_gain_ms":gain})
	var rows:Array=REPORT.factorial(data)
	check(rows.size()==2,"one contrast per matched factorial")
	for d in rows:
		if d.minute==1320:check(d.gpu.interaction==-1 and d.wall.interaction==-0.5,"night interaction: signed joint-minus-individual")
		else:check(d.gpu.interaction==-3 and d.gpu.first_without_second==4 and d.gpu.second_without_first==3,"sun/vegetation conditional costs")
	var partial=data.duplicate(true);partial[0].repetition=1
	check(REPORT.factorial(partial).size()==1,"different repetition cannot form a contrast")
	partial=data.duplicate(true);partial[1].gpu_gain_ms=null
	for d in REPORT.factorial(partial):
		if d.minute==1320:check(d.gpu==null and d.wall!=null,"missing GPU not imputed")
	partial=data.duplicate(true);partial[0].thermal=2;partial[0].heat_unknown=false
	check(REPORT.factorial(partial).size()==1,"different thermal cannot form contrast")
	partial=data.duplicate(true);partial.append(data[0])
	check(REPORT.factorial(partial).size()==1,"duplicate factor not accepted")
	lab.free()
	if "--deep-real-fixture" in OS.get_cmdline_user_args():await real_city()
	if fails==0:print("PASS graphics_deep_harness")
	quit(1 if fails else 0)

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
		for key in (lab.lane_factors(minute,0)+lab.EXTENDED_DAY if minute==780 else lab.lane_factors(minute,0)):
			var impl=lab.candidate_for(key)
			if impl==null:check(false,"candidate missing "+key);continue
			var d:Dictionary=impl.prepare(game)
			print("DEEP_FIXTURE ",minute,"/",key," affected=",d.get("affected")," ready=",d.get("ready")," reason=",d.get("reason",""))
			if not d.get("ready",false) and key in ["sun_one_cascade","sun_two_cascades","street_shadows_off","other_shadows_off","transport_shadows_off"]:
				check(not str(d.get("reason","")).is_empty(),"N/A must be explained "+key)
			else:check(d.get("ready",false) and d.get("affected",0)>0,"production target "+key)
			if d.get("ready",false):
				check(impl.set_enabled(true),"activate "+key)
				if impl.has_method("sync_frame"):impl.sync_frame(game.camera)
				check(impl.set_enabled(false),"restore "+key)
			impl.dispose()
		check(JSON.stringify(h.world.npc_047).sha256_text()==before and h.world.npc_047.agents.size()==176 and not FileAccess.file_exists("user://quarter.json"),"no resident mutation or save "+str(minute))
	lab.free()
