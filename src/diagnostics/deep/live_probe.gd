extends Node
## Offline, separately entered live control. No renderer ablations, game-time overrides,
## NPC edits, fake Host, forced positions, speedups, or player save migrations.
signal route_finished(result: Dictionary)
const FLAGS = preload("res://original_graphics_flags_049.gd")
const SAVE = preload("res://world_save.gd")
const METRICS = preload("res://benchmark/android_metrics_483.gd")
const STORAGE = preload("res://perf/android_report_storage.gd")
const PROBE = preload("res://diagnostics/deep/internal_size_probe.gd")
const EXPORT = preload("res://perf/performance_export.gd")
const MARKER := "user://deep_live_fixture_v1.marker"
const TAG := "citychronicle-lightshadowlab-live-v1"
const OWNER := "111104960000111104960000111104960000111104960000"
const FIXTURE_SEED := 496735
const NAMESPACE := "CityChronicleLiveStutterLab"
const PACKAGE := "org.citychronicle.firstday.livestutterlab"
var result := {"kind":"live_control_unmodified","seed":FIXTURE_SEED,"phases":{},"ok":false,"error":"","save_verified":false,"walk_observed":false,"cafe_visible":false,"clock_advanced":false,"video_recorded":false}
var game
var monitor
var status_label: Label
var active := false
var interrupted := false
var ci := false
var export_worker: Thread
var last_frame: int
var measured: Array[float] = []
var phase_gpu: Array[float] = []
var phase_cpu: Array[float] = []
var phase_start_thermal: Variant
var trial: Dictionary = {}
var ctx:Dictionary={}
var memory:Dictionary={}
var render_counts:Dictionary={}
const COUNT_FIELDS=[["visible_draws",Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME],["visible_primitives",Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME],["shadow_draws",Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME],["shadow_primitives",Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME]]


static func environment_ok() -> bool:
	if not FLAGS.active():return false
	if OS.get_name()=="Android":
		if not OS.has_feature("city_live_stutter_lab") or not OS.has_feature("city_graphics_diagnostic") or not ProjectSettings.get_setting("application/config/use_custom_user_dir",false) or ProjectSettings.get_setting("application/config/custom_user_dir_name","")!=NAMESPACE:return false
		if not Engine.has_singleton("AndroidRuntime"):return false
		var activity=Engine.get_singleton("AndroidRuntime").getActivity()
		return activity!=null and str(activity.getPackageName())==PACKAGE
	if OS.get_name()!="Linux" or not "--city-live-lab-ci" in OS.get_cmdline_user_args():return false
	var base:=OS.get_environment("XDG_DATA_HOME").simplify_path()
	return base.is_absolute_path() and base.get_file()=="citychronicle-live-ci" and ProjectSettings.globalize_path("user://").simplify_path().begins_with(base+"/")

static func authorize_fixture() -> bool:
	if not environment_ok():return false
	if FileAccess.file_exists(MARKER):
		if FileAccess.get_file_as_string(MARKER)!=TAG:return false
		# Marker in an app-private namespace is a prerequisite, not a reason to
		# overwrite a damaged world. Never erase, migrate or roll back a previous run.
		if FileAccess.file_exists("user://quarter.json"):
			var old:Dictionary=SAVE.read("user://quarter.json")
			if old.status!="ok":return false
			var players:Dictionary=old.world.get("players",{})
			return int(old.world.version)==SAVE.SCHEMA and players.size()==1 and players.has(OWNER)
	# Fail closed on recovery slots, temporary files or stray world remnants.
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with("quarter") or name.begins_with("before.") or name.begins_with("backup"):return false
	var f:=FileAccess.open(MARKER,FileAccess.WRITE)
	if not f:return false
	f.store_string(TAG);f.close()
	return FileAccess.get_file_as_string(MARKER)==TAG

func _ready():
	var hud:=CanvasLayer.new();hud.layer=126;add_child(hud)
	status_label=Label.new();hud.add_child(status_label)
	status_label.position=Vector2(12,8)
	status_label.add_theme_color_override("font_outline_color",Color.BLACK)
	status_label.add_theme_constant_override("outline_size",5)
	status_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	begin.call_deferred()

# Telemetry observes get_tree().current_scene, which here is the lab wrapper.
# Forward the production context at its normal polling cadence; do not replace it
# with an invented "menu", private world state, or a per-frame tree scan.
func performance_context()->Dictionary:
	if is_instance_valid(game):return game.performance_context()
	return {"phase":"startup","location":"Подготовка живого теста","profile":"","action":"","scene":"live_lab"}

func performance_feature_state()->Dictionary:
	return game.performance_feature_state() if is_instance_valid(game) and game.boot_ready else {}

func _notification(w:int):
	if active and w in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:interrupted=true

func note(s:String):
	status_label.text=s
	print("GRAPHICS_LIVE ",s)

func begin():
	if not authorize_fixture():
		await finish("Изоляция не подтверждена или в тестовой папке чужой/повреждённый мир. Игра не открыта.");return
	ci=OS.get_name()!="Android"
	result.mode="linux_functional" if ci else "android_live"
	result.reused_fixture=FileAccess.file_exists("user://quarter.json")
	result.repeat_limit="A previous lab-only world is resumed without rewinding the clock. The route validates controls; repeated live sessions are not paired deterministically or mixed into the frozen A/B."
	if not trial.is_empty():
		result.kind="live_matrix_route"
		result.repeat_limit="Before each route the original lab-only Host save is restored byte for byte. Live event timing can still diverge; see phase-boundary controls."
	result.rendered=DisplayServer.get_name()!="headless"
	monitor=get_tree().root.get_node_or_null("PerformanceMonitor")
	if not monitor or monitor.disabled:
		await finish("PerformanceMonitor недоступен.");return
	result.monitor_previously_suspended=monitor.process_mode==Node.PROCESS_MODE_DISABLED
	monitor.process_mode=Node.PROCESS_MODE_ALWAYS
	var boot:=Time.get_ticks_msec()
	note("Живая игра · Extreme · "+str(trial.get("name","исходная"))+" · подготовка")
	active=true
	seed(FIXTURE_SEED)
	game=load("res://main.tscn").instantiate()
	add_child(game)
	while not game.boot_ready and Time.get_ticks_msec()-boot<180000 and not interrupted:
		await get_tree().process_frame
	if not game.boot_ready or interrupted:
		await finish("Запуск не завершился или приложение потеряло фокус.");return
	seed(FIXTURE_SEED)
	game.profile.set_value("local","owner",OWNER)
	game.nickname.text="Лаборатория";game.capital.select(2);game.tutorial=false
	game.graphics_settings.choose("extreme")
	if not trial.is_empty():game.boulevard.crowd.configure_live_probe(bool(trial.npc))
	game.open_world(false)
	if not game.running or not game.host_server or game.me.is_empty():
		await finish("Реальный локальный Host не открыл тестовый мир.");return
	result.boot_and_open_ms=Time.get_ticks_msec()-boot
	result.game_process=game.is_processing()
	result.game_inputs=game.is_processing_input() and game.is_processing_unhandled_input()
	result.offline=not game.host_server.listener.is_listening() and game.link==null
	result.profile=game.graphics_settings.mode
	result.scale=get_viewport().scaling_3d_scale
	result.msaa=get_viewport().msaa_3d
	result.adaptive=int(game.graphics_settings.values.adaptive)
	var target:Vector2i=await PROBE.new().measure(game.camera,get_tree())
	var output:=get_viewport().get_texture()
	result.output_px=[int(output.get_width()),int(output.get_height())] if result.rendered and output else null
	result.internal_px=[target.x,target.y] if target!=Vector2i.ZERO else null
	result.renderer=RenderingServer.get_current_rendering_method()
	result.driver=RenderingServer.get_current_rendering_driver_name()
	result.frame_clock="SceneTree.process_frame; wall intervals, not GPU time or presented frames. 1% low = 1000 / mean(slowest ceil(n/100) intervals); tiny cohorts are descriptive only."
	result.render_timing_note="Latest asynchronous viewport timestamps, not time-matched frame-by-frame; median and coverage per phase. Render CPU is not total CPU."
	result.raw_gpu_source="viewport timings and availability in the embedded universal report"
	if not trial.is_empty():result.raw_gpu_source="Latest nonzero viewport GPU samples; availability and median per phase in embedded live-stutter-data."
	result.internal_size_source="temporary RD compositor callback on the main Camera3D; null if unsupported. Not attached during samples."
	result.viewport_check_ok=target==Vector2i(2712,1220) and result.output_px is Array and result.output_px[0]>0 and result.output_px[1]>0 and result.renderer=="mobile" and str(result.driver).to_lower()=="vulkan"
	result.settings_match=game.graphics_settings.values==game.graphics_settings.PRESETS.extreme and game.camera.far==float(game.graphics_settings.PRESETS.extreme.distance) and Engine.max_fps==60
	result.device_start=METRICS.sample()
	if not ci and not result.viewport_check_ok:
		await finish("Не подтверждены внутренние 2712×1220 на Mobile Vulkan или доступная положительная поверхность вывода. Контрольный маршрут не засчитан.");return
	result.roster=game.host_server.world.npc_047.agents.size()
	if not result.offline or not result.game_process or not result.game_inputs or result.roster!=176 or not result.settings_match or result.profile!="extreme" or result.adaptive!=0 or not is_equal_approx(result.scale,1.0) or (result.rendered and result.msaa!=Viewport.MSAA_4X):
		await finish("Условия живого контроля нарушены.");return
	var start_seconds:float=game.host_server.world.seconds
	result.initial_game_minute=game.latest.get("minutes")
	result.initial_location=game.me.place
	if game.me.place!="square" and not await command_phase("return_to_start","square","square"):
		await finish("Не удалось вернуться в исходную точку.");return
	await stationary("warmup",12 if ci else 180)
	await stationary("steady",24 if ci else 360)
	result.camera_input=await camera_gesture()
	if not ci and not result.camera_input.get("observed",false):
		await finish("Не подтверждена реакция камеры на контрольный жест.");return
	var cell:Vector2i=game.roads.nearest(Vector2(2.25,8.8))
	if not await command_phase("walk","go:%d:%d"%[cell.x,cell.y],"street") or not result.walk_observed:
		await finish("Ходьба до улицы не подтверждена.");return
	if not await command_phase("enter_cafe","cafe","cafe"):
		await finish("Переход в кафе не завершён.");return
	result.cafe_visible=game.original_street_049.active and is_instance_valid(game.original_street_049.cafe) and game.original_street_049.cafe.is_visible_in_tree()
	if not result.cafe_visible:
		await finish("Видимость основного кафе не подтверждена.");return
	if not trial.is_empty():
		var stamp:=Time.get_ticks_usec()
		result.cafe_apply=get_parent().arm_cafe(self)
		if get_parent().cafe:result.cafe_before=get_parent().cafe.diagnostics()
		result.cafe_setup_ms=(Time.get_ticks_usec()-stamp)/1000.0
		if not result.cafe_apply.get("ready",false):
			await finish("Кафе: "+str(result.cafe_apply.get("reason","не применён вариант")));return
	await stationary("inside_cafe",12 if ci else 120)
	if not trial.is_empty():
		result.cafe_active=get_parent().verify_cafe()
		if get_parent().cafe:result.cafe_after=get_parent().cafe.diagnostics()
		if trial.get("attribution",false) or trial.get("visual",false):await get_parent().cafe_evidence(self)
		var stamp:=Time.get_ticks_usec()
		result.cafe_restored=get_parent().restore_cafe()
		result.cafe_restore_ms=(Time.get_ticks_usec()-stamp)/1000.0
		if not result.cafe_active or not result.cafe_restored:
			await finish("Кафе не восстановлено.");return
	if not await command_phase("exit","square","square"):
		await finish("Возврат на площадь не завершён.");return
	var host=game.host_server
	var before:int=host.autosave_diagnostics.completed
	var errors_before:int=host.autosave_diagnostics.errors
	var seq:int=game.me.seq
	phase_start("save")
	if not host.request_autosave():
		await finish("Host отказал в запросе сохранения.");return
	var deadline:=Time.get_ticks_msec()+30000
	while (int(host.autosave_diagnostics.completed)==before or host.autosave_thread!=null or host.autosave_pending) and Time.get_ticks_msec()<deadline and not interrupted:
		await next_frame()
	phase_end("save")
	# Validation (including checksum re-read) is explicitly outside timed frames.
	var disk:Dictionary=SAVE.read("user://quarter.json")
	if disk.status=="ok" and disk.world.get("players",{}).has(OWNER):
		var saved:Dictionary=disk.world.players[OWNER]
		var ids:Array=disk.world.npc_047.agents.keys();ids.sort()
		var live_ids:Array=host.world.npc_047.agents.keys();live_ids.sort()
		result.save_verified=ids==live_ids and ids.size()==176 and saved.seq==seq and saved.place=="square" and saved.cash==game.me.cash and saved.room==game.me.room and int(disk.world.version)==SAVE.SCHEMA
	result.save_completions=int(host.autosave_diagnostics.completed)-before
	result.save_main_thread_wait_us=host.autosave_diagnostics.save_main_thread_wait
	result.clock_advanced=float(host.world.seconds)>start_seconds
	result.device_end=METRICS.sample()
	var end_target:Vector2i=await PROBE.new().measure(game.camera,get_tree())
	result.internal_px_after=[end_target.x,end_target.y] if end_target!=Vector2i.ZERO else null
	var end_output:=get_viewport().get_texture()
	result.output_px_after=[int(end_output.get_width()),int(end_output.get_height())] if result.rendered and end_output else null
	if not ci and (end_target!=target or result.output_px_after!=result.output_px or get_viewport().msaa_3d!=Viewport.MSAA_4X or not is_equal_approx(get_viewport().scaling_3d_scale,1.0) or game.graphics_settings.values!=game.graphics_settings.PRESETS.extreme):
		await finish("Разрешение или качество изменилось в ходе маршрута.");return
	if interrupted or not result.save_verified or result.save_completions<1 or int(host.autosave_diagnostics.errors)!=errors_before or not result.clock_advanced:
		await finish("Проверка сохранения, хода времени или непрерывности не пройдена.");return
	await finish("")

func phase_start(id:String):
	note("Живая игра · "+id)
	measured.clear();phase_gpu.clear();phase_cpu.clear()
	memory=METRICS.sample();phase_start_thermal=memory.thermal_status
	render_counts.clear()
	if not trial.is_empty():ctx=get_parent().conditions(game)
	last_frame=Time.get_ticks_usec()

func next_frame():
	await get_tree().process_frame
	var now:=Time.get_ticks_usec()
	measured.append((now-last_frame)/1000.0);last_frame=now
	if result.rendered:
		var t:=METRICS.sample_viewport_timing(game.get_viewport())
		if t.render_gpu_ms!=null:phase_gpu.append(float(t.render_gpu_ms))
		if t.render_cpu_ms!=null:phase_cpu.append(float(t.render_cpu_ms))
		if not trial.is_empty():
			for field in COUNT_FIELDS:
				if not render_counts.has(field[0]):render_counts[field[0]]=[]
				render_counts[field[0]].append(game.get_viewport().get_render_info(field[1],field[2]))

func phase_end(id:String):
	if measured.is_empty():return
	var values:=measured.duplicate();values.sort()
	var total:=0.0;var long50:=0;var long100:=0
	for v in values:
		total+=v
		if v>50.0:long50+=1
		if v>100.0:long100+=1
	var gpu_value:Variant=null;var cpu_value:Variant=null
	if not phase_gpu.is_empty():
		phase_gpu.sort();gpu_value=phase_gpu[ceili(phase_gpu.size()*0.5)-1]
	if not phase_cpu.is_empty():
		phase_cpu.sort();cpu_value=phase_cpu[ceili(phase_cpu.size()*0.5)-1]
	var tail_n:=maxi(1,ceili(values.size()*0.01))
	var tail_time:=0.0
	for i in tail_n:tail_time+=values[-i-1]
	result.phases[id]={"frames":values.size(),"low_1_fps":1000.0*tail_n/tail_time if tail_time>0 else null,
		"gpu_median_ms":gpu_value,"gpu_samples":phase_gpu.size(),"cpu_render_median_ms":cpu_value,"cpu_samples":phase_cpu.size(),
		"thermal_start":phase_start_thermal,"thermal_end":METRICS.sample().thermal_status,"wall_ms":total,"fps":1000.0*values.size()/total if total>0 else null,
		"p95_ms":values[ceili(values.size()*0.95)-1],"p99_ms":values[ceili(values.size()*0.99)-1],"max_ms":values[-1],
		"frames_gt50":long50,"frames_gt100":long100,"minute":game.latest.get("minutes"),"location":game.me.get("place")}

	if not trial.is_empty():
		var row:Dictionary=result.phases[id]
		row.start_condition=ctx;row.end_condition=get_parent().conditions(game)
		row.pss_start=memory.pss_bytes;row.rss_start=memory.rss_bytes;row.static_start=memory.godot_static_bytes
		row.interval_end_usec=last_frame;row.interval_start_usec=last_frame-roundi(total*1000.0)
		row.frame_ms=measured.duplicate();row.end_frame_id=Engine.get_process_frames()
		row.first_frame_id=int(row.end_frame_id)-measured.size()+1
		row.render_count_medians={}
		for k in render_counts:
			var arr:Array=render_counts[k];arr.sort();row.render_count_medians[k]=arr[ceili(arr.size()*.5)-1]

func stationary(id:String,count:int):
	phase_start(id)
	for i in count:
		if interrupted:break
		await next_frame()
	phase_end(id)

func camera_gesture()->Dictionary:
	# Android's one-finger camera drag uses the emulated left-button path in main.
	# Dispatch through the Viewport, not direct method/property manipulation.
	var area:Rect2=game.get_viewport().get_visible_rect()
	var start:=Vector2.ZERO
	var end:=Vector2.ZERO
	for ix in [0.50,0.60,0.40,0.70,0.30]:
		for iy in [0.50,0.44,0.38,0.30,0.24]:
			var a:=area.position+area.size*Vector2(ix,iy)
			var b:=a+Vector2(32,0)
			if area.has_point(b) and not game.touches_interface(a) and not game.touches_interface(b):
				start=a;end=b;break
		if end!=Vector2.ZERO:break
	if end==Vector2.ZERO or game.world_modal_active():
		return {"observed":false,"reason":"no free touch region/modal; not tested"}
	var yaw_before:float=game.yaw
	phase_start("camera_input")
	for v in [[start,end],[end,start]]:
		var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.position=v[0];down.pressed=true;down.button_mask=MOUSE_BUTTON_MASK_LEFT
		game.get_viewport().push_input(down,true)
		var move:=InputEventMouseMotion.new();move.button_mask=MOUSE_BUTTON_MASK_LEFT;move.position=v[1];move.relative=Vector2(v[1])-Vector2(v[0])
		game.get_viewport().push_input(move,true)
		var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;up.position=v[1];up.pressed=false
		game.get_viewport().push_input(up,true)
		await next_frame()
		if v[0]==start:result.camera_orbit_delta=absf(game.yaw-yaw_before)
	phase_end("camera_input")
	return {"observed":float(result.get("camera_orbit_delta",0.0))>0.001,"restored":is_equal_approx(game.yaw,yaw_before),"source":"synthetic drag via Viewport.push_input; physical touch still pending"}

func command_phase(id:String,action:String,expected:String)->bool:
	phase_start(id)
	var prior_seq:int=game.me.seq
	var origin:Vector3=game.people[game.me.id].position
	var saw_path:=false
	game.command(action) # same queue, acknowledgement, save gate and tracking as UI input.
	var deadline:=Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<deadline and not interrupted:
		await next_frame()
		var pos:Vector3=game.people[game.me.id].position
		if game.moving():saw_path=true
		if id=="walk" and saw_path and pos.distance_to(origin)>0.05:result.walk_observed=true
		if int(game.me.seq)>prior_seq and game.me.place==expected and not game.moving() and game.queue.is_empty():
			phase_end(id);return true
	phase_end(id)
	return false

func finish(error:String):
	active=false;result.error=error;result.ok=error.is_empty()
	if interrupted:result.error="Потеря фокуса: живой прогон неполный.";result.ok=false
	if not trial.is_empty():
		if game and game.boot_ready and game.boulevard.crowd.has_method("snapshot_live_probe"):result.npc_visual=game.boulevard.crowd.snapshot_live_probe()
		route_finished.emit(result);return
	if monitor and game and game.running:
		var snapshot:Dictionary=monitor.report()
		export_worker=Thread.new()
		var started:=export_worker.start(write_report.bind(snapshot,result.duplicate(true)),Thread.PRIORITY_LOW)
		if started==OK:
			while export_worker.is_alive():await get_tree().process_frame
			var written:Dictionary=export_worker.wait_to_finish()
			result.merge(written,true)
			result.report_saved=written.has("report_path")
			result.public_copy_verified=written.has("public_path")
		else:result.report_error=error_string(started)
		export_worker=null
	if result.ok:
		var destination:=str(result.get("public_path",result.get("report_path","Отчёт не создан")))
		if result.has("report_error"):destination+=" · Ошибка экспорта: "+str(result.report_error)
		note("Маршрут завершён. Свободная игра включена.\n"+destination)
	else:note("Живой маршрут не пройден: "+str(result.error)+"\n"+str(result.get("public_path",result.get("report_error",""))))
	route_finished.emit(result)
	if result.ok and OS.get_name()=="Android":
		await get_tree().create_timer(12).timeout
		if is_instance_valid(status_label):status_label.hide()

static func write_report(snapshot:Dictionary, record:Dictionary)->Dictionary:
	var root_path:=ProjectSettings.globalize_path(STORAGE.ROOT)
	var err:=DirAccess.make_dir_recursive_absolute(root_path)
	if err!=OK:return {"report_error":error_string(err)}
	var path:=root_path.path_join("CityChronicle-LightShadowLive-%s-%d.html"%[Time.get_datetime_string_from_system(true).replace(":","-"),Time.get_ticks_usec()])
	var escaped:=JSON.stringify(record,"  ").xml_escape()
	var section:="<section><h1>Живая игра · исходная Extreme</h1><p>Автоматический маршрут через штатную очередь одиночной игры. Не A/B, не ручная приёмка; ввод остаётся включён. Видео не записывается. Фазы размечены отдельно; накопительная штатная телеметрия ниже может включать запуск лаборатории.</p><pre style='white-space:pre-wrap'>"+escaped+"</pre></section>"
	var html:String=EXPORT.html_text(snapshot).replace("<body><main>","<body><main>"+section)
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return {"report_error":error_string(FileAccess.get_open_error())}
	var bytes:=html.to_utf8_buffer()
	f.store_buffer(bytes);f.flush()
	var ok:=f.get_error()==OK and f.get_length()==bytes.size();f.close()
	if not ok:return {"report_error":"short write"}
	err=DirAccess.rename_absolute(path+".tmp",path)
	if err!=OK:return {"report_error":error_string(err)}
	# Only this generator's app-private exports; no Downloads or game saves.
	var owned:Array[String]=[]
	for name in DirAccess.get_files_at(root_path):
		if name.begins_with("CityChronicle-LightShadowLive-") and name.ends_with(".html") and name!=path.get_file():owned.append(name)
	owned.sort()
	while owned.size()>=6:
		DirAccess.remove_absolute(root_path.path_join(owned.pop_front()))
	var out:={"report_path":path}
	if OS.get_name()=="Android":
		var pub:=STORAGE.save(path)
		if pub.get("ok",false):out.public_path=str(pub.location).path_join(str(pub.name))
		else:out.report_error=pub.get("message","Android MediaStore write failed")
	return out

func _exit_tree():
	if export_worker: export_worker.wait_to_finish()
