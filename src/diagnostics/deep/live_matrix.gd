extends Node
## Diagnostic entry only; three independent warm repeats of actual processed game.
signal matrix_finished(summary:Dictionary)
const LIVE=preload("res://diagnostics/deep/live_probe.gd")
const SAVE=preload("res://world_save.gd")
const HOST=preload("res://host.gd")
const STORAGE=preload("res://perf/android_report_storage.gd")
const CLIP=preload("res://diagnostics/deep/live_clip.gd")
const CONTROL="user://live_matrix_control_v1.json"
const PRIMARY="user://quarter.json"
const FACTORS=["exterior_shadows","exterior_color","cafe_lights","cafe_glass","cafe_transparency","cafe_reflections"]
const CASES=["stock","npc","cafe","both"]
var summary:Dictionary={"runs":[],"attribution":[],"visuals":[],"clips":[],"same_scene_rgb8":[],"completed":false,"error":"","attempted":0}
var child
var cafe
var armed:=false
var label:Label
var menu:VBoxContainer
var busy:=false
var lost_focus:=false
var ci:=false
var control_hash:=""
var writer:Thread
var test_mode:=""
var run_start:int

func _ready():
	ci=OS.get_name()!="Android"
	var layer:=CanvasLayer.new();layer.layer=127;add_child(layer)
	var box:=VBoxContainer.new();layer.add_child(box);box.position=Vector2(16,8)
	label=Label.new();box.add_child(label);label.add_theme_constant_override("outline_size",5)
	label.text="CityChronicle · Жители и кафе · Extreme"
	menu=VBoxContainer.new();box.add_child(menu)
	if not LIVE.environment_ok():
		label.text+="\nНеверная среда. Мир не открывался.";return
	var choices={"full":"Полное сравнение + разбор кафе","compare":"Только сравнение изменений","counters":"Только диагностика отрисовки кафе"}
	for key in CASES:choices["cold_"+key]="Первый маршрут после запуска: "+key
	for key in choices:
		var b:=Button.new();b.text=choices[key];menu.add_child(b);b.pressed.connect(run.bind(key))
	if ci and ("--live-matrix-smoke" in OS.get_cmdline_user_args() or test_mode!=""):
		run.call_deferred(test_mode if test_mode!="" else "smoke")

func _notification(w:int):
	if busy and w in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:lost_focus=true
func performance_context()->Dictionary:
	return child.performance_context() if is_instance_valid(child) else {"phase":"startup","scene":"live_matrix","location":"Матрица тестов","action":"Подготовка","profile":""}
func performance_feature_state()->Dictionary:
	return child.performance_feature_state() if is_instance_valid(child) else {}

static func owned(path:String)->bool:
	var d:Dictionary=SAVE.read(path)
	return d.get("status")=="ok" and d.world.get("players",{}).size()==1 and d.world.players.has(LIVE.OWNER) and d.world.version==SAVE.SCHEMA and d.world.get("npc_047",{}).get("agents",{}).size()==176

func prepare_control()->bool:
	if not LIVE.authorize_fixture():return false
	if not FileAccess.file_exists(CONTROL):
		if FileAccess.file_exists(PRIMARY):return false
		seed(LIVE.FIXTURE_SEED)
		var h=HOST.new()
		if h.start(LIVE.OWNER,false)!="":return false
		h.request({"key":LIVE.OWNER,"name":"Лаборатория","start":h.prices.start[2],"look":0,"npc_view_047":true})
		if not owned(PRIMARY):return false
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(PRIMARY),ProjectSettings.globalize_path(CONTROL))!=OK:return false
	if not owned(CONTROL):return false
	control_hash=FileAccess.get_sha256(CONTROL)
	return not control_hash.is_empty()

func reset_fixture()->bool:
	if is_instance_valid(child) or not LIVE.authorize_fixture() or not owned(CONTROL) or FileAccess.get_sha256(CONTROL)!=control_hash:return false
	var dir:=DirAccess.open("user://")
	if not dir:return false
	var slots:Array=[]
	for i in range(HOST.BACKUP_COUNT+3):
		var path:String=HOST.backup_path(i)
		if FileAccess.file_exists(path):
			if not owned(path):return false
			slots.append(path)
	for path in slots:
		if dir.remove(path)!=OK:return false
	var tmp:="user://live_matrix_restore.tmp"
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(CONTROL),ProjectSettings.globalize_path(tmp))!=OK or FileAccess.get_sha256(tmp)!=control_hash:return false
	return dir.rename(tmp,PRIMARY)==OK and FileAccess.get_sha256(PRIMARY)==control_hash

static func trial_order(rep:int)->Array:
	return [["stock","npc","both","cafe","stock"],["stock","cafe","npc","both","stock"],["stock","both","cafe","npc","stock"]][rep%3].duplicate()

func run(lane:String):
	if busy:return
	busy=true;menu.hide();run_start=Time.get_ticks_usec()
	Engine.max_fps=60;get_tree().root.disable_3d=false
	summary.merge({"lane":lane,"platform":OS.get_name(),"device":OS.get_model_name(),"engine":Engine.get_version_info().string,
		"build":JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json")) if FileAccess.file_exists("res://build_identity.json") else null,
		"warmth":"First measured route of process, OS and driver coldness unconfirmed. Other runs fresh main scenes, shared process caches. Repeat cold conditions by restarting same APK.",
		"clock":"Normal live Host. Same seed and initial bytes do not guarantee identical phase end conditions. Incomparable runs not accepted. Camera/save tiny samples; latest GPU asynchronous, not frame-matched.",
		"activation":"Cafe candidate active only inside. Setup and restore reported separately + route total. Ablations never equal optimizations."})
	summary.created_fixture=not FileAccess.file_exists(CONTROL)
	var at:=Time.get_ticks_usec()
	if not prepare_control():await finish("Контрольная копия не подтверждена. Мир не сброшен.");return
	summary.control_prepare_ms=(Time.get_ticks_usec()-at)/1000.0;summary.control_sha256=control_hash
	var plan:Array=[]
	if lane.begins_with("cold_"):plan.append([lane.trim_prefix("cold_"),0,false,false,"first_route"])
	elif lane=="smoke":
		for id in CASES:plan.append([id,0,false,id=="stock","software_smoke"])
	elif lane in ["full","compare","counters"]:
		if lane!="counters":
			plan.append(["stock",-1,false,false,"first_route_excluded_from_warm_pairs"])
			for rep in 3:
				for id in trial_order(rep):plan.append([id,rep,false,false,"warm_process_fresh_scene"])
			for id in CASES:plan.append([id,-1,false,true,"visual_only"])
		if lane!="compare":plan.append(["stock",-1,true,false,"frozen_attribution"])
	else:await finish("Неизвестный режим.");return
	for i in plan.size():
		if lost_focus:break
		var cfg:Array=plan[i]
		if not reset_fixture():await finish("Сброс лабораторного мира не подтверждён.");return
		label.text="%d/%d · %s · %s"%[i+1,plan.size(),cfg[0],cfg[4]]
		cafe=null;armed=false;child=LIVE.new()
		child.trial={"name":cfg[0],"npc":cfg[0] in ["npc","both"],"cafe":cfg[0] in ["cafe","both"],"rep":cfg[1],"attribution":cfg[2],"visual":cfg[3],"cache_class":cfg[4]}
		var opts:Dictionary=child.trial.duplicate()
		var prior:=Time.get_ticks_usec()
		add_child(child)
		var record:Dictionary=await child.route_finished
		record.config=opts;record.fixture_sha256=control_hash;record.route_total_ms=(Time.get_ticks_usec()-prior)/1000.0
		restore_cafe()
		var host=child.game.host_server if is_instance_valid(child.game) else null
		if host:
			child.game.set_process(false);child.game.set_physics_process(false)
			var deadline:=Time.get_ticks_msec()+30000
			while host.autosave_thread!=null and Time.get_ticks_msec()<deadline:
				host._poll_autosave();await get_tree().process_frame
			if host.autosave_thread!=null or not host.pending_location_commit.is_empty():record.ok=false;record.error="Host writer did not quiesce";lost_focus=true
		child.queue_free();await child.tree_exited
		child=null;cafe=null;host=null
		summary.runs.append(record);summary.attempted+=1
		if not record.ok and (not opts.cafe or record.get("cafe_apply",{}).get("ready",true)):
			await finish(str(record.error));return
	await finish("Потеря фокуса; частичный отчёт." if lost_focus else "")

func conditions(g)->Dictionary:
	var cr=g.boulevard.crowd
	var ids:Array=cr.visible_ids.duplicate();ids.sort()
	var named:Array=[];var anim:Array=[]
	for i in g.boulevard.walkers.size():
		var w=g.boulevard.walkers[i]
		if is_instance_valid(w) and w.is_visible_in_tree():
			named.append(i)
			var visual=w.get_node_or_null("CharacterVisual")
			if visual and is_instance_valid(visual.animation) and visual.animation.is_playing():anim.append(i)
	var q=g.performance_context()
	return {"minute":g.latest.get("minutes"),"weather":g.district.weather,"place":g.me.get("place"),"camera":str(g.camera.global_transform),
		"named_walker_slots":named,"animated_walker_slots":anim,"crowd_active_pose":cr.active_pose_count,"visible_ids":ids,"npc_visible":q.get("npc_visible"),"animated":q.get("npc_animated"),"professional":cr.professional_visible,"batched":cr.batched_person_count,
		"world_seconds":g.host_server.world.seconds,"time_usec":Time.get_ticks_usec(),"frame":Engine.get_process_frames()}

func arm_cafe(p)->Dictionary:
	if not p.trial.cafe:return {"ready":true,"affected":0,"kind":"stock"}
	cafe=load("res://diagnostics/deep/cafe_probe.gd").new()
	var ready:Dictionary=cafe.setup(p.game)
	if not ready.get("ready",false):return ready
	var a:Dictionary=cafe.apply("cafe_candidate")
	armed=a.get("ready",false);return a
func verify_cafe()->bool:return not armed or bool(cafe.check_active())
func restore_cafe()->bool:
	if cafe==null:return true
	var ok:bool=cafe.restore();armed=false;return ok

func cafe_evidence(p):
	var g=p.game
	var mode:int=g.process_mode
	g.process_mode=Node.PROCESS_MODE_DISABLED
	if p.trial.visual and DisplayServer.get_name()!="headless":await pictures(p)
	if p.trial.attribution:
		cafe=load("res://diagnostics/deep/cafe_probe.gd").new()
		summary.attribution_setup=cafe.setup(g)
		if summary.attribution_setup.get("ready",false):
			for rep in 3:
				var factors:=FACTORS.duplicate()
				if rep==1:factors.reverse()
				if rep==2:factors.push_back(factors.pop_front())
				for id in factors:
					if lost_focus:break
					var group={"rep":rep,"factor":id,"kind":"diagnostic_ablation_not_optimization","phases":[]}
					for role in ["A","B","A_restored"]:
						if lost_focus:break
						if role=="B":
							var t:=Time.get_ticks_usec()
							group.activation=cafe.apply(id)
							group.enable_ms=(Time.get_ticks_usec()-t)/1000.0
							if not group.activation.get("ready",false):break
						if role=="A_restored" and not cafe.restore():group.error="restore_failed";break
						await p.stationary("ablation_warmup",2 if ci else 48)
						await p.stationary("ablation_capture",4 if ci else 180)
						var row:Dictionary=p.result.phases.ablation_capture.duplicate(true)
						row.role=role;row.counters_end=cafe.counters(g.get_viewport())
						group.phases.append(row)
					group.restored=cafe.restore()
					group.complete=group.phases.size()==3 and group.restored and not group.has("error")
					summary.attribution.append(group)
					if not group.restored:lost_focus=true;break
		p.result.phases.erase("ablation_capture");p.result.phases.erase("ablation_warmup")
	g.process_mode=mode

func pictures(p):
	var g=p.game;var c:Camera3D=g.camera;var original:=c.global_transform
	var cafe_root:Node3D=g.original_street_049.cafe
	var poses=[["actual_camera",original]]
	for pair in [["door",Vector3(0,1.7,5.8),Vector3(0,1.3,0)],["window",Vector3(2.8,1.7,1.1),Vector3(2.8,1.3,4.8)]]:
		poses.append([pair[0],Transform3D(Basis.IDENTITY,cafe_root.to_global(pair[1])).looking_at(cafe_root.to_global(pair[2]),Vector3.UP)])
	for i in 4:
		var eye:=cafe_root.to_global(Vector3(-1.2+.8*i,1.8,4.8-.7*i))
		poses.append(["motion_%d"%i,Transform3D(Basis.IDENTITY,eye).looking_at(cafe_root.to_global(Vector3(0,1,0)),Vector3.UP)])
	var hud:CanvasLayer=label.get_parent().get_parent();hud.hide();p.status_label.hide()
	var old_ui:bool=g.ui.visible;g.ui.hide()
	var probe=load("res://diagnostics/deep/cafe_probe.gd").new() if p.trial.name=="stock" else null
	if probe:probe.setup(g)
	for pose in poses:
		if lost_focus:break
		c.global_transform=pose[1]
		var triple:Array=[]
		for role in (["stock_A","candidate_B","stock_A2"] if probe else ["live_condition"]):
			if role=="candidate_B":
				var a:Dictionary=probe.apply("cafe_candidate")
				if not a.get("ready",false):
					summary.visuals.append({"config":p.trial.name,"pose":pose[0],"role":role,"available":false,"reason":a.get("reason")});break
			if role=="stock_A2" and not probe.restore():break
			var active_probe=probe if role=="candidate_B" else cafe
			if active_probe and active_probe.prefix:active_probe.prefix.refresh()
			for i in 2:await RenderingServer.frame_post_draw
			var img:Image=g.get_viewport().get_texture().get_image()
			var row={"config":p.trial.name,"role":role,"pose":pose[0],"condition":conditions(g),"available":false}
			if img!=null and not img.is_empty() and [img.get_width(),img.get_height()] in [p.result.output_px,p.result.internal_px] and (not active_probe or active_probe.check_active()):
				img.convert(Image.FORMAT_RGB8)
				row.size=[img.get_width(),img.get_height()];row.rgb8_sha256=SAVE.digest(img.get_data())
				var jpg:=img.save_jpg_to_buffer(.75)
				if jpg.size()>320*1024:jpg=img.save_jpg_to_buffer(.40)
				if jpg.size()>320*1024:
					img.resize(mini(img.get_width(),960),maxi(1,roundi(img.get_height()*minf(1,960.0/img.get_width()))),Image.INTERPOLATE_LANCZOS)
					jpg=img.save_jpg_to_buffer(.65)
				row.gallery_size=[img.get_width(),img.get_height()]
				row.jpeg_b64=Marshalls.raw_to_base64(jpg);row.available=true
			summary.visuals.append(row);triple.append(row)
		if probe:
			probe.restore()
			var exact:Variant=null
			if triple.size()==3 and triple.all(func(x):return x.available):
				exact=triple[0].size==triple[1].size and triple[1].size==triple[2].size and triple[0].rgb8_sha256==triple[1].rgb8_sha256 and triple[1].rgb8_sha256==triple[2].rgb8_sha256
			summary.same_scene_rgb8.append({"pose":pose[0],"exact":exact,"source":"identical frozen live world/camera; native RGB8 before gallery encoding"})
	if probe and not lost_focus:
		for role in ["stock","cafe_candidate"]:
			if role!="stock":
				var applied:Dictionary=probe.apply(role)
				if not applied.get("ready",false):continue
			var frames:Array=[];var observed:Array=[];var clip_h:=0
			var n:=6 if ci else 18
			for i in n:
				if lost_focus:break
				var u:=float(i)/(n-1)
				var eye:=cafe_root.to_global(Vector3(-1.2+2.4*u,1.8,4.8-2.1*u))
				c.global_transform=Transform3D(Basis.IDENTITY,eye).looking_at(cafe_root.to_global(Vector3(0,1,0)),Vector3.UP)
				if probe.prefix:probe.prefix.refresh()
				await RenderingServer.frame_post_draw
				var tex:Image=g.get_viewport().get_texture().get_image()
				if tex==null or tex.is_empty() or [tex.get_width(),tex.get_height()] not in [p.result.output_px,p.result.internal_px]:break
				observed.append({"frame":Engine.get_frames_drawn(),"wall_usec":Time.get_ticks_usec(),"source_px":[tex.get_width(),tex.get_height()]})
				var h:=maxi(2,2*roundi(320.0*tex.get_height()/tex.get_width()))
				if clip_h!=0 and h!=clip_h:break
				clip_h=h
				tex.convert(Image.FORMAT_RGB8);tex.resize(640,h,Image.INTERPOLATE_LANCZOS);frames.append(tex.save_jpg_to_buffer(.65))
			if frames.size()==n:
				var data:=CLIP.encode(frames,640,clip_h,12)
				summary.clips.append({"role":role,"frame_count":n,"capture":observed,"width":640,"height":clip_h,"playback_hz":12,"avi_b64":Marshalls.raw_to_base64(data)})
			probe.restore()
	c.global_transform=original
	if cafe and cafe.prefix:cafe.prefix.refresh()
	g.ui.visible=old_ui;hud.show();p.status_label.show()

static func key(c:Dictionary)->Array:
	return [c.get("minute"),c.get("weather"),c.get("place"),c.get("camera"),c.get("visible_ids"),c.get("named_walker_slots"),c.get("animated_walker_slots"),c.get("crowd_active_pose"),c.get("npc_visible"),c.get("animated"),c.get("batched"),c.get("professional")]

static func compare_rows(a:Dictionary,b:Dictionary,z:Dictionary)->Dictionary:
	var reasons:Array=[]
	for field in ["start_condition","end_condition"]:
		if key(a[field])!=key(b[field]) or key(a[field])!=key(z[field]):reasons.append("unmatched_"+field)
	var unknown:=false;var first:Variant=null
	for v in [a.thermal_start,a.thermal_end,b.thermal_start,b.thermal_end,z.thermal_start,z.thermal_end]:
		if v==null:unknown=true;continue
		if int(v)>=3 or (first!=null and first!=v):reasons.append("thermal_change_or_severe");break
		first=v
	var base:float=(a.wall_ms/a.frames+z.wall_ms/z.frames)*.5
	var drift:float=absf(a.wall_ms/a.frames-z.wall_ms/z.frames)
	if base<=0 or drift>base*.1:reasons.append("wall_control_drift_gt10pct")
	var gd:Variant=null;var gdrift:Variant=null
	if a.gpu_median_ms!=null and b.gpu_median_ms!=null and z.gpu_median_ms!=null:
		gdrift=absf(a.gpu_median_ms-z.gpu_median_ms)
		var gbase:float=(a.gpu_median_ms+z.gpu_median_ms)*.5
		if gdrift<=gbase*.1 and a.gpu_samples>=a.frames*.8 and b.gpu_samples>=b.frames*.8 and z.gpu_samples>=z.frames*.8:gd=gbase-b.gpu_median_ms
	return {"comparable":reasons.is_empty(),"reasons":reasons,"thermal_unknown":unknown,"wall_control_drift_ms":drift,"gpu_control_drift_ms":gdrift,"p95_delta_ms":(a.p95_ms+z.p95_ms)*.5-b.p95_ms if reasons.is_empty() else null,"p99_delta_ms":(a.p99_ms+z.p99_ms)*.5-b.p99_ms if reasons.is_empty() else null,"wall_delta_ms":base-float(b.wall_ms)/b.frames if reasons.is_empty() else null,"gpu_delta_ms":gd if reasons.is_empty() else null}

static func classify_long_frames(r:Dictionary)->Array:
	var result:Array=[]
	var events:Array=r.get("npc_visual",{}).get("events",[])
	for ph in r.phases:
		var row:Dictionary=r.phases[ph]
		if not row.has("interval_start_usec"):continue
		var cursor:int=row.interval_start_usec
		var index:=0
		for duration in row.frame_ms:
			var end:=cursor+roundi(duration*1000.0)
			if duration>100:
				var aligned:Array=[];var covered:=0
				for e in events:
					var overlap:=mini(end,e.ticks_us+e.wall_us)-maxi(cursor,e.ticks_us)
					if overlap>0:
						aligned.append({"id":e.resident_id,"frame":e.frame,"reason":e.reason,"event_ms":e.wall_us/1000.0,"overlap_ms":overlap/1000.0,"stages_us":e.stages_us});covered+=overlap
				result.append({"phase":ph,"index":index,"interval_ms":duration,"covered_ms":covered/1000.0,"unexplained_ms":maxf(0,duration-covered/1000.0),"aligned_visual_events":aligned})
			cursor=end;index+=1
	return result

func analyze():
	summary.pairs=[]
	for run_record in summary.runs:run_record.critical_frames=classify_long_frames(run_record)
	for rep in 3:
		var pool:Array=summary.runs.filter(func(r):return r.config.rep==rep and r.config.cache_class=="warm_process_fresh_scene" and r.ok)
		if pool.size()<3 or pool[0].config.name!="stock" or pool[-1].config.name!="stock":continue
		for i in range(1,pool.size()-1):
			var b=pool[i]
			for ph in b.phases:
				if pool[0].phases.has(ph) and pool[-1].phases.has(ph):
					var row:=compare_rows(pool[0].phases[ph],b.phases[ph],pool[-1].phases[ph])
					if b.config.cafe:
						var seen:int=b.get("cafe_after",{}).get("candidate",{}).get("peak_skipped",0)
						if ph!="inside_cafe" or seen<=0:
							row.comparable=false;row.wall_delta_ms=null;row.gpu_delta_ms=null;row.p95_delta_ms=null;row.p99_delta_ms=null
							row.reasons.append("cafe_switch_inactive_in_phase" if ph!="inside_cafe" else "no_cafe_instances_trimmed")
					row.rep=rep;row.phase=ph;row.config=b.config.name;summary.pairs.append(row)
	summary.contrasts=[]
	var groups:Dictionary={}
	for row in summary.pairs:
		var k:String=str(row.config)+"/"+str(row.phase)
		if not groups.has(k):groups[k]=[]
		groups[k].append(row)
	for group in groups:
		var usable:Array=[];var tails:Array=[];var beyond:=0;var gpu:Array=[];var warm_unknown:=false
		for row in groups[group]:
			if not row.comparable:continue
			usable.append(row.wall_delta_ms);tails.append(row.p99_delta_ms)
			if row.wall_delta_ms>row.wall_control_drift_ms:beyond+=1
			if row.gpu_delta_ms!=null:gpu.append(row.gpu_delta_ms)
			warm_unknown=warm_unknown or row.thermal_unknown
		usable.sort();tails.sort();gpu.sort()
		summary.contrasts.append({"group":group,"usable_repeats":usable.size(),"planned_repeats":3,"all_three_wall_improvements_exceed_drift":usable.size()==3 and beyond==3,"median_wall_saving_ms":usable[1] if usable.size()==3 else null,"median_p99_saving_ms":tails[1] if tails.size()==3 else null,"median_gpu_saving_ms":gpu[1] if gpu.size()==3 else null,"thermal_unconfirmed":warm_unknown,"accepted":false})
	for a in summary.attribution:
		if a.complete:a.pair=compare_rows(a.phases[0],a.phases[1],a.phases[2])
	summary.skipped=summary.runs.filter(func(r):return not r.ok).map(func(r):return {"config":r.config,"reason":r.error})
	summary.all_requested_conditions_ran=summary.skipped.is_empty() and summary.completed

func finish(problem:String):
	summary.error=problem;summary.completed=problem.is_empty();summary.elapsed_ms=(Time.get_ticks_usec()-run_start)/1000.0
	analyze();label.text="Формируется отчёт…"
	writer=Thread.new()
	if writer.start(export_report.bind(summary),Thread.PRIORITY_LOW)==OK:
		while writer.is_alive():await get_tree().process_frame
		summary.merge(writer.wait_to_finish(),true)
	else:summary.report_error="Не удалось запустить запись"
	writer=null
	label.text=("Завершено" if summary.completed else "Частичный тест: "+problem)+"\n"+str(summary.get("public_path",summary.get("report_path","Нет отчёта")))+"\n"+str(summary.get("report_error",""))
	busy=false;matrix_finished.emit(summary)

static func export_report(d:Dictionary)->Dictionary:
	var base:=ProjectSettings.globalize_path(STORAGE.ROOT)
	if DirAccess.make_dir_recursive_absolute(base)!=OK:return {"report_error":"Не удалось создать папку"}
	var path:=base.path_join("CityChronicle-LiveStutter-%s-%d.html"%[Time.get_datetime_string_from_system(true).replace(":","-"),Time.get_ticks_usec()])
	var html:="<html lang='ru'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><style>body{font:16px system-ui;background:#151923;color:#eef}td,th{border:1px solid #777;padding:.35em}img{max-width:95%}</style><h1>CityChronicle · Жители и кафе</h1>"
	html+="<p>176 жителей, Extreme, 100%, MSAA 4×. Результат телефона только на Android. Живая игра и изоляция проходов показаны отдельно. Кандидат кафе действует только внутри, а не при подходе или выходе. Подготовка и длительность полного маршрута отдельно. Непроверенные условия: "+JSON.stringify(d.skipped).xml_escape()+"</p>"
	html+="<table><tr><th>Условие / повтор / кеш</th><th>Фаза</th><th>N</th><th>FPS</th><th>P95 / P99 / макс, мс</th><th>&gt;50 / &gt;100, %</th><th>GPU, мс</th><th>PSS, МиБ</th></tr>"
	for r in d.runs:
		for ph in r.phases:
			var v=r.phases[ph]
			html+="<tr><td>%s / %d / %s</td><td>%s</td><td>%d</td><td>%.2f</td><td>%.2f / %.2f / %.2f</td><td>%.2f / %.2f</td><td>%s</td><td>%s</td></tr>"%[r.config.name,r.config.rep+1,r.config.cache_class,ph,v.frames,v.fps,v.p95_ms,v.p99_ms,v.max_ms,v.frames_gt50*100.0/v.frames,v.frames_gt100*100.0/v.frames,str(v.gpu_median_ms) if v.gpu_median_ms!=null else "н/д","%.2f"%(v.pss_start/1048576.0) if v.pss_start!=null else "н/д"]
	html+="</table><h2>Создание NPC и задержки</h2><p>Длительности вложенных участков не складываются. Время события сопоставлено с монотонными границами интервала, не только с номером кадра. Остаток не приписывается GPU или Android без доказательств. Счётчики видимости по границам фаз не доказывают идентичность каждого кадра.</p>"
	for r in d.runs:
		var trace:Dictionary=r.get("npc_visual",{})
		var events:Array=trace.get("events",[]).duplicate()
		events.sort_custom(func(a,b):return a.wall_us>b.wall_us)
		html+="<details><summary>%s / повтор %d: событий %d, вытеснено %d, кадров &gt;100 мс: %d</summary>"%[r.config.name,r.config.rep+1,trace.get("total_events",0),trace.get("overwritten",0),r.critical_frames.size()]
		for e in events.slice(0,3):
			html+="<div>Кадр %d, %s, NPC %d: %.2f мс; участки (мкс) %s</div>"%[e.frame,str(e.reason).xml_escape(),e.resident_id,e.wall_us/1000.0,JSON.stringify(e.stages_us).xml_escape()]
		for h in r.critical_frames:html+="<div>%s: %.2f мс, внутри визуализации NPC %.2f мс, не атрибутировано %.2f мс</div>"%[h.phase,h.interval_ms,h.covered_ms,h.unexplained_ms]
		if r.config.cafe:
			var peak:Dictionary=r.get("cafe_after",{}).get("candidate",{})
			html+="<div>Кафе: отсечено в пике %d из %d исходных экземпляров; максимум обновления %d мкс. Ноль не считается выигрышем.</div>"%[peak.get("peak_skipped",0),peak.get("slots",0),peak.get("max_update_us",0)]
		html+="<div>Подготовка и открытие мира: %s мс; активация кафе: %s мс; откат: %s мс; весь маршрут: %s мс.</div></details>"%[str(r.get("boot_and_open_ms")),str(r.get("cafe_setup_ms")),str(r.get("cafe_restore_ms")),str(r.get("route_total_ms"))]
	html+="<h2>Парные сравнения</h2><p>Расхождения камеры, игрового времени и видимых жителей помечены. Разность в пределах разброса контрольных прогонов не считается выигрышем. Нагрев без данных не подтверждён.</p>"
	for g in d.contrasts:
		html+="<div><b>%s</b>: сопоставимых повторов %d/3, медиана Δ кадра / P99 / GPU: %s / %s / %s мс. Все три выигрыша времени кадра больше дрейфа: %s; контроль температуры: %s.</div>"%[g.group,g.usable_repeats,str(g.median_wall_saving_ms),str(g.median_p99_saving_ms),str(g.median_gpu_saving_ms),"да" if g.all_three_wall_improvements_exceed_drift else "нет","не подтверждён" if g.thermal_unconfirmed or g.usable_repeats!=3 else "доступен"]
	for row in d.pairs:html+="<div>%s / %s / %d: %s</div>"%[row.config,row.phase,row.rep+1,("Δ %.3f мс; дрейф %.3f мс"%[row.wall_delta_ms,row.wall_control_drift_ms]) if row.comparable else ("несопоставимо: "+str(row.reasons).xml_escape())]
	html+="<h2>Изоляция кафе (не игровой FPS)</h2>"
	for a in d.attribution:html+="<div>%s / %d: %s</div>"%[a.factor,a.rep+1,str(a.get("pair",a.get("activation",{}))).xml_escape()]
	html+="<h2>Ракурсы и движение камеры</h2><p>Последовательность реальных кадров, а не непрерывное видео. SHA-256 рассчитан на RGB8 до сжатия, разрешение галереи указано отдельно.</p>"
	var copy:=d.duplicate(false);copy.visuals=[]
	for item in d.visuals:
		var meta:Dictionary=item.duplicate(false);meta.erase("jpeg_b64");copy.visuals.append(meta)
		if item.get("available",false):html+="<details><summary>%s · %s · %s · %s</summary><img src='data:image/jpeg;base64,%s'></details>"%[item.config,item.pose,item.role,item.gallery_size,item.jpeg_b64]
	copy.clips=[]
	html+="<h2>Сравнение движения камеры</h2><p>Немые видео MJPEG AVI, ширина 640 пикселей с сохранением пропорций, воспроизведение 12 кадров/с. Исходные кадры реально отрисованы в полном разрешении; запись и сжатие выполнялись вне измеряемых фаз, не показывают частоту кадров игры.</p>"
	for clip in d.clips:
		var meta:Dictionary=clip.duplicate(false);meta.erase("avi_b64");copy.clips.append(meta)
		html+="<a download='CityChronicle-%s.avi' href='data:video/x-msvideo;base64,%s'>Видео: %s (%d кадров)</a><br>"%[clip.role,clip.avi_b64,clip.role,clip.frame_count]
	var raw:=JSON.stringify(copy).to_utf8_buffer()
	html+="<script id='live-stutter-data' type='application/octet-stream' data-codec='gzip+base64' data-raw-bytes='%d'>%s</script></html>"%[raw.size(),Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))]
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return {"report_error":"Не удалось открыть файл"}
	f.store_string(html);f.flush()
	var ok:=f.get_error()==OK and f.get_length()==html.to_utf8_buffer().size()
	f.close()
	if not ok or DirAccess.rename_absolute(path+".tmp",path)!=OK:return {"report_error":"Неполная запись"}
	var out={"report_path":path}
	if OS.get_name()=="Android":
		var pub=STORAGE.save(path)
		if pub.get("ok",false):out.public_path=str(pub.location).path_join(pub.name)
		else:out.report_error=str(pub.get("message","Ошибка Downloads"))
	return out
