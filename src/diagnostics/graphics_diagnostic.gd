extends Node
## Isolated rendering fixture. Never installed as a production autoload.
const Metrics = preload("res://benchmark/android_metrics_483.gd")
const Flags = preload("res://original_graphics_flags_049.gd")
const Character = preload("res://character_visual.gd")
const OWNER := "004900490049004900490049004900490049004900490049"
const FIXTURE_SEED := 496735
const DAY := ["sun_off","vegetation_hidden","vegetation_hidden_sun_off","vegetation_shadows_off","buildings_shadows_off","npc_shadows_off","transport_shadows_off","terrain_shadows_off"]
const NIGHT := ["bank_off","street_off","all_off","night_receiver_candidate"]
const EXTENDED_DAY := ["sun_one_cascade","sun_two_cascades","street_shadows_off","other_shadows_off"]
const CANDIDATE := "night_receiver_candidate"
const REQUIRED_SIZE := Vector2i(2712,1220)
const LIVE_SCENE := "res://diagnostics/deep/live_probe.tscn"
const WARM_FRAMES := 48
const SAMPLE_FRAMES := 180
const REPEATS := 3

# The fixture uses the actual Host and population, but it never loads, saves or
# listens. Admission/observation run in memory; no financial commands are issued.
class FixtureHost extends "res://host.gd":
	func save(_path = PATH):
		dirty=false
		return true

# Capture only metadata for the actual render buffers. No image readback. Use
# during warm-up then detach before timed frames (compositors can split passes).
class SizeProbe extends CompositorEffect:
	var size := Vector2i.ZERO
	var lock := Mutex.new()
	func _init():
		effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	func _render_callback(_stage: int, data: RenderData):
		var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
		if buffers:
			var value := buffers.get_internal_size()
			lock.lock()
			size = value
			lock.unlock()
	func read() -> Vector2i:
		lock.lock()
		var value := size
		lock.unlock()
		return value

var game
var host
var root_view: Window
var label: Label
var cancel_button: Button
var sampling_started:=false
var smoke := false
var current_minute := 780
var progress := 0
var abort_reason := ""
var interruptions := 0
var fixture_id := ""
var expected_resolution := Vector2i.ZERO
var active_candidate: RefCounted
var frame_sync: bool = false
var local_pictures:Dictionary={}
var picture_dir:=""
var visual_images := {}
var visual_view: String = ""
var selected_lane: String = "full"
var menu_chosen := false
var clips: Array = []
var population := {}
var result := {"metadata":{}, "runs":[], "visuals":{}, "candidates":{}, "full_screenshots":{}}

func lane_factors(minute:int,rep:int) -> Array:
	var o:Array=(DAY if minute==780 else NIGHT).duplicate()
	if selected_lane=="extended_day" and minute==780:o=EXTENDED_DAY.duplicate()
	if rep % 3 == 1: o.reverse()
	elif rep % 3 == 2: o.push_back(o.pop_front())
	return o

func camera_pose(phase:float) -> Transform3D:
	# Continuous loop center → park → center, indexed by measured frame, not wall time.
	if visual_view=="bank":
		return Transform3D(Basis.IDENTITY,Vector3(10,3.2,10)).looking_at(Vector3(14,2,16),Vector3.UP)
	if visual_view=="street":
		return Transform3D(Basis.IDENTITY,Vector3(2,2.7,10)).looking_at(Vector3(-6,1,-4),Vector3.UP)
	var weight := 0.5-0.5*cos(TAU*phase)
	var focus := Vector3(0,1,0).lerp(Vector3(-3,1,14.25),weight)
	var eye := focus + Vector3(10,8,13)
	return Transform3D(Basis.IDENTITY,eye).looking_at(focus,Vector3.UP)

func _ready():
	root_view = get_tree().root
	var layer := CanvasLayer.new()
	layer.layer=127
	add_child(layer)
	label=Label.new()
	layer.add_child(label)
	label.position=Vector2(12,12)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",6)
	label.text="CityChronicle · Диагностика графики"
	cancel_button=Button.new()
	layer.add_child(cancel_button)
	cancel_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	cancel_button.offset_left=-244
	cancel_button.offset_right=-8
	cancel_button.offset_top=4
	cancel_button.text="Остановить и сохранить"
	cancel_button.pressed.connect(func():abort_reason="Остановлено пользователем")

	if OS.get_name()!="Android":
		run.call_deferred()
	else:
		choose_mode.call_deferred()

func choose_mode():
	if not guard():
		say("Остановлено: неверный пакет лаборатории.");return
	cancel_button.hide()
	say("Глубокая диагностика света и теней. Полная матрица запустится через 8 секунд.\nЖивой режим запускается только по вашему выбору.")
	var bar:=VBoxContainer.new()
	label.get_parent().add_child(bar)
	bar.position=Vector2(12,95)
	for item in [["full","Полный тест"],["day","Только дневная матрица"],["night","Только ночная матрица"],["extended_day","Отдельно: каскады и прочие тени"],["live","Живой режим"]]:
		var button:=Button.new()
		bar.add_child(button);button.text=item[1]
		button.pressed.connect(select_mode.bind(item[0],bar))
	await get_tree().create_timer(8.0).timeout
	if not menu_chosen and is_inside_tree():select_mode("full",bar)

func select_mode(choice:String,bar:Control):
	if menu_chosen:return
	menu_chosen=true
	bar.hide();bar.queue_free()
	if choice=="live":
		open_live();return
	selected_lane=choice;cancel_button.show()
	run.call_deferred()

func open_live():
	root_view.disable_3d=false;Engine.max_fps=60
	if get_tree().change_scene_to_file(LIVE_SCENE)!=OK:say("Не удалось открыть живой режим.")

func live_button():
	var button:=Button.new()
	label.get_parent().add_child(button)
	button.position=Vector2(12,236);button.text="Открыть отдельный живой тест"
	button.pressed.connect(open_live)

func _notification(what:int):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		interruptions+=1
		if sampling_started:abort_reason="Приложение потеряло фокус. Серия прервана."

func guard() -> bool:
	if OS.get_name()=="Android":
		if not OS.has_feature("city_graphics_diagnostic") or not Flags.active():return false
		if ProjectSettings.get_setting("application/config/custom_user_dir_name","")!="CityChronicleLightShadowLab" or not ProjectSettings.get_setting("application/config/use_custom_user_dir",false):return false
		if not Engine.has_singleton("AndroidRuntime"):return false
		var activity=Engine.get_singleton("AndroidRuntime").getActivity()
		return activity!=null and str(activity.getPackageName())=="org.citychronicle.firstday.lightshadowlab"
	smoke = "--graphics-diag-smoke" in OS.get_cmdline_user_args()
	return smoke and Flags.active() and OS.get_environment("XDG_DATA_HOME").get_file()=="citychronicle-graphics-diagnostic" and DisplayServer.get_name()!="headless"

func say(message: String):
	label.text=message
	print("GRAPHICS_DIAG ",message)

func run():
	if not guard():
		say("Остановлено: это не изолированная диагностическая сборка.")
		return
	if FileAccess.file_exists("user://quarter.json") and not (FileAccess.file_exists("user://deep_live_fixture_v1.marker") and FileAccess.get_file_as_string("user://deep_live_fixture_v1.marker")=="citychronicle-lightshadowlab-live-v1"):
		say("В изолированной папке уже есть сохранение: оно не открыто и не изменено.")
		return
	var monitor=get_tree().root.get_node_or_null("PerformanceMonitor")
	if monitor:
		monitor.process_mode=Node.PROCESS_MODE_DISABLED
		if "_panel" in monitor and is_instance_valid(monitor._panel): monitor._panel.set_mode("hidden")
	DisplayServer.screen_set_keep_on(true)
	picture_dir="user://compare_captures/latest" # bounded private gallery: replace only fixed lab-owned filenames
	result.metadata={"version":"0.4.9.6","fixture_source_base":"42a0ba3b8f9b4fab5e865ebbee0c2df442424bb4","production_baseline":"0.4.9.6 / code 84 (f26bf72)","engine":Engine.get_version_info().string,"platform":OS.get_name(),"device":OS.get_model_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"display_px":str(DisplayServer.screen_get_size()),"seed":FIXTURE_SEED,"started_utc":Time.get_datetime_string_from_system(true),"fixture":"Авторитетная игровая сцена, 176 реальных жителей. Замороженный снимок: логика Host, перемещения, ввод, UI, сетевые запросы и сохранения не измеряются. Фиксированный маршрут камеры и шаг воспроизведения активных скелетных клипов.","order":"baseline → variant → restored; прямой, обратный, со сдвигом; контроль дрейфа по соседним базам","mode":"desktop smoke" if smoke else "device","warm_frames":2 if smoke else WARM_FRAMES,"frames_per_run":4 if smoke else SAMPLE_FRAMES,"repetitions":1 if smoke else REPEATS,"vsync_mode":DisplayServer.window_get_vsync_mode(),"factor_ids":DAY+NIGHT,"optional_day":EXTENDED_DAY,"selected_lane":selected_lane,"per_cascade_gpu_ms":null,"per_light_gpu_ms":null,"unavailable_reason":"No per-cascade or per-light GPU timestamps in this fixture. Shadow primitives and draws are measured aggregate viewport counters, not time per pass.","frame_source":"monotonic frame_post_draw intervals (paced application frames, not Android SurfaceFlinger present timestamps)","timing_source":"Godot viewport render times, latest reported, not necessarily same frame. TIME_PROCESS is not total CPU frame time.","memory_source":"AndroidMetrics at trial boundaries, not peak during trial","size_source":"RD actual internal 3D target sampled before timing via transient CompositorEffect; unobservable on unsupported renderers"}
	if FileAccess.file_exists("res://build_identity.json"):
		var ident=JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json"))
		if ident is Dictionary:result.metadata.build_identity=ident
	result.metadata.package="org.citychronicle.firstday.lightshadowlab" if OS.get_name()=="Android" else null
	result.metadata.method_limits="Замороженная логика и фиксированная проекция не доказывают наличие или отсутствие утечки, прогрева драйвера, рывков ввода или фризов в продолжительной живой игре. Н/д total CPU frame и SurfaceFlinger. Число активных эффектов не равно их стоимости."
	say("Подготовка города… Серия завершится автоматически. Можно остановить раньше и сохранить неполный отчёт.")
	seed(FIXTURE_SEED)
	var packed:=load("res://main.tscn") as PackedScene
	if not packed:abort_reason="Не загружена основная сцена"
	if abort_reason.is_empty():
		game=packed.instantiate()
		add_child(game)
		var deadline:=Time.get_ticks_msec()+180000
		while not game.boot_ready and Time.get_ticks_msec()<deadline:await get_tree().process_frame
		if not game.boot_ready:abort_reason="Тайм-аут подготовки города"
	if abort_reason.is_empty():
		game.process_mode=Node.PROCESS_MODE_DISABLED
		seed(FIXTURE_SEED)
		host=FixtureHost.new(game.roads)
		host.owner=OWNER
		host.world.estate={}
		host.prepare_living_city()
		game.host_server=host
		game.running=true
		game.tutorial=false
		var initial=host.request({"key":OWNER,"name":"Диагностика","start":host.prices.start[0],"look":0,"npc_view_047":true})
		if initial.has("error"):abort_reason=str(initial.error)
		else:game.show_world(initial)
	if abort_reason.is_empty():
		game.ui.hide()
		sampling_started=true
		Metrics.configure_viewport_timing(root_view,true)
		for minute in [780,1320]:
			if (selected_lane=="night" and minute==780) or (selected_lane in ["day","extended_day"] and minute==1320):continue
			current_minute=minute
			for m in range(int(host.world.npc_047.minute)+5,minute+1,5):
				host.world.seconds=(m-480)/0.8
				host.living_city_step(m)
				if m%30==0:await get_tree().process_frame
			game.show_world(host.request({"key":OWNER,"npc_view_047":true}))
			game.ui.hide()
			fixture_id=JSON.stringify(host.world.npc_047).sha256_text()
			await configure_extreme()
			if not abort_reason.is_empty():break
			for rep in (1 if smoke else REPEATS):
				for factor in lane_factors(minute,rep):
					await measure_pair(factor,rep)
					if not abort_reason.is_empty():break
				if not abort_reason.is_empty():break
			if not abort_reason.is_empty():break
			# Pixel readback and encoding are confined to a separate pass AFTER every
			# timed A/B/A for this time of day, with no growing Image buffers in B.
			# Availability ablations intentionally change pixels. Only the single receiver
			# candidate has a visual equivalence gate. No combined "optimization".
			var key:="%d:0:%s"%[minute,CANDIDATE]
			if minute==1320 and result.candidates.get(key,{}).get("status","")=="measured":
				for view in ["center","bank","street"]:
					visual_view=view
					await capture_visual_pair(CANDIDATE,key,key+"@"+view)
					if not abort_reason.is_empty():break
				visual_view=""
				if abort_reason.is_empty():await capture_motion(key)
				var exact:=true
				for suffix in ["center","bank","street","motion0","motion1","motion2","motion3"]:
					if result.visuals.get(key+"@"+suffix,{}).get("status")!="exact":exact=false
				for r in result.runs:
					if r.factor==CANDIDATE:r.visual_gate="exact" if exact else "unverified";r.visual_reference=key+"@*"
			if not abort_reason.is_empty():break
	dispose_candidate()

	sampling_started=false
	cancel_button.hide()
	root_view.disable_3d=true
	Engine.max_fps=15
	result.metadata["abort_reason"]=abort_reason
	result.metadata["finished_utc"]=Time.get_datetime_string_from_system(true)
	say("Формируется HTML-отчёт…")
	var report=load("res://diagnostics/graphics_report.gd")
	var worker:=Thread.new()
	if not report or worker.start(func():return report.write_report(result))!=OK:
		say("Не удалось запустить запись HTML.");return
	while worker.is_alive():await get_tree().process_frame
	var written=worker.wait_to_finish()
	var path:=str(written.get("public_path",""))
	if path.is_empty():
		if OS.get_name()=="Android" and written.get("ok",false):
			path="HTML создан во внутренней папке. Не удалось сохранить в Загрузки: "+str(written.get("error",""))
		else:path=str(written.get("path",""))
	say(("Завершено" if abort_reason.is_empty() else "Остановлено: "+abort_reason)+"\n"+(path if written.get("ok",false) else "Ошибка HTML: "+str(written)))
	if not smoke:
		if not local_pictures.is_empty():gallery_button()
		live_button()
	DisplayServer.screen_set_keep_on(false)
	if smoke:get_tree().quit(0 if abort_reason.is_empty() and written.get("ok",false) else 3)

func configure_extreme():
	var graphics=game.graphics_settings
	graphics.mode="extreme"
	graphics.values=graphics.PRESETS.extreme.duplicate(true)
	game.camera.global_transform=camera_pose(0.0)
	game.camera.current=true
	game.apply_graphics()
	var crowd=game.boulevard.crowd
	# All presets replay the same published host snapshot. Clear interpolation
	# clocks/avoidance history, not the resident roster or the source scene.
	crowd.live_snapshot=null
	crowd.local_avoidance.clear()
	crowd.live_heading.clear()
	crowd.age=0.0
	crowd.live_at=0.0
	crowd.last=Vector3.INF
	crowd.refresh=0.0
	crowd.pose_delay=0.0
	game.boulevard.live_snapshot=null
	game.boulevard.live_elapsed=0.0
	game.boulevard.time=0.0
	for i in 48:
		crowd.tick(game,1.0/60,Vector3.ZERO)
		game.boulevard.sync_walkers(1.0/60,Vector3.ZERO)
		game.original_entry_gate_049.observe(game)
		if i%4==0:await get_tree().process_frame
	game.district.clock=-1
	game.district.update(game,current_minute,str(game.me.get("place","square")))
	game.landscape.update()
	game.ui.hide()
	if game.original_entry_gate_049.active or root_view.disable_3d or not game.original_street_049.active or host.world.npc_047.agents.size()!=176:
		abort_reason="Нет готового профессионального города с 176 жителями";return
	population={"registry":host.world.npc_047.agents.size(),"crowd_visible":crowd.visible_ids.size(),"professional":crowd.professional_visible,"visible_ids":crowd.visible_ids.duplicate(),"active_poses":crowd.active_pose_count}
	if crowd.visible_ids.is_empty() or crowd.professional_visible!=crowd.visible_ids.size():
		abort_reason="Не подготовлены профессиональные модели жителей";return
	clips.clear()
	for cv in game.find_children("CharacterVisual","Node3D",true,false):
		if not cv.is_visible_in_tree() or cv.get_script()!=Character or cv.animation==null or cv.get_parent() in game.people.values():continue
		cv._process(1.0/60)
		var anim: AnimationPlayer=cv.animation
		if anim.is_playing():
			clips.append([anim,anim.current_animation,0.0,anim.speed_scale])
	expected_resolution=await probe_size()

func probe_size() -> Vector2i:
	# A packed Mobile project can retain its method name under the dummy
	# Headless driver; frame_post_draw is not guaranteed in that mode.
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method() not in ["mobile","forward_plus"]:return Vector2i.ZERO
	var old:Compositor=game.camera.compositor
	var compositor:=Compositor.new()
	var probe:=SizeProbe.new()
	var all:Array[CompositorEffect]=[]
	if old:all.assign(old.compositor_effects)
	all.append(probe)
	compositor.compositor_effects=all
	game.camera.compositor=compositor
	# Poll on bounded process frames, never wait solely for an absent draw
	# signal (e.g. Android loses its drawable surface during a pause).
	var deadline:=Time.get_ticks_msec()+2000
	for i in 120:
		await get_tree().process_frame
		if probe.read()!=Vector2i.ZERO or not abort_reason.is_empty() or Time.get_ticks_msec()>=deadline:break
	game.camera.compositor=old
	return probe.read()

func quality_matches() -> bool:
	var g=game.graphics_settings
	return g.mode=="extreme" and g.values==g.PRESETS.extreme and g.values.adaptive==0 and is_equal_approx(root_view.scaling_3d_scale,1.0) and root_view.msaa_3d==Viewport.MSAA_4X and Engine.max_fps==60 and game.camera.far==float(g.PRESETS.extreme.distance)

func dispose_candidate():
	if active_candidate:
		active_candidate.dispose()
		active_candidate=null
	frame_sync=false

func candidate_for(factor:String)->RefCounted:
	if factor not in DAY and factor not in NIGHT and factor not in EXTENDED_DAY:return null
	var path:="res://diagnostics/deep/"+("night_probe.gd" if factor in NIGHT else "shadow_probe.gd")
	if not ResourceLoader.exists(path):return null
	var script:Script=load(path)
	if not script or not script.can_instantiate():return null
	var probe:RefCounted=script.new()
	probe.set("factor",factor)
	return probe

func measure_pair(factor:String,rep:int):
	var group:="%d:%d:%s"%[current_minute,rep,factor]
	var record:={"factor":factor,"status":"pending","minute":current_minute,"repetition":rep}
	result.candidates[group]=record
	visual_images.clear()
	# A is sampled BEFORE any new nodes, cached resources or candidates exist.
	await capture(group,"baseline",factor,rep,0)
	if not abort_reason.is_empty():return
	active_candidate=candidate_for(factor)
	if active_candidate==null:record.status="missing";return
	var prep_start:=Time.get_ticks_usec()
	var summary:Dictionary=active_candidate.prepare(game)
	record.prepare_usec=Time.get_ticks_usec()-prep_start
	record.prepare=summary
	record.kind="quality_candidate" if factor==CANDIDATE else "DIAGNOSTIC_ABLATION_NOT_OPTIMIZATION"
	var count:=int(summary.get("affected",0))
	if not summary.get("ready",false) or count<=0:
		record.status="not applicable / zero targets";dispose_candidate();return
	var enable_start:=Time.get_ticks_usec()
	var enabled_ok:bool=active_candidate.set_enabled(true)
	record.enable_usec=Time.get_ticks_usec()-enable_start
	if not enabled_ok:
		record.status="activation failed";dispose_candidate();abort_reason="Не включён кандидат "+factor;return
	frame_sync=active_candidate.has_method("sync_frame")
	await capture(group,"variant",factor,rep,count)
	record.active=active_candidate.diagnostics().duplicate(true)
	frame_sync=false
	var restore_start:=Time.get_ticks_usec()
	var reverted:bool=active_candidate.set_enabled(false)
	record.restore_usec=Time.get_ticks_usec()-restore_start
	record.disabled=active_candidate.diagnostics().duplicate(true)
	dispose_candidate()
	if not reverted:record.status="restore failed";abort_reason="Не восстановлен исходный режим: "+factor;return
	if not abort_reason.is_empty():return
	await capture(group,"restored",factor,rep,0)
	if not abort_reason.is_empty():return
	record.status="measured"

func capture_visual_pair(factor:String,source_group:String,group:String):
	var baseline_size:=Vector2i.ZERO
	for row in result.runs:
		if row.get("pair_id")==source_group and row.get("role")=="baseline":
			var measured:Array=row.output_size
			baseline_size=Vector2i(measured[0],measured[1])
			break
	var attempts:Array=[]
	label.hide()
	cancel_button.modulate.a=0.0
	# Retry the entire triple only for a readback/activation failure. Never
	# re-shoot merely because the candidate differs from its control.
	for retry in 3:
		visual_images.clear()
		var attempt:={"attempt":retry+1,"expected_output":[baseline_size.x,baseline_size.y],"roles":{}}
		attempts.append(attempt)
		visual_images.baseline=await take_image(factor,"baseline",baseline_size,attempt)
		if abort_reason.is_empty():
			active_candidate=candidate_for(factor)
			if active_candidate==null:
				attempt.prepare={"ready":false,"reason":"cannot load candidate"}
			else:
				var diag:Dictionary=active_candidate.prepare(game)
				attempt.prepare=diag.duplicate(true)
				var enabled:bool=false
				if diag.get("ready",false) and diag.get("affected",0)>0:enabled=active_candidate.set_enabled(true)
				attempt.enabled=enabled
				if enabled:
					frame_sync=active_candidate.has_method("sync_frame")
					visual_images.variant=await take_image(factor,"variant",baseline_size,attempt)
					attempt.active=active_candidate.diagnostics().duplicate(true)
					frame_sync=false
					attempt.disabled=active_candidate.set_enabled(false)
					if not attempt.disabled:abort_reason="Визуальный прогон не восстановил "+factor
			dispose_candidate()
		if abort_reason.is_empty():visual_images.restored=await take_image(factor,"restored",baseline_size,attempt)
		var comparison:=visual_comparison(visual_images.get("baseline"),visual_images.get("variant"),visual_images.get("restored"))
		for role in ["baseline","variant","restored"]:
			if not attempt.roles.has(role):
				attempt.roles[role]={"size":null,"error":abort_reason if not abort_reason.is_empty() else "candidate prepare/enable failed; role not captured"}
		attempt.status=comparison.status
		print("GRAPHICS_VISUAL ",group," ",JSON.stringify(attempt))
		if comparison.status!="unavailable" or not abort_reason.is_empty():break
		# Drain deferred renderer/scene cleanup before next A (outside benchmarks).
		for i in 4:await RenderingServer.frame_post_draw
	cancel_button.modulate.a=1.0
	label.show()
	var a:Image=visual_images.get("baseline")
	var b:Image=visual_images.get("variant")
	var c:Image=visual_images.get("restored")
	var v:=visual_comparison(a,b,c)
	v.attempts=attempts
	v.factor=factor
	v.minute=current_minute
	v.scope="Dedicated A/B/A visual comparison after timed repetitions; at most 3 complete attempts for failed capture"
	v.camera_phase=screenshot_phase(factor)
	v.view=visual_view
	v.camera_transform=str(camera_pose(screenshot_phase(factor)))
	v.width=a.get_width() if a else null
	v.height=a.get_height() if a else null
	v.frames={}
	v.lossless_local={}
	if not visual_images.is_empty():
		for role in ["baseline","variant","restored"]:
			var im:Image=visual_images.get(role)
			if im!=null:
				if role!="restored":
					var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(picture_dir))
					var image_path:=picture_dir.path_join(group.replace(":","-")+"-"+role+".png")
					if err==OK:err=im.save_png(image_path)
					if err==OK:local_pictures[group+" / "+role]=image_path
					v.lossless_local[role]="available in app gallery" if err==OK else error_string(err)
				var thumbnail:Image=im.duplicate()
				thumbnail.resize(mini(480,im.get_width()),maxi(1,roundi(480.0*im.get_height()/im.get_width())) if im.get_width()>480 else im.get_height(),Image.INTERPOLATE_LANCZOS)
				v.frames[role]=Marshalls.raw_to_base64(thumbnail.save_jpg_to_buffer(0.84))
				# Budget full-size previews independently of lossless timings and pixel comparisons.
				if role!="restored":
					for q in [0.87,0.70,0.51,0.35,0.22]:
						var jpg:=im.save_jpg_to_buffer(q)
						if jpg.size()<=145*1024:
							result.full_screenshots[group+"/"+role]=Marshalls.raw_to_base64(jpg)
							break
	result.visuals[group]=v
	visual_images.clear()

func gallery_button():
	var button:=Button.new()
	label.get_parent().add_child(button)
	button.position=Vector2(12,170)
	button.text="Сравнить кадры A/B без сжатия"
	button.pressed.connect(open_gallery)

func open_gallery():
	var panel:=PanelContainer.new()
	label.get_parent().add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column:=VBoxContainer.new()
	panel.add_child(column)
	var bar:=HBoxContainer.new()
	column.add_child(bar)
	var selector:=OptionButton.new()
	var keys:=local_pictures.keys()
	for key in keys:selector.add_item(str(key))
	bar.add_child(selector)
	var zoom:=CheckButton.new()
	zoom.text="1:1";bar.add_child(zoom)
	var close:=Button.new()
	close.text="Закрыть";bar.add_child(close)
	var scroller:=ScrollContainer.new()
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(scroller)
	var pic:=TextureRect.new()
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pic.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroller.add_child(pic)
	var update_zoom:=func():
		pic.custom_minimum_size=pic.texture.get_size() if zoom.button_pressed and pic.texture!=null else Vector2.ZERO
	var show_image:=func(index:int):
		var decoded:=Image.load_from_file(local_pictures[keys[index]])
		if decoded==null or decoded.is_empty():
			pic.texture=null
			selector.tooltip_text="Не удалось открыть снимок"
		else:pic.texture=ImageTexture.create_from_image(decoded)
		update_zoom.call()
	show_image.call(0)
	selector.item_selected.connect(show_image)
	zoom.toggled.connect(func(_on:bool):update_zoom.call())
	close.pressed.connect(panel.queue_free)

func screenshot_phase(factor:String) -> float:
	return 0.5 if factor=="vegetation" else 0.0

func take_image(factor:String,role:String,expected:Vector2i,attempt:Dictionary) -> Image:
	# Same phase and 8 steps independently of timings. Verify the rendered
	# viewport, rather than accepting an empty/stale or wrongly sized readback.
	var detail:={"size":null,"expected":[expected.x,expected.y],"error":""}
	attempt.roles[role]=detail
	if expected==Vector2i.ZERO:
		detail.error="no measured baseline output"
		return null
	var required:Vector2i=Vector2i(640,360) if smoke else REQUIRED_SIZE
	var internal:=await probe_size()
	detail.internal_size=[internal.x,internal.y]
	if internal!=required or not quality_matches() or RenderingServer.get_current_rendering_method()!="mobile" or str(RenderingServer.get_current_rendering_driver_name()).to_lower()!="vulkan":
		detail.error="visual preflight: render target, quality, or Vulkan changed"
		return null
	reset_lanes()
	for i in (2 if smoke else 8):
		camera_step(screenshot_phase(factor))
		await RenderingServer.frame_post_draw
		if not abort_reason.is_empty():
			detail.error=abort_reason
			return null
	var texture:ViewportTexture=root_view.get_texture()
	if texture==null:
		detail.error="viewport texture unavailable"
		return null
	var output:Vector2i=Vector2i(texture.get_size())
	detail.texture_size=[output.x,output.y]
	var im:=texture.get_image()
	if im==null or im.is_empty():
		detail.error="empty GPU readback"
		return null
	detail.size=[im.get_width(),im.get_height()]
	var problem:=image_capture_issue(im,expected,internal)
	if output!=expected or not problem.is_empty():
		detail.error=problem if not problem.is_empty() else "output surface changed since timed runs"
		return null
	detail.size_source="output_texture" if im.get_size()==expected else "internal_render_target"
	im.convert(Image.FORMAT_RGB8)
	detail.format=im.get_format()
	return im

func image_capture_issue(im:Image,expected:Vector2i,internal:Vector2i=Vector2i.ZERO)->String:
	if im==null or im.is_empty():return "empty GPU readback"
	if im.get_size()!=expected and im.get_size()!=internal:return "readback dimensions differ from both measured output and measured internal render target"
	return ""

func visual_comparison(a:Image,b:Image,c:Image) -> Dictionary:
	if a==null or b==null or c==null or a.is_empty() or b.is_empty() or c.is_empty() or a.get_size()!=b.get_size() or a.get_size()!=c.get_size():
		return {"status":"unavailable"}
	var reference:=a.get_data()
	var ab_exact:=reference==b.get_data()
	var ac_exact:=reference==c.get_data()
	var d:={"status":("unstable_controls" if not ac_exact else ("exact" if ab_exact else "review_difference")),"candidate_exact":ab_exact,"restoration_exact":ac_exact}
	# Native, full-resolution unsigned 8-bit RGB comparisons BEFORE JPEG thumbnails.
	# Built-in mean includes constant alpha, so expose a direct named native statistic.
	if not ab_exact:
		var metrics:=a.compute_image_metrics(b,false)
		d.candidate_metrics=finite_metrics(metrics)
	if not ac_exact:d.control_metrics=finite_metrics(a.compute_image_metrics(c,false))
	return d

func finite_metrics(source:Dictionary) -> Dictionary:
	var clean:={}
	for key in source:
		var val:float=source[key]
		clean[key]=val if is_finite(val) else null
	return clean

func camera_step(phase:float):
	game.camera.global_transform=camera_pose(phase)
	game.original_street_049.skyline_lod.update(game.camera.global_position)
	if frame_sync: active_candidate.sync_frame(game.camera)
	for entry in clips:
		var animation:AnimationPlayer=entry[0]
		if animation.active:animation.advance(1.0/60.0)

func capture(group:String,role:String,factor:String,rep:int,affected:int):
	progress+=1
	say("Тест %d · %02d:%02d · %s · %s"%[progress,int(current_minute/60),current_minute%60,factor,role])
	var begin_interruptions:=interruptions
	var sample0:=Metrics.sample()
	if sample0.critical:
		abort_reason="Остановка до прогона: критический нагрев или нехватка памяти";return
	var n:=4 if smoke else SAMPLE_FRAMES
	var warm:=2 if smoke else WARM_FRAMES
	var vp_size:Vector2i=root_view.get_texture().get_size()
	var scale0:=root_view.scaling_3d_scale
	var internal:=await probe_size()
	var required:Vector2i=Vector2i(640,360) if smoke else REQUIRED_SIZE
	var size_verified:=internal==required and internal==expected_resolution and vp_size.x>0 and vp_size.y>0 and internal!=Vector2i.ZERO
	var driver:=str(RenderingServer.get_current_rendering_driver_name()).to_lower()
	if not size_verified or not quality_matches() or RenderingServer.get_current_rendering_method()!="mobile" or driver!="vulkan":
		abort_reason="Неверные условия: Extreme 100%, 4× MSAA, 60 FPS, Mobile, 3D=%s, вывод=%s (требуется %s)"%[internal,vp_size,required]
		return
	var r:Dictionary={"comparison":"extreme_deep_v2","kind":"quality_candidate" if factor==CANDIDATE else "DIAGNOSTIC_ABLATION_NOT_OPTIMIZATION","started_utc":Time.get_datetime_string_from_system(true),"start_ticks_ms":Time.get_ticks_msec(),"driver":driver,"actual_msaa":root_view.msaa_3d,"required_size":[required.x,required.y],"case":factor,"pair_id":group,"role":role,"factor":factor,"affected":affected,"repetition":rep,"order":progress,"valid":true,"condition_key":str([fixture_id,current_minute,game.district.weather,population.visible_ids,"center_park_loop_v1",n,warm]),"route":"center_park_loop_v1","renderer":RenderingServer.get_current_rendering_method(),"render_size":[internal.x,internal.y] if internal!=Vector2i.ZERO else null,"render_size_source":"RenderSceneBuffersRD.get_internal_size during preflight" if internal!=Vector2i.ZERO else "unavailable: no rendered RD probe result","resolution_verified":size_verified,"output_size":[vp_size.x,vp_size.y],"output_size_source":"root viewport output texture","scale":scale0,"profile":game.graphics_settings.mode,"adaptive":game.graphics_settings.values.adaptive,"fps_cap":Engine.max_fps,"settings":game.graphics_settings.values.duplicate(),"minute":current_minute,"weather":game.district.weather,"population":population.duplicate(true),"thermal_start":sample0.thermal_status,"memory_start":sample0,"frame_ms":[],"cpu_render_ms":[],"cpu_process_ms":[],"gpu_render_ms":[],"draws":[],"primitives":[],"shadow_primitives":[],"objects":[],"visible_draws":[],"visible_primitives":[],"shadow_draws":[],"gpu_memory_mib":[],"pss_mib":[],"rss_mib":[]}
	reset_lanes()
	label.hide()
	cancel_button.modulate.a=1.0 # cancel remains visible/interactive while sampling
	for i in warm:
		if not abort_reason.is_empty():break
		camera_step(float(i)/maxi(1,warm-1))
		await RenderingServer.frame_post_draw
	var t:=Time.get_ticks_usec()
	var pass_accounting:=RenderingServer.get_current_rendering_method() in ["mobile","forward_plus"]
	var rid:=root_view.get_viewport_rid()
	var critical_surface_change:=false
	for i in n:
		if not abort_reason.is_empty():break
		camera_step(float(i)/maxi(1,n-1))
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		r.frame_ms.append(float(now-t)/1000.0)
		t=now
		r.cpu_render_ms.append(Metrics.positive_or_null(RenderingServer.viewport_get_measured_render_time_cpu(rid)))
		r.gpu_render_ms.append(Metrics.positive_or_null(RenderingServer.viewport_get_measured_render_time_gpu(rid)))
		r.cpu_process_ms.append(Metrics.positive_or_null(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0))
		r.draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		r.primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		r.visible_draws.append(root_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		r.visible_primitives.append(root_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		r.shadow_draws.append(root_view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) if pass_accounting else null)
		r.shadow_primitives.append(root_view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) if pass_accounting else null)
		r.objects.append(root_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME))
		if Vector2i(root_view.get_texture().get_size())!=vp_size or not is_equal_approx(scale0,root_view.scaling_3d_scale):critical_surface_change=true
	var sample1:=Metrics.sample()
	r.end_ticks_ms=Time.get_ticks_msec()
	r.memory_end=sample1
	r.thermal_end=sample1.thermal_status
	for snap in [sample0,sample1]:
		r.pss_mib.append(float(snap.pss_bytes)/1048576.0 if snap.pss_bytes!=null else null)
		r.rss_mib.append(float(snap.rss_bytes)/1048576.0 if snap.rss_bytes!=null else null)
	var gpu_memory=Metrics.positive_or_null(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	r.gpu_memory_mib.append(float(gpu_memory)/1048576.0 if gpu_memory!=null else null)
	var hash_ok:bool=fixture_id==JSON.stringify(host.world.npc_047).sha256_text() and host.world.npc_047.agents.size()==176 and game.boulevard.crowd.visible_ids==population.visible_ids and game.boulevard.crowd.professional_visible==population.professional
	var frame_data_ok:bool=not r.visible_primitives.is_empty() and r.visible_primitives.max()>0 and r.visible_draws.max()>0 and r.frame_ms.size()==n
	r.resolution_verified=size_verified and not critical_surface_change
	r.valid=size_verified and quality_matches() and hash_ok and frame_data_ok and not critical_surface_change and interruptions==begin_interruptions and game.graphics_settings.values.adaptive==0
	r.state_verified=hash_ok
	r.reason="" if r.valid else "Смена поверхности/активности, изменение фикстуры или неготовая отрисовка."
	result.runs.append(r)
	if not r.valid and abort_reason.is_empty():abort_reason=r.reason
	if sample1.critical:abort_reason="Остановка: критический нагрев или нехватка памяти"

	label.show()

func reset_lanes():
	# Reset all mutable presentation lanes/seed/phase before each route. Population,
	# local lamp selection and model references remain fixed during the trial.
	var skyline=game.original_street_049.skyline_lod
	if skyline.active:
		skyline.last_camera=Vector3.INF
		for cell in skyline.cells.values():
			cell.is_far=false
			cell.near.show()
			cell.far.hide()
		skyline.indexed_size=-1
	for entry in clips:
		var a:AnimationPlayer=entry[0]
		var was_active:=a.active
		a.active=true
		a.play(entry[1],0.0)
		a.seek(entry[2],true)
		a.active=was_active
	# Fix the particle field independently of real frame rate. This diagnostic
	# measures render cost of the exact same rain distribution, not particle CPU.
	var rain:CPUParticles3D=game.district.rain
	if rain.emitting:
		rain.use_fixed_seed=true
		rain.seed=FIXTURE_SEED
		rain.restart(true)
		rain.request_particles_process(1.0,1.0/60.0)

func capture_motion(source_group:String):
	# Each role replays a continuous 32-frame camera move at deterministic poses.
	# Four real native readbacks per pass, never interpolated/re-encoded as video.
	# PNG I/O is outside measured windows; use bounded disk storage, not 12 full
	# resolution Images retained while measuring. Never read a stale PNG: paths
	# are recorded only on successful capture in this attempt.
	var expected:=Vector2i.ZERO
	for row in result.runs:
		if row.pair_id==source_group and row.role=="baseline":expected=Vector2i(row.output_size[0],row.output_size[1]);break
	var records:={}
	var indices:=[0,1,2,3] if smoke else [0,10,20,31]
	var sequence_length:int=indices[-1]+1
	var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(picture_dir))
	if err!=OK:return
	label.hide();cancel_button.modulate.a=0.0
	for role in ["baseline","variant","restored"]:
		if not abort_reason.is_empty():break
		if role=="variant":
			active_candidate=candidate_for(CANDIDATE)
			if active_candidate==null:break
			var diagnostic:Dictionary=active_candidate.prepare(game)
			if not diagnostic.get("ready",false) or not active_candidate.set_enabled(true):dispose_candidate();break
			frame_sync=active_candidate.has_method("sync_frame")
		var internal:=await probe_size()
		if internal!=(Vector2i(640,360) if smoke else REQUIRED_SIZE) or not quality_matches():break
		reset_lanes()
		for j in (2 if smoke else 8):
			camera_step(0.0);await RenderingServer.frame_post_draw
		for i in sequence_length:
			var phase:=0.5*float(i)/float(sequence_length-1) # sweep center to park, not closing the loop
			camera_step(phase)
			await RenderingServer.frame_post_draw
			if not abort_reason.is_empty():break
			var ix:=indices.find(i)
			if ix<0:continue
			var vp:=root_view.get_texture()
			if not vp or Vector2i(vp.get_size())!=expected:continue
			var im:=vp.get_image()
			if not image_capture_issue(im,expected,internal).is_empty():continue
			im.convert(Image.FORMAT_RGB8)
			var key:=source_group+"@motion"+str(ix)
			var path:=picture_dir.path_join(key.replace(":","-")+"-"+role+".png")
			if im.save_png(path)!=OK:continue
			if not records.has(key):records[key]={"index":i,"phase":phase,"roles":{},"details":{}}
			records[key].roles[role]=path
			records[key].details[role]={"size":[im.get_width(),im.get_height()],"texture_size":[expected.x,expected.y],"internal_size":[internal.x,internal.y],"size_source":"output_texture" if im.get_size()==expected else "internal_render_target","error":""}
			if role!="restored":local_pictures[key+" / "+role]=path
		if role=="variant":
			frame_sync=false
			if not active_candidate.set_enabled(false):abort_reason="Движение: не восстановлено исходное освещение."
			dispose_candidate()
	dispose_candidate()
	for ix in indices.size():
		var key:=source_group+"@motion"+str(ix)
		var rec:Dictionary=records.get(key,{"index":indices[ix],"phase":0.5*float(indices[ix])/float(sequence_length-1),"roles":{},"details":{}})
		var ims:={}
		for role in rec.roles:
			ims[role]=Image.load_from_file(rec.roles[role])
		var v:=visual_comparison(ims.get("baseline"),ims.get("variant"),ims.get("restored"))
		v.scope="Серия кадров реального движения камеры, не видео. Интервалы захвата не замер FPS."
		v.attempts=[{"attempt":1,"expected_output":[expected.x,expected.y],"roles":rec.details,"status":v.status}]
		v.view="moving_route";v.sequence_frame=rec.index;v.sequence_length=sequence_length;v.camera_phase=rec.phase
		v.camera_transform=str(camera_pose(rec.phase));v.factor=CANDIDATE;v.minute=current_minute
		v.width=ims.baseline.get_width() if ims.has("baseline") else null
		v.height=ims.baseline.get_height() if ims.has("baseline") else null
		v.frames={};v.lossless_local={}
		for role in ims:
			var im:Image=ims[role]
			var width:=mini(400,im.get_width())
			im.resize(width,maxi(1,roundi(float(width)*im.get_height()/im.get_width())),Image.INTERPOLATE_LANCZOS)
			v.frames[role]=Marshalls.raw_to_base64(im.save_jpg_to_buffer(0.77))
			if role!="restored":v.lossless_local[role]="available in app gallery"
		result.visuals[key]=v
	label.show();cancel_button.modulate.a=1.0
