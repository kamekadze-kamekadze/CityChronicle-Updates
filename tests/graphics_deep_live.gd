extends SceneTree
## Integration test; never run against a real user profile.
var errors: Array[String] = []
func check(value:bool, label:String):
	if not value: errors.append(label); printerr("FAIL LIVE ",label)
func _initialize(): runner.call_deferred()
func runner():
	if OS.get_name()!="Linux" or OS.get_environment("XDG_DATA_HOME").get_file()!="citychronicle-live-ci" or not "--city-live-lab-ci" in OS.get_cmdline_user_args():
		printerr("Dedicated live-ci XDG root and explicit opt-in required"); quit(2); return
	if Engine.get_version_info().string.get_slice(".",0)!="4" or Engine.get_version_info().minor!=7 or Engine.get_version_info().patch!=2:
		printerr("Expected Godot 4.7.2");quit(2);return
	var packed=load("res://diagnostics/deep/live_probe.tscn")
	if packed==null: printerr("FAIL missing live mode");quit(1);return
	if FileAccess.file_exists("user://quarter.json") or FileAccess.file_exists("user://deep_live_fixture_v1.marker"):
		printerr("Fresh live-ci user home required");quit(2);return
	var probe=packed.instantiate()
	var f:=FileAccess.open("user://quarter.json",FileAccess.WRITE)
	f.store_string("sentinel"); f.close()
	check(not probe.authorize_fixture(),"reject unmarked existing save")
	check(FileAccess.get_file_as_string("user://quarter.json")=="sentinel","no mutation after rejection")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://quarter.json"))
	root.add_child(probe)
	current_scene=probe
	var res:Dictionary=await probe.route_finished
	check(res.get("ok",false),"real route completed "+str(res.get("error")))
	check(res.get("walk_observed")==true,"real avatar changed position")
	check(res.get("cafe_visible")==true,"interior actually visible")
	check(res.get("save_verified")==true,"durable checksum + owner/seq/location/176 IDs match")
	check(res.get("camera_input",{}).get("observed")==true and res.get("camera_input",{}).get("restored")==true,"production viewport camera drag and inverse")
	if DisplayServer.get_name()!="headless":
		check(res.get("internal_px")==[640,360] and res.get("internal_px_after")==[640,360],"RD native internal size before/after smoke")
		check(res.get("renderer")=="mobile" and str(res.get("driver")).to_lower()=="vulkan","software renderer correctly identified")
	else:
		check(res.get("internal_px")==null and res.get("internal_px_after")==null,"no dummy renderer size claims")
	check(probe.authorize_fixture(),"only matching lab save may be reopened")
	check(res.get("save_completions",0)>0,"worker completed")
	check(res.get("clock_advanced")==true,"Host ticked")
	check(res.get("game_process")==true and res.get("game_inputs")==true,"real control and processing")
	check(res.get("offline")==true,"offline Host")
	check(res.get("profile")=="extreme" and res.get("adaptive")==0 and res.get("scale")==1.0 and res.get("msaa")==Viewport.MSAA_4X,"unreduced actual Extreme settings")
	check(res.get("phases",{}).has_all(["warmup","steady","walk","enter_cafe","exit","save"]),"separate labels")
	check(res.get("report_saved")==true and res.get("report_path","")!="" and FileAccess.file_exists(res.get("report_path","")),"offline HTML written")
	if res.get("report_saved")==true:
		var html:=FileAccess.get_file_as_string(res.report_path)
		check(html.contains("Живая игра · исходная Extreme") and not preload("res://perf/performance_export.gd").extract_payload(html).is_empty(),"live report and complete universal payload")
		check(not html.contains(probe.OWNER),"no synthetic owner token in export")
		var session:Dictionary=preload("res://perf/performance_export.gd").extract_payload(html)
		check(session.locations.any(func(row):return row.phase=="play" and row.profile=="extreme"),"real host gameplay attributed to play, not menu")
	for s in res.get("phases",{}).values():check(s.frames>0 and s.max_ms>=s.p99_ms and s.p99_ms>=s.p95_ms,"valid raw-frame percentile")
	print("GRAPHICS_DEEP_LIVE_RESULT ",JSON.stringify(res))
	print("GRAPHICS_DEEP_LIVE errors=",errors)
	quit(0 if errors.is_empty() else 1)
