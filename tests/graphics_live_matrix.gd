extends SceneTree
var bad:Array=[]
func check(ok:bool,msg:String):
	if not ok:bad.append(msg);push_error(msg)
func _initialize():go.call_deferred()
func go():
	if OS.get_name()!="Linux" or OS.get_environment("XDG_DATA_HOME").get_file()!="citychronicle-live-ci" or not "--city-live-lab-ci" in OS.get_cmdline_user_args():quit(2);return
	var version=Engine.get_version_info()
	if version.major!=4 or version.minor!=7 or version.patch!=2:quit(2);return
	var m=load("res://diagnostics/deep/live_matrix.tscn").instantiate()
	check(m.performance_context().has_all(["phase","scene","location","profile","action"]),"complete idle monitor context")
	if FileAccess.file_exists("user://quarter.json") or FileAccess.file_exists(m.CONTROL):printerr("fresh dedicated XDG required");quit(2);return
	var f=FileAccess.open("user://quarter.json",FileAccess.WRITE);f.store_string("NOT A FIXTURE");f.close()
	check(not m.prepare_control() and FileAccess.get_file_as_string("user://quarter.json")=="NOT A FIXTURE","fail closed on unrelated save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://quarter.json"))
	for rep in 3:
		var o:Array=m.trial_order(rep)
		check(o[0]=="stock" and o[-1]=="stock" and o.has("npc") and o.has("cafe") and o.has("both"),"counterbalanced plans")
	m.test_mode="smoke";root.add_child(m);current_scene=m
	var s=await m.matrix_finished
	check(s.completed and s.runs.size()==4,"four routes "+str(s.error))
	for r in s.runs:
		check(r.get("ok",false) and r.get("save_verified",false) and r.get("walk_observed",false) and r.get("cafe_visible",false) and r.get("clock_advanced",false),"real controls and Host: "+str(r.get("error")))
		check(r.get("roster")==176 and r.fixture_sha256==s.control_sha256 and r.get("initial_game_minute")==s.runs[0].get("initial_game_minute"),"same starting state")
		check(r.get("cafe_restored",false) and r.get("cafe_active",false),"cafe rollback")
		check(r.get("npc_visual",{}).size()>0,"instrumented crowd")
		check(r.phases.has_all(["warmup","steady","camera_input","walk","enter_cafe","inside_cafe","exit","save"]),"all phases")
		for row in r.phases.values():check(row.frame_ms.size()==row.frames and row.max_ms>=row.p99_ms and row.p99_ms>=row.p95_ms,"all samples")
		if DisplayServer.get_name()!="headless":check(r.get("internal_px")==[640,360] and r.get("internal_px_after")==[640,360],"RD actual target")
	if DisplayServer.get_name()!="headless":
		check(s.visuals.size()==21 and s.visuals.all(func(v):return v.available and v.size==[640,360]),"real frame captures")
		check(s.clips.size()==2 and s.clips.all(func(c):return c.frame_count==6 and c.capture.size()==6 and Marshalls.base64_to_raw(c.avi_b64).slice(0,4).get_string_from_ascii()=="RIFF"),"paired actual silent motion videos")
		check(s.same_scene_rgb8.size()==7 and s.same_scene_rgb8.all(func(v):return v.exact!=null),"paired native frame hashes")
	check(s.has("report_path") and FileAccess.file_exists(s.report_path),"report written")
	if s.has("report_path"):check(FileAccess.get_file_as_string(s.report_path).contains("live-stutter-data"),"embedded payload")
	print("LIVE_MATRIX_SMOKE runs=",s.runs.size()," views=",s.visuals.size()," errors=",bad," report=",s.get("report_path",""))
	quit(0 if bad.is_empty() else 1)
