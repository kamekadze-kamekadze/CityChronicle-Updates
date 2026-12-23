extends Node
## Isolated rendering fixture. Never installed as a production autoload.
const Metrics = preload("res://benchmark/android_metrics_483.gd")
const Flags = preload("res://original_graphics_flags_049.gd")
const Character = preload("res://character_visual.gd")
const OWNER := "004900490049004900490049004900490049004900490049"
const FIXTURE_SEED := 496735
const FACTORS := ["render_scale_60pct","sun_shadows","local_shadows","local_lights","msaa","visibility_distance","mesh_lod","architecture_lod_detail","vegetation","buildings","transport","npc_geometry","npc_animation_playback","normal_maps","roughness_maps","transparent_objects","window_emission","fog","glow","rain"]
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
var geometry: Array = []
var materials: Dictionary = {}
var clips: Array = []
var population := {}
var result := {"metadata":{}, "runs":[]}

func factor_order(rep: int) -> Array:
	var o := FACTORS.duplicate()
	if rep % 3 == 1: o.reverse()
	elif rep % 3 == 2:
		for i in range(o.size()/2): o.push_back(o.pop_front())
	return o

func camera_pose(phase:float) -> Transform3D:
	# Continuous loop center → park → center, indexed by measured frame, not wall time.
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

	run.call_deferred()

func _notification(what:int):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		interruptions+=1
		if sampling_started:abort_reason="Приложение потеряло фокус. Серия прервана."

func guard() -> bool:
	if OS.get_name()=="Android":
		if not OS.has_feature("city_graphics_diagnostic") or not Flags.active():return false
		if ProjectSettings.get_setting("application/config/custom_user_dir_name","")!="CityChronicleGraphicsDiagnostics" or not ProjectSettings.get_setting("application/config/use_custom_user_dir",false):return false
		if not Engine.has_singleton("AndroidRuntime"):return false
		var activity=Engine.get_singleton("AndroidRuntime").getActivity()
		return activity!=null and str(activity.getPackageName())=="org.citychronicle.firstday.graphicsdiagnostics"
	smoke = "--graphics-diag-smoke" in OS.get_cmdline_user_args()
	return smoke and Flags.active() and OS.get_environment("XDG_DATA_HOME").get_file()=="citychronicle-graphics-diagnostic" and DisplayServer.get_name()!="headless"

func say(message: String):
	label.text=message
	print("GRAPHICS_DIAG ",message)

func run():
	if not guard():
		say("Остановлено: это не изолированная диагностическая сборка.")
		return
	if FileAccess.file_exists("user://quarter.json"):
		say("В изолированной папке уже есть сохранение: оно не открыто и не изменено.")
		return
	var monitor=get_tree().root.get_node_or_null("PerformanceMonitor")
	if monitor:
		monitor.process_mode=Node.PROCESS_MODE_DISABLED
		if "_panel" in monitor and is_instance_valid(monitor._panel): monitor._panel.set_mode("hidden")
	DisplayServer.screen_set_keep_on(true)
	result.metadata={"version":"0.4.9.6","build_source":"f26bf72a1bbe7196fbb36dcb94c475a7cb58021f","engine":Engine.get_version_info().string,"platform":OS.get_name(),"device":OS.get_model_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"display_px":str(DisplayServer.screen_get_size()),"seed":FIXTURE_SEED,"started_utc":Time.get_datetime_string_from_system(true),"fixture":"Авторитетная игровая сцена, 176 реальных жителей. Замороженный снимок: логика Host, перемещения, ввод, UI, сетевые запросы и сохранения не измеряются. Фиксированный маршрут камеры и шаг воспроизведения активных скелетных клипов.","order":"baseline → variant → restored; прямой, обратный, со сдвигом; контроль дрейфа по соседним базам","mode":"desktop smoke" if smoke else "device","warm_frames":4 if smoke else WARM_FRAMES,"frames_per_run":8 if smoke else SAMPLE_FRAMES,"repetitions":1 if smoke else REPEATS,"vsync_mode":DisplayServer.window_get_vsync_mode(),"factor_ids":FACTORS,"frame_source":"monotonic frame_post_draw intervals (paced application frames, not Android SurfaceFlinger present timestamps)","timing_source":"Godot viewport render times, latest reported, not necessarily same frame. TIME_PROCESS is not total CPU frame time.","memory_source":"AndroidMetrics at trial boundaries, not peak during trial","size_source":"RD actual internal 3D target sampled before timing via transient CompositorEffect; unobservable on unsupported renderers"}
	if FileAccess.file_exists("res://build_identity.json"):
		var ident=JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json"))
		if ident is Dictionary:result.metadata.build_identity=ident
	result.metadata.package="org.citychronicle.firstday.graphicsdiagnostics" if OS.get_name()=="Android" else null
	result.metadata.method_limits="Замороженная логика и фиксированная проекция не доказывают наличие или отсутствие утечки, прогрева драйвера, рывков ввода или фризов в продолжительной живой игре. Н/д total CPU frame и SurfaceFlinger. Число активных эффектов не равно их стоимости."
	say("Подготовка города… Полная серия может занять 30–60 мин. Можно остановить с сохранением отчёта.")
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
		for minute in ([780] if smoke else [780,1320]):
			current_minute=minute
			for m in range(int(host.world.npc_047.minute)+5,minute+1,5):
				host.world.seconds=(m-480)/0.8
				host.living_city_step(m)
				if m%30==0:await get_tree().process_frame
			game.show_world(host.request({"key":OWNER,"npc_view_047":true}))
			game.ui.hide()
			fixture_id=JSON.stringify(host.world.npc_047).sha256_text()
			# Nominal presets, with adaptive off in every comparison. Isolate
			# scale and FPS cap by separate minimum run at extreme's settings.
			var profiles:Array=["extreme"] if smoke else ["minimum","minimum_matched","ultra","extreme","extreme","ultra","minimum_matched","minimum"]
			var endpoint_rep:=0
			for config in profiles:
				await configure(config)
				if not abort_reason.is_empty():break
				await capture("preset:"+config,"standalone","preset:"+config,endpoint_rep/4,1,[],false)
				endpoint_rep+=1
				if not abort_reason.is_empty():break
			if not abort_reason.is_empty():break
			if not smoke:await configure("extreme")
			if not abort_reason.is_empty():break
			for rep in (1 if smoke else REPEATS):
				for factor in (["sun_shadows"] if smoke else factor_order(rep)):
					var rows:=effects(factor)
					var group:="%d:%d:%s"%[minute,rep,factor]
					if rows.is_empty():
						result.runs.append({"role":"standalone","factor":factor,"case":factor,"pair_id":group,"affected":0,"valid":false,"reason":"В фиксированной сцене нет активной цели","repetition":rep,"frame_ms":[]})
						continue
					await capture(group,"baseline",factor,rep,rows.size(),rows,false)
					if not abort_reason.is_empty():break
					for row in rows:row[0].set(row[1],row[3])
					await capture(group,"variant",factor,rep,rows.size(),rows,true)
					for row in rows:row[0].set(row[1],row[2])
					for row in rows:
						if not equal_value(row[0].get(row[1]),row[2]):abort_reason="Не восстановлено исходное состояние: "+factor
					if not abort_reason.is_empty():break
					await capture(group,"restored",factor,rep,rows.size(),rows,false)
					if not abort_reason.is_empty():break
				if not abort_reason.is_empty():break
			if not abort_reason.is_empty():break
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
	DisplayServer.screen_set_keep_on(false)
	if smoke:get_tree().quit(0 if abort_reason.is_empty() and written.get("ok",false) else 3)

func configure(config:String):
	var preset: String="minimum" if config=="minimum_matched" else config
	var graphics=game.graphics_settings
	graphics.mode=preset
	graphics.values=graphics.PRESETS[preset].duplicate()
	graphics.values.adaptive=0
	if config=="minimum_matched":
		graphics.values.scale=100
		graphics.values.fps=60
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
	geometry=game.find_children("*","GeometryInstance3D",true,false)
	materials.clear()
	clips.clear()
	for n in geometry:
		if not n.is_visible_in_tree():continue
		for mat in active_materials(n):
			if mat is StandardMaterial3D:materials[mat.get_instance_id()]=mat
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

func active_materials(n) -> Array:
	if n.material_override:return [n.material_override]
	var mesh:Mesh
	if n is MeshInstance3D:mesh=n.mesh
	elif n is MultiMeshInstance3D and n.multimesh:mesh=n.multimesh.mesh
	var found:Array=[]
	if mesh:
		for i in mesh.get_surface_count():
			var mat=n.get_active_material(i) if n is MeshInstance3D else mesh.surface_get_material(i)
			if mat:found.append(mat)
	return found

func row(out:Array,object,property:String,value):
	if not is_instance_valid(object):return
	var before=object.get(property)
	if before!=value:out.append([object,property,before,value])

func hide_visible(rows:Array, nodes:Array):
	for node in nodes:
		if is_instance_valid(node) and node.is_visible_in_tree():row(rows,node,"visible",false)

func effects(key:String) -> Array:
	var rows:Array=[]
	var street=game.original_street_049
	var env:Environment=game.camera.environment
	match key:
		"sun_shadows","local_shadows","local_lights":
			for n in game.find_children("*","Light3D",true,false):
				if not n.is_visible_in_tree() or n.light_energy<=0:continue
				if n is DirectionalLight3D:
					if key=="sun_shadows":row(rows,n,"shadow_enabled",false)
				elif key=="local_shadows":row(rows,n,"shadow_enabled",false)
				elif key=="local_lights":row(rows,n,"visible",false)
		"render_scale_60pct":row(rows,root_view,"scaling_3d_scale",0.6)
		"msaa":row(rows,root_view,"msaa_3d",Viewport.MSAA_DISABLED)
		"visibility_distance":row(rows,game.camera,"far",98.0)
		"mesh_lod":row(rows,root_view,"mesh_lod_threshold",4.0)
		"architecture_lod_detail":
			for n in geometry:
				if n.visible and int(n.get_meta("lod_detail",0))>0:row(rows,n,"visible",false)
		"vegetation":
			hide_visible(rows,street.street_trees)
			for n in geometry:
				if n.is_visible_in_tree() and (n.has_meta("original_049_pine_lod") or n.has_meta("original_049_garden_asset")):row(rows,n,"visible",false)
		"buildings":
			var roots:Array=[street.house,street.cafe]
			roots.append_array(street.residential)
			roots.append_array(street.commercial_shops.values())
			roots.append_array(street.landscape_art.buildings)
			roots.append_array(game.find_children("Original483_Skyline","Node3D",true,false))
			hide_visible(rows,roots)
		"transport":
			for n in game.find_children("*","Node3D",true,false):
				if n.has_meta("original_483_vehicle"):hide_visible(rows,[n.get_meta("original_483_vehicle")])
		"npc_geometry":
			# Geometry only: do not remove an actor or its animation work.
			for cv in game.find_children("CharacterVisual","Node3D",true,false):
				if cv.get_script()==Character and cv.is_visible_in_tree() and cv.get_parent() not in game.people.values():
					hide_visible(rows,[cv])
		"npc_animation_playback":
			for entry in clips:row(rows,entry[0],"active",false)
		"normal_maps","roughness_maps":
			for mat in materials.values():
				if key=="normal_maps":row(rows,mat,"normal_enabled",false)
				else:row(rows,mat,"roughness_texture",null)
		"transparent_objects":
			for n in geometry:
				if not n.is_visible_in_tree():continue
				var blend:=false
				for mat in active_materials(n):
					blend=mat is StandardMaterial3D and mat.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA,BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
					if not blend:break
				if blend:row(rows,n,"visible",false)
		"window_emission":
			for mat in street.window_materials:row(rows,mat,"emission_enabled",false)
		"fog":row(rows,env,"fog_enabled",false)
		"glow":row(rows,env,"glow_enabled",false)
		"rain":
			if game.district.rain.emitting:row(rows,game.district.rain,"visible",false)
	return rows

func camera_step(phase:float):
	game.camera.global_transform=camera_pose(phase)
	game.original_street_049.skyline_lod.update(game.camera.global_position)
	for entry in clips:
		var animation:AnimationPlayer=entry[0]
		if animation.active:animation.advance(1.0/60.0)

func capture(group:String,role:String,factor:String,rep:int,affected:int,rows:Array,changed:bool):
	progress+=1
	say("Тест %d · %02d:%02d · %s · %s"%[progress,int(current_minute/60),current_minute%60,factor,role])
	var begin_interruptions:=interruptions
	var sample0:=Metrics.sample()
	if sample0.critical:
		abort_reason="Остановка до прогона: критический нагрев или нехватка памяти";return
	var n:=8 if smoke else SAMPLE_FRAMES
	var warm:=4 if smoke else WARM_FRAMES
	var vp_size:Vector2i=root_view.get_texture().get_size()
	var scale0:=root_view.scaling_3d_scale
	var internal:=await probe_size()
	var size_verified:=internal!=Vector2i.ZERO and (internal==expected_resolution or (changed and factor=="render_scale_60pct" and internal.x<expected_resolution.x and internal.y<expected_resolution.y))
	var r:Dictionary={"case":factor,"pair_id":group,"role":role,"factor":factor,"affected":affected,"repetition":rep,"order":progress,"valid":true,"condition_key":str([fixture_id,current_minute,game.district.weather,population.visible_ids,"center_park_loop_v1",n,warm]),"route":"center_park_loop_v1","renderer":RenderingServer.get_current_rendering_method(),"render_size":[internal.x,internal.y] if internal!=Vector2i.ZERO else null,"render_size_source":"RenderSceneBuffersRD.get_internal_size during preflight" if internal!=Vector2i.ZERO else "unavailable: no rendered RD probe result","resolution_verified":size_verified,"output_size":[vp_size.x,vp_size.y],"output_size_source":"root viewport output texture","scale":scale0,"profile":game.graphics_settings.mode,"adaptive":game.graphics_settings.values.adaptive,"fps_cap":Engine.max_fps,"settings":game.graphics_settings.values.duplicate(),"minute":current_minute,"weather":game.district.weather,"population":population.duplicate(true),"thermal_start":sample0.thermal_status,"memory_start":sample0,"frame_ms":[],"cpu_render_ms":[],"cpu_process_ms":[],"gpu_render_ms":[],"draws":[],"primitives":[],"shadow_primitives":[],"objects":[],"visible_draws":[],"visible_primitives":[],"shadow_draws":[],"gpu_memory_mib":[],"pss_mib":[],"rss_mib":[]}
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
	label.hide()
	for i in warm:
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
	label.show()
	var sample1:=Metrics.sample()
	r.memory_end=sample1
	r.thermal_end=sample1.thermal_status
	for snap in [sample0,sample1]:
		r.pss_mib.append(float(snap.pss_bytes)/1048576.0 if snap.pss_bytes!=null else null)
		r.rss_mib.append(float(snap.rss_bytes)/1048576.0 if snap.rss_bytes!=null else null)
	var gpu_memory=Metrics.positive_or_null(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	r.gpu_memory_mib.append(float(gpu_memory)/1048576.0 if gpu_memory!=null else null)
	var unchanged:=true
	for x in rows:
		if not equal_value(x[0].get(x[1]),(x[3] if changed else x[2])):unchanged=false
	var hash_ok:=fixture_id==JSON.stringify(host.world.npc_047).sha256_text()
	var frame_data_ok:bool=not r.visible_primitives.is_empty() and r.visible_primitives.max()>0 and r.visible_draws.max()>0 and r.frame_ms.size()==n
	r.resolution_verified=size_verified and not critical_surface_change
	r.valid=unchanged and hash_ok and frame_data_ok and not critical_surface_change and interruptions==begin_interruptions and game.graphics_settings.values.adaptive==0
	r.state_verified=hash_ok
	r.reason="" if r.valid else "Смена поверхности/активности, изменение фикстуры или неготовая отрисовка."
	result.runs.append(r)
	if not r.valid and abort_reason.is_empty():abort_reason=r.reason
	if sample1.critical:abort_reason="Остановка: критический нагрев или нехватка памяти"

func equal_value(a:Variant,b:Variant)->bool:
	if a is float and b is float:return is_equal_approx(a,b)
	return a==b
