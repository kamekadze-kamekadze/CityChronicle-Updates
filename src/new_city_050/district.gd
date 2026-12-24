extends Node3D
## Isolated real-world district gate. No production world read, write or migration.
const PLAN=preload("res://new_city_050/district_plan.gd")
const ART=preload("res://new_city_050/district_art.gd")
const STREAM=preload("res://new_city_050/world_stream.gd")
const CAFE=preload("res://new_city_050/cafe_interior.gd")
const POP=preload("res://new_city_050/population.gd")
const PLAY=preload("res://new_city_050/district_play.gd")
const REPORT=preload("res://new_city_050/district_report.gd")
const SIZE=preload("res://new_city_050/internal_size_probe.gd")
const SETTINGS=preload("res://graphics_settings.gd")
const PACKAGE="org.citychronicle.firstday.district050refine"
const NAMESPACE="CityChronicleDistrict050Refine"
var stream
var art
var cafe
var population
var play
var plan=PLAN
var graphics_settings=SETTINGS.new()
var monitor
var report=REPORT.new()
var sun:DirectionalLight3D
var env:Environment
var sky_material:ProceduralSkyMaterial
var rain:GPUParticles3D
var minute:=780.0
var weather:="clear"
var phase:="startup"
var ready_for_play:=false
var night:=false
var next_light_update:=0
var status:Label
var label_metrics:Label
var panel:VBoxContainer
var buttons:Array[Button]=[]
var native_start:=Vector2i.ZERO
var native_last:=Vector2i.ZERO
var active_mode:=""
var duration_selected:=1200.0
var begin_pending:=false
var stop_pending:=false
var scheduled_night:=false
var _next_status:=0
var _initial_us:=0
var _scene_ready_ms:=0.0
var _last_stats:Dictionary={}
var _last_sample:Dictionary={}
var _writer_shown:=false
var _paused:=false
var gallery:Array[Dictionary]=[]
var phase_visits:Dictionary={}
var variant:="combined"
var selection:VBoxContainer
var variant_selected:=false
var workload:Dictionary={}

static func environment_ok()->bool:
	if OS.get_name()=="Android":
		if not OS.has_feature("city_050_district_refine") or not ProjectSettings.get_setting("application/config/use_custom_user_dir",false) or ProjectSettings.get_setting("application/config/custom_user_dir_name","")!=NAMESPACE:return false
		if not Engine.has_singleton("AndroidRuntime"):return false
		var activity=Engine.get_singleton("AndroidRuntime").getActivity()
		return activity!=null and str(activity.getPackageName())==PACKAGE
	if OS.get_name()!="Linux" or not "--city-050-district-ci" in OS.get_cmdline_user_args():return false
	var base:=OS.get_environment("XDG_DATA_HOME").simplify_path()
	return base.is_absolute_path() and base.get_file()=="citychronicle-district-ci" and ProjectSettings.globalize_path("user://").simplify_path().begins_with(base+"/")

func _ready():
	_initial_us=Time.get_ticks_usec()
	make_hud()
	if not environment_ok():
		status.text="Изолированная среда не подтверждена. Мир не открыт."
		set_process(false);return
	# Never load persistent old game files, even if someone copied them into this namespace.
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with("quarter") or name.begins_with("before.") or name.begins_with("backup"):
			status.text="Обнаружены данные старого мира. Лаборатория остановлена."
			set_process(false);return
	graphics_settings.mode="extreme";graphics_settings.values=SETTINGS.PRESETS.extreme.duplicate()
	Engine.max_fps=60
	var vp:=get_viewport();vp.scaling_3d_scale=1.0;vp.msaa_3d=Viewport.MSAA_4X
	monitor=get_node_or_null("/root/PerformanceMonitor")
	init_environment()
	if OS.get_name()=="Android":show_variant_selector()
	else:
		var selected:="combined"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--district-variant="):selected=arg.trim_prefix("--district-variant=")
		choose_variant.call_deferred(selected)

func show_variant_selector():
	status.text="Выберите сравнение · Extreme 100%"
	selection=VBoxContainer.new();panel.add_child(selection)
	for row in [["Стриминг (проверить первым)","stream"],["Оба кандидата (эксперимент)","combined"],["Только парк (эксперимент)","park"],["Контроль (исходный)","stock"]]:
		var b:=Button.new();b.text=row[0];selection.add_child(b);b.pressed.connect(choose_variant.bind(row[1]))

func choose_variant(selected:String):
	if variant_selected or selected not in ["stock","stream","park","combined"]:return
	variant_selected=true;variant=selected
	if is_instance_valid(selection):selection.queue_free()
	status.text="Загрузка района · "+variant
	_initial_us=Time.get_ticks_usec();init_world.call_deferred()

func init_world():
	art=ART.new()
	art.set_park_optimization(variant in ["park","combined"])
	stream=STREAM.new();add_child(stream);stream.configure(art,PLAN.cells(),variant in ["stream","combined"])
	cafe=CAFE.new();add_child(cafe)
	population=POP.new();add_child(population);population.setup(PLAN)
	play=PLAY.new();add_child(play);play.setup(self)
	population.set_transport(play.transport)
	cafe.entered.connect(func():stream.set_interior(true);population.set_interior("cafe"))
	cafe.exited.connect(func():stream.set_interior(false);population.set_interior(""))
	ready_for_play=true
	_scene_ready_ms=float(Time.get_ticks_usec()-_initial_us)/1000.0
	status.text="Район 0.5.0 · "+variant+" · Extreme"
	for b in buttons:b.disabled=false
	if "--district-050-smoke" in OS.get_cmdline_user_args():start_test(5.0,"software_smoke")

func init_environment():
	var sky:=Sky.new();sky_material=ProceduralSkyMaterial.new()
	sky_material.sky_top_color=Color("#4a82b6");sky_material.sky_horizon_color=Color("#d7dcce")
	sky_material.ground_bottom_color=Color("#7b796c");sky_material.ground_horizon_color=Color("#d2d8cb")
	sky_material.sun_angle_max=19.0;sky.sky_material=sky_material
	env=Environment.new();env.background_mode=Environment.BG_SKY;env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;env.ambient_light_energy=0.55;env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.fog_enabled=true;env.fog_density=0.0014;env.fog_light_color=Color("#cbd8d9")
	var we:=WorldEnvironment.new();we.environment=env;add_child(we)
	sun=DirectionalLight3D.new();sun.name="DistrictSun";sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance=100.0;sun.directional_shadow_blend_splits=true
	add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(4096,true)
	update_light()

func update_light():
	var hour:=fposmod(minute,1440.0)/60.0
	var daylight:=smoothstep(5.5,8.0,hour)*(1.0-smoothstep(18.0,21.0,hour))
	night=daylight<0.25
	sun.rotation_degrees=Vector3(-lerpf(24.0,55.0,daylight),-45.0,0)
	sun.light_energy=lerpf(0.19,1.15,daylight)
	sun.light_color=Color("#a9c1ff").lerp(Color("#fff1d7"),daylight)
	env.ambient_light_energy=lerpf(0.23,0.62,daylight)
	env.fog_light_color=Color("#26384e").lerp(Color("#c5d3d5"),daylight)
	# Change sky only when lighting class changes to avoid daily sky recompile.
	if art!=null:art.set_night(night)
	var top:=Color("#172944") if night else Color("#4a82b6")
	var horiz:=Color("#3c5273") if night else Color("#d7dcce")
	if sky_material.sky_top_color!=top:sky_material.sky_top_color=top
	if sky_material.sky_horizon_color!=horiz:sky_material.sky_horizon_color=horiz
	for lamp in get_tree().get_nodes_in_group("district_050_lamps"):
		if lamp is Light3D:lamp.visible=night
		elif lamp is Node3D:lamp.visible=night

func set_night():
	if not ready_for_play or report.active:return
	var h:=fposmod(minute,1440.0)
	minute+=fposmod((780.0 if h>=1260.0 else 1320.0)-h,1440.0)
	update_light()

func make_hud():
	var layer:=CanvasLayer.new();layer.layer=120;add_child(layer)
	var container:=Control.new();container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);container.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(container)
	panel=VBoxContainer.new();container.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);panel.offset_left=-315;panel.offset_right=-12;panel.offset_top=8
	status=Label.new();status.text="Подготовка тестового района…";status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_constant_override("outline_size",5);panel.add_child(status)
	label_metrics=Label.new();label_metrics.add_theme_constant_override("outline_size",5);panel.add_child(label_metrics)
	for row in [["Автотест 20 мин",1200.0,"auto20"],["Автотест 40 мин",2400.0,"auto40"],["Свободная игра / запись",2400.0,"manual"]]:
		var b:=Button.new();b.text=row[0];b.disabled=true;panel.add_child(b);buttons.append(b);b.pressed.connect(start_test.bind(row[1],row[2]))
	var photo:=Button.new();photo.text="Снимок для отчёта";photo.disabled=true;panel.add_child(photo);buttons.append(photo);photo.pressed.connect(capture_view)
	var day:=Button.new();day.text="День / ночь";day.disabled=true;panel.add_child(day);buttons.append(day);day.pressed.connect(set_night)
	var stop:=Button.new();stop.text="Завершить и сохранить HTML";panel.add_child(stop);stop.pressed.connect(func():finish_test("manual_stop"))

func identity()->Dictionary:
	var build:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json")) if FileAccess.file_exists("res://build_identity.json") else null
	var vp:=get_viewport()
	return {"build":build,"variant":variant,"stream_candidate":variant in ["stream","combined"],"park_candidate":variant in ["park","combined"],"requested_profile":"Extreme","scale":vp.scaling_3d_scale,"msaa":int(vp.msaa_3d),"adaptive":false,"fps_cap":Engine.max_fps,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":OS.get_model_name(),"os":OS.get_name(),"engine":Engine.get_version_info().string,"internal_start":[native_start.x,native_start.y],"viewport_output":[vp.get_visible_rect().size.x,vp.get_visible_rect().size.y],"target_physical_internal":[2712,1220],"map":"district050 stage 1–5","test_fixture_population":100,"build_scene_ms":_scene_ready_ms,"hardware":OS.get_name()=="Android"}

func start_test(duration:float,mode:String):
	if not ready_for_play or report.active or report.writer!=null or begin_pending or stop_pending:return
	begin_pending=true
	status.text="Проверка фактического рендеринга…"
	var camera:Camera3D=play.get_camera()
	native_start=await SIZE.new().measure(camera,get_tree())
	if OS.get_name()=="Android" and (RenderingServer.get_current_rendering_method()!="mobile" or native_start!=Vector2i(2712,1220) or not is_equal_approx(get_viewport().scaling_3d_scale,1.0) or get_viewport().msaa_3d!=Viewport.MSAA_4X):
		status.text="Неподтверждённый Extreme: "+str(native_start)+". Замер не начат."
		begin_pending=false;return
	active_mode=mode;duration_selected=duration;scheduled_night=false;_writer_shown=false;phase_visits.clear()
	if mode.begins_with("auto") or mode=="software_smoke":play.set_auto_route(true)
	stream.drain_events()
	play.configure_probe(true)
	report.begin(duration,mode,identity())
	begin_pending=false

func finish_test(reason:String):
	if not report.active or stop_pending:return
	stop_pending=true
	# Stop collecting before compositor measurement, include the final recorded frame.
	var final:=district_stats()
	final.phase_visits=phase_visits.duplicate()
	final.gallery=gallery.duplicate(true)
	final.logical_digest=population.digest()
	final.variant=variant
	final.play_probe=play.probe_snapshot()
	var auto_required:=active_mode.begins_with("auto")
	var coverage:=true
	for location in ["street","park","waterfront","cafe","bus","taxi"]:
		if not phase_visits.has(location+"_day") or not phase_visits.has(location+"_night"):coverage=false
	final.route_coverage=coverage
	final.route_valid=not auto_required or bool(final.play.get("route_complete_sample",false)) and coverage and int(final.population.get("logical",0))==100
	if is_instance_valid(play):play.set_auto_route(false)
	native_last=Vector2i.ZERO if reason=="focus_lost_partial" else await SIZE.new().measure(play.get_camera(),get_tree())
	final.native_end=[native_last.x,native_last.y]
	final.resolution_verified=OS.get_name()!="Android" or native_start==Vector2i(2712,1220) and native_last==native_start and is_equal_approx(get_viewport().scaling_3d_scale,1.0) and get_viewport().msaa_3d==Viewport.MSAA_4X
	final.asset_valid=int(final.population.get("asset_errors",0))==0 and int(final.population.get("failed_rigs",0))==0 and int(final.streaming.get("build_errors",0))==0 and final.streaming.get("resource_preparation",{}).get("errors",{}).is_empty() and str(final.cafe.get("error","")).is_empty()
	if reason=="completed" and (not final.route_valid or not final.resolution_verified or not final.asset_valid):reason="technical_preconditions_not_accepted"
	report.record_operations("stream",stream.drain_events())
	report.record_operations("play",play.drain_events())
	report.stop(reason,final)
	play.configure_probe(false)
	status.text="Формирование отчёта…"
	stop_pending=false

func _notification(what:int):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and OS.get_name()=="Android" and report.active:
		_paused=true
		finish_test.call_deferred("focus_lost_partial")

func district_stats()->Dictionary:
	var p:Dictionary=population.stats() if is_instance_valid(population) else {}
	var s:Dictionary=stream.stats() if is_instance_valid(stream) else {}
	var c:Dictionary=cafe.stats() if is_instance_valid(cafe) else {}
	var controls:Dictionary=play.diagnostics() if is_instance_valid(play) else {}
	return {"minute":minute,"night":night,"weather":weather,"population":p,"streaming":s,"cafe":c,"play":controls,"park":art.park_stats() if art!=null else {},"scale":get_viewport().scaling_3d_scale,"msaa":int(get_viewport().msaa_3d),"position":str(play.get_focus()) if is_instance_valid(play) else null}

func performance_context()->Dictionary:
	var ctx={"phase":phase,"location":phase,"profile":"extreme","action":active_mode,"scene":"district050","game_minute_of_day":fposmod(minute,1440.0),"night_factor":float(night)}
	var p:Dictionary=_last_stats.get("population",{})
	ctx.npc_registry=p.get("logical",100);ctx.npc_active=p.get("logical",100);ctx.npc_visible=p.get("visible",null)
	ctx.adaptive_render={"enabled":false,"scale":1.0,"reason":"fixed Extreme district","changes":0}
	return ctx

func performance_feature_state()->Dictionary:
	return {"district050":true,"actual_internal_resolution":[native_start.x,native_start.y],"content":"test district only","population_target":100}

func _process(delta:float):
	if not ready_for_play:return
	minute+=maxf(0.0,delta)*0.1
	var focus:Vector3=play.get_focus()
	var velocity:Vector3=play.get_velocity()
	var t0:=Time.get_ticks_usec()
	stream.update_focus(focus,velocity,delta)
	var t1:=Time.get_ticks_usec()
	cafe.preload_near(focus)
	var t2:=Time.get_ticks_usec()
	population.tick(delta,minute)
	var t3:=Time.get_ticks_usec()
	population.presentation_update(focus)
	var t4:=Time.get_ticks_usec()
	workload={"stream_us":t1-t0,"cafe_us":t2-t1,"simulation_us":t3-t2,"presentation_us":t4-t3}
	if report.active and active_mode.begins_with("auto") and not scheduled_night and report.elapsed()>=duration_selected*0.5:
		scheduled_night=true
		minute+=fposmod(1320.0-fposmod(minute,1440.0),1440.0)
	var now:=Time.get_ticks_msec()
	if now>=next_light_update:
		next_light_update=now+500;update_light()
	phase=play.location_phase()+("_night" if night else "_day")
	if population.backlog_minutes()>=5:phase="calendar_catchup"
	if report.active:phase_visits[phase]=true
	if now>=_next_status:
		_next_status=now+500
		_last_stats=district_stats()
		if report.active and active_mode.begins_with("auto") and not str(_last_stats.play.get("route_error","")).is_empty() and not stop_pending:
			finish_test("route_blocked_partial")
		_last_sample=monitor.snapshot() if is_instance_valid(monitor) else {}
		var p:Dictionary=_last_stats.get("population",{})
		label_metrics.text="FPS %d · %02d:%02d · жителей %d / моделей %s"%[Engine.get_frames_per_second(),int(fposmod(minute,1440.0)/60.0),int(fposmod(minute,60.0)),int(p.get("logical",0)),str(p.get("visible","н/д"))]
		if report.active:status.text="Запись %d / %d с · %s"%[int(report.elapsed()),int(duration_selected),phase]
	if report.active and not stop_pending:
		report.record_operations("stream",stream.drain_events())
		report.record_operations("play",play.drain_events())
		if report.frame(phase,_last_stats,_last_sample,workload,focus):finish_test("completed")
	var out:=report.poll()
	if not out.is_empty() and not _writer_shown:
		_writer_shown=true
		status.text="Отчёт: "+str(out.get("public_path",out.get("path","")))+" "+str(out.get("error",""))
		print("DISTRICT050_REPORT "+JSON.stringify(out))

func capture_view():
	if report.active or begin_pending or stop_pending or not ready_for_play or DisplayServer.get_name()=="headless":return
	if gallery.size()>=8:
		status.text="Достигнут предел 8 снимков";return
	await RenderingServer.frame_post_draw
	var im:=get_viewport().get_texture().get_image()
	if im==null or im.is_empty():return
	var original:=im.get_size()
	im.convert(Image.FORMAT_RGB8)
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(im.get_data())
	var sha:=hash.finish().hex_encode()
	if im.get_width()>960:im.resize(960,roundi(float(im.get_height())*960.0/im.get_width()),Image.INTERPOLATE_LANCZOS)
	var b64:=Marshalls.raw_to_base64(im.save_jpg_to_buffer(0.88))
	gallery.append({"location":play.location_phase(),"minute":minute,"camera":str(play.get_camera().global_transform),"original_size":[original.x,original.y],"rgb8_sha256":sha,"preview_jpg":b64})
	status.text="Снимок %d сохранён для следующего отчёта."%gallery.size()
