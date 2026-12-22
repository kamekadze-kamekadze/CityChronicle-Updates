extends Node3D
const Telemetry = preload("res://perf/performance_monitor.gd")
const Bench = preload("res://benchmark/bench_run_481.gd")
const Inspection = preload("res://benchmark/inspection_482.gd")
const LabLight = preload("res://benchmark/lighting_482.gd")
const Profile = preload("res://benchmark/render_profiles_481.gd")
const Interface = preload("res://interface_theme.gd")
const Lighting = preload("res://visual_lighting_048.gd")
const ASSET_DIR := "res://benchmark/"
const TARGETS := ["street", "house", "cafe", "cafe_inner", "bus", "bus_inner", "taxi", "taxi_inner", "actor", "face", "apartment", "living", "kitchen", "bedroom", "bathroom"] + Inspection.IDS
const TITLES := ["Улица", "Жилой дом", "Кофейня", "В кафе", "Автобус", "Салон автобуса", "Такси", "Салон такси", "Персонаж", "Лицо", "Квартира", "Гостиная", "Кухня", "Спальня", "Ванная"] + Inspection.LABELS
const HOURS := [325, 450, 720, 965, 1095, 1350]
const TIME_NAMES := ["Рассвет", "Утро", "День", "Вечер", "Закат", "Ночь"]
const TEST_TARGETS := ["house", "cafe", "bus", "taxi", "actor", "apartment"]
const COMPLEX := ["street", "house", "cafe_inner", "bus", "taxi", "actor", "apartment", "living", "street", "street"]
const POS := {"house": Vector3(-10,0,-7), "cafe": Vector3(6,0,-7), "bus": Vector3(-5,0,5.0), "taxi": Vector3(4,0,7.8), "actor": Vector3(2,0,0.6), "apartment": Vector3(0,0,-58)}
const REPORT_PATH := "user://cc_graphics_lab_483_latest.json"
const GENERATIONS := [481, 482, 483]
const CURRENT_GENERATION := 483
var assets := {}
var originals := {}
var lights: Array[Light3D] = []
var extras: Array[Node3D] = []
var marked_details: Array[GeometryInstance3D] = []
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var backdrop: MeshInstance3D
var reflections: ReflectionProbe
var road_mat := StandardMaterial3D.new()
var road_texture := -1
var renderer := ""
var preset := 2
var quality := Profile.defaults(2)
var previous_view := {}
var selected_clock := 2
var interior_lamps := true
var scene_name := "street"
var input_points := {}
var photo_mode := false
var animation := true
var doors := false
var actor_move := "walk"
var orbit_azimuth := 0.5
var orbit_elevation := 0.22
var orbit_range := 18.0
var target := Vector3.ZERO
var view_axis := Vector3.ZERO
var animation_clock := 0.0
var lab_clock := 0.0
var frame_at := 0
var ui := CanvasLayer.new()
var ui_root := Control.new()
var bar := VBoxContainer.new()
var top := HFlowContainer.new()
var actions := HFlowContainer.new()
var panel := PanelContainer.new()
var panel_body := VBoxContainer.new()
var monitor := Label.new()
var note := Label.new()
var source_status := Label.new()
var pick_target := OptionButton.new()
var pick_preset := OptionButton.new()
var pick_time := OptionButton.new()
var pick_duration := OptionButton.new()
var pick_run := OptionButton.new()
var knobs := {}
var diag := {}
var device_metrics := {}
var recent := PackedFloat64Array()
var snapshots: Array[Dictionary] = []
var measured := PackedFloat64Array()
var run_started := -1.0
var run_seconds := 0.0
var run_stage := -1
var isolated_run := false
var last_measure_second := -1
var last_monitor := 0.0
var last_report := {}
var normalized_report := {}
var stages: Array = []
var run_initial := {}
var load_counts := {"house":1,"bus":1,"actor":1}
var sun_atlas := 0
var baseline_atlas := 4096
var base_azimuth := 0.0
var mode_flags := {}
var actor_full: Node3D
var actor_low: Node3D
var active_actor: Node3D
var capture_id := 0
var old_model: Node3D
var comparison_id := ""
var legacy_script: Script
var generation_picker := OptionButton.new()
var photo_controls := HFlowContainer.new()
var photo_rate := OptionButton.new()
var more := HFlowContainer.new()
var bottom_panel := VBoxContainer.new()
var last_device := -10.0
var photo_original_fov := 49.0
var capturing := false
var preview_switch_ms := 0.0
var comparison_generation := CURRENT_GENERATION
var elapsed_load_ms := {}
var is_limits := false
var stage_data := {}
var stage_results := {}
var previous_profile := 2
var previous_settings := {}
var was_timing := false
var render_id: RID
var probe_indoor := false
var probe_dark := false

func _ready():
	Telemetry.marker(&"benchmark")
	Telemetry.phase("loading",0.5)
	var loading_started := Telemetry.span_start()
	renderer = str(RenderingServer.get_current_rendering_method())
	diag = Bench.device()
	var vp := get_viewport()
	render_id = vp.get_viewport_rid()
	previous_view = {"scale":vp.scaling_3d_scale, "aa":vp.msaa_3d, "fps":Engine.max_fps}
	baseline_atlas = int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size",4096))
	add_child(camera)
	camera.current = true
	camera.fov = 49.0
	backdrop = Lighting.configure_exterior(environment,camera)
	environment.background_mode = Environment.BG_COLOR
	camera.environment = environment
	add_child(sun)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.085
	sun.shadow_normal_bias = 0.55
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_load_scene()
	Telemetry.span_end(&"resource_load",loading_started)
	_make_ui()
	_apply()
	set_target("street")
	var read := FileAccess.get_file_as_string(REPORT_PATH)
	if not read.is_empty():
		var prior = JSON.parse_string(read)
		if prior is Dictionary and prior.has("render"): last_report = prior
	frame_at = Time.get_ticks_usec()

func _exit_tree():
	if previous_view.is_empty(): return
	if was_timing and render_id.is_valid() and not is_instance_valid(Telemetry.active): RenderingServer.viewport_set_measure_render_time(render_id,false)
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = previous_view.scale
		vp.msaa_3d = previous_view.aa
	Engine.max_fps = previous_view.fps
	if sun_atlas != 0: RenderingServer.directional_shadow_atlas_set_size(baseline_atlas,true)
	if is_instance_valid(reflections) and reflections.get_parent() == null: reflections.free()

func _asset(script_name: String, method: String, id: String):
	var path := _generation_path(script_name)
	var since := Time.get_ticks_usec()
	if not ResourceLoader.exists(path): return
	var script = load(path)
	if script == null or not script.has_method(method): return
	var model = script.call(method)
	if not model is Node3D: return
	assets[id] = model
	model.name = "Exhibit_" + id
	add_child(model)
	model.position = POS.get(id,Vector3.ZERO)
	originals[id] = model.position
	_scan(model)
	elapsed_load_ms[id] = float(Time.get_ticks_usec() - since) / 1000.0

func _generation_path(kind: String, generation: int = CURRENT_GENERATION) -> String:
	for candidate in [483, 482, 481]:
		if candidate > generation: continue
		var path := ASSET_DIR + kind + "_%d.gd" % candidate
		if ResourceLoader.exists(path): return path
	return ""

func model_version() -> String:
	return "0.4.8.%d" % (comparison_generation % 10)

func _scan(node: Node):
	if node is Light3D: lights.append(node)
	if node is GeometryInstance3D and (node.has_meta("lod_detail") or "detail" in str(node.name).to_lower()):
		marked_details.append(node)
	for child in node.get_children(): _scan(child)

func _load_scene():
	_asset("architecture","build_house","house")
	_asset("architecture","build_cafe","cafe")
	_asset("architecture","build_apartment","apartment")
	_asset("architecture","build_street","setting")
	_asset("vehicles","build_bus","bus")
	_asset("vehicles","build_taxi","taxi")
	_asset("character","build","actor")
	mode_flags.vehicles = load(_generation_path("vehicles")) if assets.has("bus") else null
	mode_flags.actor = load(_generation_path("character")) if assets.has("actor") else null
	mode_flags.arch = load(_generation_path("architecture")) if assets.has("house") else null
	if mode_flags.actor != null:
		actor_full = assets.actor
		actor_low = mode_flags.actor.build(false)
		add_child(actor_low)
		actor_low.position = POS.actor
		active_actor = actor_full
	_ground()
	# A single bounded capture volume, not a real-time probe on each car.
	if DisplayServer.get_name() != "headless":
		reflections = ReflectionProbe.new()
		reflections.name = "StreetReflection"
		reflections.update_mode = ReflectionProbe.UPDATE_ONCE
		reflections.size = Vector3(35,13,21)
		reflections.position = Vector3(0,2.2,5.5)
		reflections.max_distance = 34
		reflections.intensity = 0.78
		reflections.enable_shadows = false
		reflections.hide()
		add_child(reflections)

func _mesh(dimensions: Vector3, where: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.material_override = mat
	add_child(node)
	node.position = where
	return node

func _ground():
	road_mat.resource_name = "Матовый асфальт"
	road_mat.albedo_color = Color("e0e1e3")
	road_mat.roughness = 0.93
	road_mat.uv1_triplanar = true
	road_mat.uv1_world_triplanar = true
	road_mat.uv1_scale = Vector3(0.28,0.28,0.28)
	road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if assets.has("setting"):
		var land := StandardMaterial3D.new()
		land.albedo_color = Color("717b62")
		land.roughness = 1.0
		var base := _mesh(Vector3(160,0.12,145),Vector3(0,-0.27,-15),land)
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for child in assets.setting.find_children("*asphalt*", "MeshInstance3D", true, false):
			child.material_override = road_mat
		return
	_mesh(Vector3(88,0.11,8.0), Vector3(0,-0.065,6.55), road_mat)
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color("6f7863")
	ground.roughness = 1.0
	_mesh(Vector3(100,0.15,37),Vector3(0,-0.15,-1.5),ground)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("e0d9ca")
	paint.roughness = 0.9
	for i in range(-7,8):
		_mesh(Vector3(2.7,0.012,0.095),Vector3(i*5.5,0.012,6.54),paint)
	for i in range(10):
		_mesh(Vector3(0.28,0.012,2.25),Vector3(-0.9+i*0.57,0.013,3.88),paint)

func _make_ui():
	add_child(ui)
	ui.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = Interface.build()
	ui_root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 10; bar.offset_right = -10; bar.offset_top = 8
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(top)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button(top,"← Выход" if OS.has_feature("benchmark_standalone") else "← В игру",_exit_lab)
	_select(top,pick_target,TITLES,0,func(i): if not is_benchmark_running(): set_target(TARGETS[i]))
	_select(top,pick_preset,Profile.LABELS,preset,_preset_selected)
	_select(top,pick_time,TIME_NAMES,selected_clock,func(i): if not is_benchmark_running(): _time(i))
	_button(top,"Графика",func(): panel.visible = not panel.visible)
	_select(top,generation_picker,["0.4.8.1", "0.4.8.2", "0.4.8.3"],2,
		func(i): if not select_generation(GENERATIONS[i]): generation_picker.select(GENERATIONS.find(comparison_generation)))
	generation_picker.tooltip_text = "Сравнение на одной камере, с тем же светом и профилем"
	_button(top,"Фото",_photo)
	_button(top,"Ещё",func(): more.visible = not more.visible)
	bar.add_child(more)
	more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more.hide()
	_button(more,"Свет",func(): if not is_benchmark_running(): interior_lamps = not interior_lamps; _lights())
	_button(more,"Двери",func(): if not is_benchmark_running(): doors = not doors)
	_button(more,"Движение",func(): if not is_benchmark_running(): animation = not animation)
	_button(more,"Поза",_cycle_actor_motion)
	_button(more,"Тесты",func(): actions.visible = not actions.visible)
	_button(more,"Метрики",_toggle_monitor)
	if is_instance_valid(Telemetry.active):
		_button(more,"FPS и замеры",func():
			input_points.clear()
			Telemetry.active.open_settings())
	_button(more,"Данные телефона",_show_device)
	_button(more,"HTML-отчёт",_open_report_panel)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color",Color("e5dfcb"))
	bar.add_child(note)
	note.hide()
	var notice_timer := Timer.new()
	notice_timer.one_shot = true
	notice_timer.wait_time = 3.8
	add_child(notice_timer)
	note.draw.connect(func(): if not note.text.is_empty(): notice_timer.start())
	notice_timer.timeout.connect(func(): note.text = ""; note.hide())
	ui_root.add_child(bottom_panel)
	bottom_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_panel.offset_left = 10; bottom_panel.offset_right = -10; bottom_panel.offset_bottom = -7
	bottom_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var meter := PanelContainer.new()
	meter.add_theme_stylebox_override("panel",Interface.card(Color("172733e8"),8,5))
	meter.set_meta("diagnostics_card",true)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_panel.add_child(meter)
	meter.add_child(monitor)
	meter.hide()
	monitor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	monitor.add_theme_font_size_override("font_size",14)
	bottom_panel.add_child(actions)
	actions.hide()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_select(actions,pick_run,["Все сцены","Выбранный объект"],0,func(_i): pass)
	_select(actions,pick_duration,["1 мин","5 мин","15 мин","30 мин"],0,func(_i): pass)
	_button(actions,"Пуск",func(): start_benchmark(pick_run.selected == 0,Bench.DURATIONS[pick_duration.selected]))
	_button(actions,"Стоп",stop_benchmark)
	_button(actions,"Максимальный потенциал GPU",func(): _confirm_load(_start_limit))
	ui_root.add_child(photo_controls)
	photo_controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	photo_controls.offset_left = 8; photo_controls.offset_right = -8; photo_controls.offset_bottom = -6
	photo_controls.grow_vertical = Control.GROW_DIRECTION_BEGIN
	photo_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_controls.hide()
	_button(photo_controls,"← Из фото",_photo)
	_button(photo_controls,"Снять кадр",func(): _screenshot(true))
	_select(photo_controls,photo_rate,TIME_NAMES,selected_clock,_time)
	_button(photo_controls,"Уже",func(): _photo_fov(-6.0))
	_button(photo_controls,"Шире",func(): _photo_fov(6.0))
	ui_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -264; panel.offset_right = 264
	panel.offset_top = -140; panel.offset_bottom = 140
	panel.add_theme_stylebox_override("panel",Interface.card(Color("1b2b37fa"),14,12))
	panel.hide()
	panel.add_child(panel_body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 160
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for i in range(Profile.NAMES.size()):
		var key: String = Profile.NAMES[i]
		if not Profile.allowed(key,renderer): continue
		var label := Label.new()
		label.text = Profile.TITLES[i]
		grid.add_child(label)
		var picker := OptionButton.new()
		grid.add_child(picker)
		var vals: Array = Profile.OPTIONS[i].duplicate()
		if key == "cap":
			vals = vals.filter(func(cap): return cap <= 60 or (diag.refresh_hz != null and cap <= diag.refresh_hz + 0.5))
		for value in vals: picker.add_item(Profile.label(key,value),value)
		picker.item_selected.connect(func(idx):
			if is_benchmark_running(): return
			var value := picker.get_item_id(idx)
			if key == "textures" and value == 4096:
				if not _headroom(): _sync_knobs(); return
				_confirm_load(func(): _set_value(key,value)); _sync_knobs(); return
			_set_value(key,value))
		knobs[key] = picker
	var load_row := HFlowContainer.new()
	panel_body.add_child(load_row)
	for category in ["house","bus","actor"]:
		var label := Label.new()
		label.text = {"house":"Здания","bus":"Авто","actor":"Люди"}[category]
		load_row.add_child(label)
		var chooser := OptionButton.new()
		load_row.add_child(chooser)
		var numbers := [1,5,10,25,50] if category == "actor" else [1,5,10,20]
		for amount in numbers: chooser.add_item(str(amount),amount)
		chooser.item_selected.connect(func(idx):
			if is_benchmark_running(): return
			var n := chooser.get_item_id(idx)
			if n > 1:
				_confirm_load(func(): _set_load(category,n))
			else: _set_load(category,1))
	_button(panel_body,"Сброс и безопасный режим",_safe)
	_button(panel_body,"Закрыть",func(): panel.hide())
	source_status.text = "Снимки сохраняются в данных приложения; JSON можно скопировать."
	panel_body.add_child(source_status)

func _button(parent: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 44
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func _select(parent: Control, picker: OptionButton, items: Array, initial: int, action: Callable):
	for label in items: picker.add_item(label)
	picker.select(initial)
	picker.custom_minimum_size.y = 44
	parent.add_child(picker)
	picker.item_selected.connect(action)

func _exit_lab():
	if is_benchmark_running(): stop_benchmark()
	if OS.has_feature("benchmark_standalone"):
		get_tree().quit()
	else:
		get_tree().change_scene_to_file("res://main.tscn")

func _preset_selected(idx: int):
	if is_benchmark_running(): pick_preset.select(preset); return
	if idx == 5:
		pick_preset.select(preset)
		if not _headroom(): return
		_confirm_load(func(): _set_preset(idx))
	else:
		_set_preset(idx)

func _set_preset(idx: int):
	preset = clampi(idx,0,5)
	quality = Profile.defaults(preset)
	pick_preset.select(preset)
	_apply()

func _headroom() -> bool:
	if device_metrics.get("critical",false):
		note.text = "Телефон сообщает о перегреве или нехватке памяти."
		return false
	var available: int = int(device_metrics.get("available_memory_bytes", 0)) if device_metrics.get("available_memory_bytes") != null else 0
	if available == 0 and OS.get_name() != "Android":
		available = int(OS.get_memory_info().get("available",0))
	if available > 0 and available < 192*1024*1024:
		note.text = "Недостаточно свободной памяти для повышенной нагрузки."
		return false
	return true

func _confirm_load(action: Callable):
	var dialog := ConfirmationDialog.new()
	dialog.title = "Повышенная нагрузка"
	dialog.dialog_text = "Режим может нагреть смартфон. «Стоп» останавливает тест; «Сброс» возвращает средний режим."
	dialog.ok_button_text = "Применить"
	dialog.cancel_button_text = "Отмена"
	ui_root.add_child(dialog)
	dialog.confirmed.connect(action)
	dialog.visibility_changed.connect(func(): if not dialog.visible: dialog.queue_free())
	dialog.popup_centered(Vector2i(420,155))

func _set_value(key: String, value: int):
	quality[key] = value
	_apply()

func _safe():
	stop_benchmark()
	_use_legacy(false)
	for key in load_counts: load_counts[key] = 1
	_clear_extras()
	_set_preset(2)
	_time(2)
	set_target("street")
	note.text = "Безопасный профиль восстановлен."

func _set_load(category: String, number: int):
	stop_benchmark()
	if number > 1 and not _headroom(): return
	load_counts[category] = number
	_rebuild_extras()
	set_target("street")
	note.text = "Нагрузка: %s зданий · %s авто · %s человек" % [load_counts.house,load_counts.bus,load_counts.actor]

func _clear_extras():
	for node in extras:
		node.hide()
		node.queue_free()
	extras.clear()

func _rebuild_extras():
	_clear_extras()
	for category in load_counts:
		if not assets.has(category): continue
		for i in range(2 if category in ["house","bus"] else 1,load_counts[category]):
			var template: Node3D = assets[category]
			if category == "house" and i % 2 == 1 and assets.has("cafe"): template = assets.cafe
			if category == "bus" and i % 2 == 1 and assets.has("taxi"): template = assets.taxi
			var clone: Node3D = mode_flags.actor.build(int(quality.detail) >= 2) if category == "actor" and mode_flags.actor != null else template.duplicate(0)
			if clone == null: continue
			add_child(clone)
			clone.visible = true
			extras.append(clone)
			match category:
				"house": clone.position = Vector3((i % 7 - 3)*12,0,-19 - (i / 7)*10)
				"bus": clone.position = Vector3((i % 8 - 4)*9,0, 10 + i / 8 * 3.8)
				"actor": clone.position = Vector3((i % 17 - 8)*1.5,0, 0.8 - i / 17 * 1.5)

func _sync_knobs():
	for key in knobs:
		var picker: OptionButton = knobs[key]
		picker.select(picker.get_item_index(quality[key]))

func _apply():
	var vp := get_viewport()
	vp.scaling_3d_scale = float(quality.scale)/100.0
	vp.msaa_3d = quality.aa
	Engine.max_fps = quality.cap
	camera.far = quality.far
	sun.directional_shadow_max_distance = quality.shadow_distance
	sun.shadow_enabled = int(quality.lights) > 0
	var size: int = quality.shadow_map
	if sun_atlas != size and DisplayServer.get_name() != "headless":
		RenderingServer.directional_shadow_atlas_set_size(size,true)
		sun_atlas = size
	environment.ssao_enabled = quality.ao > 0 and renderer in ["gl_compatibility","forward_plus"]
	environment.ssao_radius = 0.7
	environment.ssao_intensity = 0.65
	environment.glow_enabled = quality.post > 0 and DisplayServer.get_name() != "headless"
	environment.glow_intensity = 0.45
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.03
	if is_instance_valid(reflections):
		# Reuse the same scene instance. Removing a probe during an in-flight
		# capture causes a missing renderer scenario on rapid profile switches.
		reflections.visible = quality.reflection > 0
	var tex: int = quality.textures
	if mode_flags.arch != null:
		for key in ["house","cafe","apartment","setting"]:
			if assets.has(key): mode_flags.arch.set_material_quality(assets[key], mini(4,maxi(0,preset - 1)), tex)
	if active_actor != null:
		active_actor = actor_low if quality.detail == 0 else actor_full
		actor_full.visible = active_actor == actor_full
		actor_low.visible = active_actor == actor_low
	var want_normal: bool = quality.detail > 0
	if road_texture != tex or road_mat.normal_enabled != want_normal:
		var color_path := ASSET_DIR + "ground/color_%d.jpg" % tex
		var norm_path := ASSET_DIR + "ground/normal_%d.jpg" % mini(tex,2048)
		road_mat.albedo_texture = load(color_path) if ResourceLoader.exists(color_path) else null
		road_mat.normal_enabled = want_normal and ResourceLoader.exists(norm_path)
		road_mat.normal_texture = load(norm_path) if road_mat.normal_enabled else null
		road_mat.normal_scale = 0.37
		road_texture = tex
	for obj in marked_details:
		if is_instance_valid(obj): obj.visible = quality.detail >= int(obj.get_meta("lod_detail",1))
	_visibility()
	_refresh_legacy(true)
	_time(selected_clock)
	_sync_knobs()

func _time(idx: int):
	selected_clock = clampi(idx,0,HOURS.size()-1)
	pick_time.select(selected_clock)
	photo_rate.select(selected_clock)
	var state := Lighting.sample(HOURS[selected_clock],0.23)
	Lighting.exterior(sun,environment,backdrop,state,{"lighting":1,"atmosphere":1 if preset < 3 else 2})
	var inside := _in_apartment() or scene_name == "cafe_inner"
	environment.fog_enabled = not inside and quality.detail > 0
	environment.fog_density *= 0.52
	backdrop.visible = not inside and quality.detail > 0
	if inside:
		environment.background_color = Color("222631")
		environment.ambient_light_energy = 0.19 + 0.46 * (1.0 - state.night)
		environment.ambient_light_color = Color("aebbd3").lerp(Color("e2eaf0"), 1.0 - state.night)
		sun.light_energy = state.direct * 0.50
		sun.visible = sun.light_energy > 0.01
	LabLight.room(environment,sun,state,inside,interior_lamps)
	if is_instance_valid(reflections) and quality.reflection > 0:
		var indoor := _in_apartment()
		var dark: bool = state.night > 0.65
		reflections.intensity = 0.50 if dark else 0.72
		if indoor != probe_indoor or dark != probe_dark:
			reflections.position = Vector3(0,1.7,-58.0) if indoor else Vector3(0,2.2,5.5)
			reflections.size = Vector3(13,5,10) if indoor else Vector3(35,13,21)
			probe_indoor = indoor
			probe_dark = dark
	if mode_flags.arch != null:
		if assets.has("house"): mode_flags.arch.tint_windows(assets.house,state.night)
		if assets.has("cafe"): mode_flags.arch.tint_windows(assets.cafe,state.night)
	_refresh_legacy(false)
	_lights()

func _in_apartment() -> bool:
	return _target_asset(scene_name) == "apartment"

func _lights():
	var night: bool = HOURS[selected_clock] > 1100 or HOURS[selected_clock] < 380
	var chosen := 0
	var shadow_budget := 1 if quality.detail >= 2 and _in_apartment() else (1 if preset==5 and night else 0)
	if mode_flags.arch != null and assets.has("apartment"):
		var day: float = 1.0 - Lighting.sample(HOURS[selected_clock],0.23).night
		mode_flags.arch.set_lighting(assets.apartment,_in_apartment() and interior_lamps, day if _in_apartment() else 0.0)
	for light in LabLight.fixture_order(lights,target):
		if not is_instance_valid(light): continue
		var support := light.get_parent() as Node3D
		if support != null and not support.is_visible_in_tree(): continue
		var inside := light.global_position.z < -38
		var in_cafe: bool = light.is_in_group("benchmark_cafe_light") or assets.has("cafe") and assets.cafe.is_ancestor_of(light)
		if "Window" in str(light.name) or LabLight.is_vehicle(light):
			continue
		var live: bool = ((inside and _in_apartment() and interior_lamps) or (not inside and not _in_apartment() and (night or (in_cafe and scene_name == "cafe_inner")))) and chosen < int(quality.lights)
		light.visible = live
		if live:
			chosen += 1
			light.shadow_enabled = chosen <= shadow_budget

func _target_asset(name: String) -> String:
	if Inspection.CAMERAS.has(name): return Inspection.CAMERAS[name][0]
	if name == "face": return "actor"
	if name in ["living","kitchen","bedroom","bathroom"]: return "apartment"
	return name.get_slice("_",0)

func _has_target(name: String) -> bool:
	return name == "street" or assets.has(_target_asset(name))

func _visibility():
	var only := _target_asset(scene_name) if isolated_run and scene_name != "street" else ""
	for id in assets:
		assets[id].visible = (only.is_empty() or id == only) and (_in_apartment() == (id == "apartment")) and not (is_instance_valid(old_model) and id == comparison_id)
	for x in extras: x.visible = scene_name == "street" and only.is_empty()
	if scene_name == "street" and (load_counts.house > 1 or load_counts.bus > 1 or load_counts.actor > 1):
		if assets.has("cafe") and load_counts.house == 1: assets.cafe.hide()
		if assets.has("taxi") and load_counts.bus == 1: assets.taxi.hide()
	if active_actor != null:
		actor_full.visible = active_actor == actor_full and comparison_id != "actor" and not _in_apartment() and (only.is_empty() or only=="actor")
		actor_low.visible = active_actor == actor_low and comparison_id != "actor" and not _in_apartment() and (only.is_empty() or only=="actor")

func set_target(name: String) -> bool:
	if not TARGETS.has(name) or not _has_target(name): return false
	var since := Time.get_ticks_usec()
	var cafe_changed := (name == "cafe_inner") != (scene_name == "cafe_inner")
	if is_instance_valid(old_model) and _target_asset(name) != comparison_id: _drop_legacy()
	scene_name = name
	pick_target.select(TARGETS.find(name))
	for key in assets:
		assets[key].position = originals[key]
	_visibility()
	if cafe_changed and mode_flags.arch != null and assets.has("cafe"):
		mode_flags.arch.set_cafe_cutaway(assets.cafe,name=="cafe_inner")
		if name == "cafe_inner":
			for node in assets.cafe.get_children():
				if str(node.name).begins_with("Roof") and node is Node3D: node.show()
	if active_actor != null:
		active_actor.position = POS.actor
		active_actor.rotation.y = 0.0
	if assets.has("bus"): assets.bus.rotation.y = 0.0
	if assets.has("taxi"): assets.taxi.rotation.y = 0.0
	target = Vector3(-0.7,3.4,0)
	view_axis = Vector3(10,9.2,26.5)
	match name:
		"house":
			target = POS.house + Vector3(0,6.4,0); view_axis = Vector3(12,5.5,19)
		"cafe":
			target = POS.cafe + Vector3(0,1.8,0.8); view_axis = Vector3(8,3,13)
		"cafe_inner":
			target = POS.cafe + Vector3(-0.64,1.36,-1.68); view_axis = Vector3(0.14,0.26,3.88)
		"bus":
			target = POS.bus + Vector3(0,1.45,0); view_axis = Vector3(8,3.8,10.5)
		"bus_inner":
			target = POS.bus + Vector3(-0.12,1.6,4.58); view_axis = Vector3(0.27,0.29,-7.87)
		"taxi":
			target = POS.taxi + Vector3(0,0.76,0); view_axis = Vector3(-4.2,2.0,3.0)
		"taxi_inner":
			target = POS.taxi + Vector3(-0.19,0.94,1.02); view_axis = Vector3(-0.215,0.258,-0.733)
		"actor":
			target = POS.actor + Vector3(0,0.95,0); view_axis = Vector3(0.36,0.22,3.2)
		"face":
			target = POS.actor + Vector3(0,1.61,0.028); view_axis = Vector3(0.045,0.03,0.52)
		"apartment":
			target = POS.apartment + Vector3(0,0.85,0); view_axis = Vector3(8,13,11)
		"living":
			target = POS.apartment + Vector3(-3.45,0.82,1.6); view_axis = Vector3(1.8,2.5,3.8)
		"kitchen":
			target = POS.apartment + Vector3(0.55,1,-2.05); view_axis = Vector3(0.7,1.7,3.8)
		"bedroom":
			target = POS.apartment + Vector3(-4.25,0.92,-2.65); view_axis = Vector3(1.6,2.3,3.6)
		"bathroom":
			target = POS.apartment + Vector3(4.35,0.89,-2.75); view_axis = Vector3(0.5,1.6,3.1)
	if Inspection.CAMERAS.has(name):
		var pose: Array = Inspection.CAMERAS[name]
		target = POS[pose[0]] + pose[1]
		view_axis = pose[2]
	orbit_range = view_axis.length()
	orbit_azimuth = atan2(view_axis.x,view_axis.z)
	orbit_elevation = asin(view_axis.normalized().y)
	if mode_flags.arch != null and assets.has("apartment") and mode_flags.arch.has_method("set_apartment_view"):
		mode_flags.arch.set_apartment_view(assets.apartment,name == "apartment_eye")
	_time(selected_clock)
	_place_camera()
	preview_switch_ms = float(Time.get_ticks_usec() - since) / 1000.0
	return true

func _place_camera():
	var c := cos(orbit_elevation)
	var direction := Vector3(sin(orbit_azimuth)*c,sin(orbit_elevation),cos(orbit_azimuth)*c)
	camera.position = target + direction * orbit_range
	camera.look_at(target, Vector3.UP)

func _nudge(motion: Vector2):
	orbit_azimuth -= motion.x * 0.008
	orbit_elevation = clampf(orbit_elevation + motion.y * 0.006,-0.29,1.48)
	_place_camera()

func _zoom(ratio: float):
	orbit_range = clampf(orbit_range * ratio,0.32,52)
	_place_camera()

func _unhandled_input(event: InputEvent):
	if is_instance_valid(Telemetry.active) and Telemetry.active.settings_open():
		if event.is_action_pressed("ui_cancel"): Telemetry.active.close_settings()
		return
	if event.is_action_pressed("ui_cancel"):
		if photo_mode: _photo()
		elif panel.visible: panel.hide()
		elif is_benchmark_running(): stop_benchmark()
		else: _exit_lab()
		get_viewport().set_input_as_handled()
		return
	if is_benchmark_running(): return
	if event is InputEventScreenTouch:
		if event.pressed:
			input_points[event.index] = event.position
		else: input_points.erase(event.index)
	elif event is InputEventScreenDrag and input_points.has(event.index):
		var last: Vector2 = input_points[event.index]
		input_points[event.index] = event.position
		if input_points.size() == 1: _nudge(event.relative)
		elif input_points.size() == 2:
			var ids := input_points.keys()
			var other: Vector2 = input_points[ids[1] if ids[0] == event.index else ids[0]]
			var old := last.distance_to(other)
			var fresh: float = event.position.distance_to(other)
			if old > 12.0 and fresh > 12.0: _zoom(old / fresh)
			var right := camera.basis.x
			var parallel := Vector3(camera.basis.z.x,0,camera.basis.z.z).normalized()
			target += (-right*event.relative.x + parallel*event.relative.y)*orbit_range*0.0007
			_place_camera()
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT: _nudge(event.relative)
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			target -= camera.basis.x * event.relative.x * orbit_range*0.0017
			target += camera.basis.y * event.relative.y * orbit_range*0.0017
			_place_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(0.88)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.14)

func _cycle_actor_motion():
	if is_benchmark_running(): return
	var modes := ["idle","walk","run","turn","sit"]
	actor_move = modes[(modes.find(actor_move) + 1) % modes.size()]
	note.text = "Анимация: " + {"idle":"ожидание","walk":"ходьба","run":"бег","turn":"поворот","sit":"сидение"}[actor_move]

func _photo():
	if is_benchmark_running() or capturing: return
	photo_mode = not photo_mode
	if is_instance_valid(Telemetry.active): Telemetry.active.set_photo_suppressed(photo_mode)
	if photo_mode:
		photo_original_fov = camera.fov
		panel.hide()
	else:
		camera.fov = photo_original_fov
	input_points.clear()
	bar.visible = not photo_mode
	bottom_panel.visible = not photo_mode
	photo_controls.visible = photo_mode
	_set_render_timing()

func _photo_fov(delta: float):
	if photo_mode: camera.fov = clampf(camera.fov + delta, 22.0, 80.0)

func _screenshot(_preserve_photo: bool):
	if DisplayServer.get_name() == "headless" or is_benchmark_running() or capturing: return
	capturing = true
	if is_instance_valid(Telemetry.active): Telemetry.active.set_photo_suppressed(true)
	ui.hide()
	await RenderingServer.frame_post_draw
	if not is_inside_tree(): return
	DirAccess.make_dir_recursive_absolute("user://benchmark_photos")
	capture_id += 1
	var path := "user://benchmark_photos/%s-%s-%d-%d.png" % [scene_name,renderer,Time.get_ticks_msec(),capture_id]
	var picture := get_viewport().get_texture().get_image()
	var okay := picture != null and picture.save_png(path) == OK
	ui.show()
	capturing = false
	if is_instance_valid(Telemetry.active): Telemetry.active.set_photo_suppressed(photo_mode)
	if photo_mode:
		photo_controls.get_child(1).text = "Сохранено" if okay else "Ошибка записи"
		await get_tree().create_timer(2.0).timeout
		if is_instance_valid(photo_controls): photo_controls.get_child(1).text = "Снять кадр"
	else:
		note.text = "Кадр сохранён: " + path.get_file() if okay else "Не удалось сохранить кадр."

func _toggle_monitor():
	var card := monitor.get_parent() as Control
	card.visible = not card.visible
	_set_render_timing()
	if card.visible: _poll_android()

func _set_render_timing():
	if is_instance_valid(Telemetry.active): return # single source owns viewport timing
	var supported := OS.get_name() == "Android" and renderer in ["mobile", "forward_plus"]
	var desired: bool = supported and (monitor.is_visible_in_tree() or is_benchmark_running())
	if was_timing == desired or not render_id.is_valid(): return
	RenderingServer.viewport_set_measure_render_time(render_id, desired)
	was_timing = desired

func _poll_android():
	var metrics = load(_generation_path("android_metrics"))
	last_device = lab_clock
	var previous := device_metrics
	device_metrics = Telemetry.cached_memory() if is_instance_valid(Telemetry.active) else metrics.sample()
	if metrics.has_method("process_cpu_one_core_pct"):
		device_metrics.cpu_pct_one_core = metrics.process_cpu_one_core_pct(previous,device_metrics)
	diag["process_cpu_pct_one_core"] = device_metrics.get("cpu_pct_one_core")
	diag["gpu_utilization_pct"] = device_metrics.get("gpu_utilization_pct")
	diag["temperature_c"] = device_metrics.get("temperature_c")
	if device_metrics.get("vulkan_supported") != null and diag.driver != "vulkan":
		diag.vulkan = "поддерживается" if device_metrics.vulkan_supported else "не заявлен устройством"
	if device_metrics.get("total_memory_bytes") != null: diag.physical_memory_bytes = device_metrics.total_memory_bytes
	diag.thermal = device_metrics.get("thermal_status")
	diag["pss_bytes"] = device_metrics.get("pss_bytes")
	diag["pss_source"] = device_metrics.get("pss_source")
	diag["rss_bytes"] = device_metrics.get("rss_bytes")
	diag["memory_available_bytes"] = device_metrics.get("available_memory_bytes")
	diag["memory_source"] = device_metrics.get("memory_source")
	diag["current_fps_cap"] = Engine.max_fps
	diag["vsync"] = DisplayServer.window_get_vsync_mode()
	diag["gpu_memory_source"] = "Учёт ресурсов RenderingServer; не свободная и не выделенная VRAM"
	diag["static_memory_source"] = "Учёт аллокатора Godot; недоступен на части release-сборок"
	diag["frame_timer_source"] = "Таймеры рендера Viewport; не полное время CPU/GPU всего процесса" if was_timing or is_instance_valid(Telemetry.active) else null

func _show_device():
	_poll_android()
	var readable := []
	for key in diag: readable.append("%s: %s" % [key, "н/д" if diag[key] == null or diag[key] == "" else str(diag[key])])
	var dialog := AcceptDialog.new()
	dialog.title = "Устройство и рендерер"
	dialog.dialog_text = "\n".join(readable)
	ui_root.add_child(dialog)
	dialog.visibility_changed.connect(func(): if not dialog.visible: dialog.queue_free())
	dialog.popup_centered(Vector2i(430,330))

func _open_report_panel():
	if is_instance_valid(Telemetry.active):
		input_points.clear()
		Telemetry.active.open_settings()
	else:
		note.text = "Глобальный мониторинг недоступен."

func _normalized_benchmark_stats(data: Dictionary) -> Dictionary:
	return {"samples":data.get("samples"),"mean_fps":data.get("fps"),"low_1":data.get("one_pct_low"),
		"mean_frame_ms":data.get("mean_ms"),"p95":data.get("p95_ms"),"p99":data.get("p99_ms")}

func performance_benchmark_report() -> Dictionary:
	if last_report.is_empty(): return {}
	if not normalized_report.is_empty(): return normalized_report
	# Separate benchmark result; the main-session histogram retains loading and transitions.
	var series: Array = []
	for value in last_report.get("series",[]):
		var point: Dictionary = value.duplicate()
		point.t = point.get("second")
		point.draw_calls = point.get("draws")
		point.available_memory_bytes = point.get("memory_available_bytes")
		point.location = point.get("target")
		series.append(point)
	var locations: Array = []
	for key in last_report.get("per_stage",{}):
		var row: Dictionary = last_report.per_stage[key]
		var result := _normalized_benchmark_stats(row.get("stats",{}))
		result.location = row.get("name")
		result.profile = row.get("profile")
		result.phase = "benchmark"
		result.model = row.get("model")
		result.warmup_max_frame_ms = row.get("warmup_max_frame_ms")
		result.camera_switch_cpu_ms = row.get("camera_switch_cpu_ms")
		locations.append(result)
	normalized_report = {"duration_seconds":last_report.get("duration_sec"),"state":last_report.get("state"),"summary":_normalized_benchmark_stats(last_report.get("measures",{})),"locations":locations,"series":series,"device":last_report.get("render",{}),"stepped_gpu":last_report.get("stepped_gpu"),"sample_limit":last_report.get("sample_limit"),"route":last_report.get("route",[]),"plan":last_report.get("plan",{})}
	return normalized_report

func is_benchmark_running() -> bool: return run_started >= 0.0

func start_benchmark(complex: bool, minutes: int):
	if is_benchmark_running() or minutes not in Bench.DURATIONS: return
	_poll_android()
	if not _headroom(): return
	panel.hide()
	if photo_mode: _photo()
	actions.show()
	stages = COMPLEX.duplicate() if complex else [scene_name]
	isolated_run = not complex
	_visibility()
	run_started = lab_clock
	# Query collection can stall software Vulkan and adds overhead. Only request
	# renderer timestamps during an explicit phone benchmark.
	_set_render_timing()
	run_seconds = float(minutes*60)
	run_stage = -1
	last_measure_second = -1
	measured.clear()
	snapshots.clear()
	stage_results.clear()
	run_initial = {"asset_load_ms":elapsed_load_ms.duplicate(),"version":model_version(),"start_scene":scene_name,"start_time":selected_clock, "lamp":interior_lamps, "quality":quality.duplicate(),"load":load_counts.duplicate(),"preset":preset}
	note.text = "Тест запущен. Нажмите «Стоп», чтобы прервать."

func stop_benchmark():
	if not is_benchmark_running(): return
	_finish("остановлен")

func _finish(status: String):
	var plan := run_initial
	var results := Bench.statistics(measured)
	_flush_stage()
	var limit_run := is_limits
	normalized_report = {}
	last_report = {"test":"CityChronicle Graphics Revolution 0.4.8.3","per_stage":stage_results.duplicate(true),"stepped_gpu":limit_run,"state":status,
		"duration_sec":lab_clock-run_started,"plan":plan,"route":stages.duplicate(), "render":diag.duplicate(),
		"measures":results,"series":snapshots.duplicate(),"sample_limit":Bench.MAX_SAMPLES}
	run_started = -1.0
	_set_render_timing()
	run_stage = -1
	is_limits = false
	isolated_run = false
	if limit_run:
		preset = previous_profile if previous_profile < 5 else 2
		quality = previous_settings.duplicate() if previous_profile < 5 else Profile.defaults(2)
		pick_preset.select(preset)
		_apply()
	_visibility()
	var error := Bench.save_report(REPORT_PATH,last_report)
	if plan.has("lamp"): interior_lamps = plan.lamp
	if plan.has("start_scene"): set_target(plan.start_scene); _time(plan.start_time)
	note.text = "Тест %s. %s" % [status, "Откройте «HTML-отчёт» для сохранения и отправки." if error == OK else "Внутренняя запись недоступна; HTML можно сформировать в текущем сеансе."]

func _animate(seconds: float, stage_time: float):
	var moving := animation and (scene_name == "street" or scene_name in ["bus","taxi"] and is_benchmark_running())
	var night := selected_clock in [0,5]
	for id in ["bus","taxi"]:
		if not assets.has(id): continue
		var vehicle: Node3D = assets[id]
		if not vehicle.is_visible_in_tree(): continue
		var travel := 0.0
		if moving and scene_name == "street":
			travel = sin(seconds*0.22 + (0.6 if id=="taxi" else 0.0))*12.0
			vehicle.position.x = originals[id].x + travel
			vehicle.rotation.y = PI*0.5 if cos(seconds*0.22+(0.6 if id=="taxi" else 0.0)) > 0.0 else -PI*0.5
		if mode_flags.vehicles != null and mode_flags.vehicles.has_method("pose"):
			mode_flags.vehicles.pose(vehicle,seconds,moving,doors or is_benchmark_running() and fmod(stage_time,4.0) > 2.5,night)
	if active_actor != null and active_actor.is_visible_in_tree() and mode_flags.actor != null and mode_flags.actor.has_method("pose"):
		var mode := actor_move if animation and scene_name in ["street","actor"] else "idle"
		if scene_name=="street" and mode in ["walk","run"]:
			active_actor.position.x = originals.actor.x + sin(seconds*0.42)*3.6
			active_actor.rotation.y = PI*0.5 if cos(seconds*0.42) > 0.0 else -PI*0.5
		mode_flags.actor.pose(active_actor,seconds,mode)
	if is_instance_valid(old_model):
		if comparison_id == "actor": legacy_script.pose(old_model,seconds,"idle")
		elif comparison_id in ["bus","taxi"]: legacy_script.pose(old_model,seconds,false,doors,night)

func _process(dt: float):
	var now := Time.get_ticks_usec()
	var elapsed_ms := float(now - frame_at) / 1000.0 if frame_at > 0 else 0.0
	frame_at = now
	if not note.text.is_empty() and not note.visible and not photo_mode: note.show()
	lab_clock += elapsed_ms / 1000.0
	animation_clock += minf(dt,0.1)
	if elapsed_ms > 0.0:
		recent.append(elapsed_ms)
		if recent.size() > 360: recent.remove_at(0)
	var stage_time := 0.0
	if is_benchmark_running():
		var age := lab_clock-run_started
		if age >= run_seconds:
			_finish("завершён")
		else:
			var interval := run_seconds / stages.size()
			var stage := mini(stages.size()-1,int(age / interval))
			stage_time = fmod(age,interval)
			if stage != run_stage:
				_flush_stage()
				run_stage = stage
				if is_limits and not _limit_stage(stage): return
				stage_data = {"name":stages[stage],"profile":preset,"model":model_version(),"frames":PackedFloat64Array(),"quality":quality.duplicate()}
				var desired: String = stages[stage]
				if not set_target(desired): set_target("street")
				stage_data["camera_switch_cpu_ms"] = preview_switch_ms
				base_azimuth = orbit_azimuth
				if stages.size()>1 and stage >= 7:
					interior_lamps = stage != 6
					_time(5 if stage in [7,8] else 2)
				elif stages.size()>1:
					interior_lamps = false
					_time(2)
			if stage_time <= 0.75:
				stage_data["warmup_max_frame_ms"] = maxf(float(stage_data.get("warmup_max_frame_ms",0.0)),elapsed_ms)
			else:
				orbit_azimuth = base_azimuth + sin(stage_time * 0.30) * 0.42
				_place_camera()
				if elapsed_ms>0.0 and measured.size()<Bench.MAX_SAMPLES:
					measured.append(elapsed_ms)
					if stage_data.has("frames"): stage_data.frames.append(elapsed_ms)
			var second := floori(age)
			if last_measure_second != second:
				last_measure_second = second
				if second % 5 == 0:
					_poll_android()
					if not _headroom():
						_finish("прерван: критическое состояние устройства")
						for key in load_counts: load_counts[key] = 1
						_clear_extras()
						_set_preset(0)
						return
				var point := Bench.render_counters(get_viewport())
				point.merge({"second":second,"stage":stage,"target":scene_name,"scale":get_viewport().scaling_3d_scale, "frame_ms":elapsed_ms, "pss_bytes":device_metrics.get("pss_bytes"), "rss_bytes":device_metrics.get("rss_bytes"), "memory_available_bytes":device_metrics.get("available_memory_bytes"), "memory_source":device_metrics.get("memory_source"), "thermal_status":device_metrics.get("thermal_status"), "refresh_hz":diag.get("refresh_hz"),"fps_cap":Engine.max_fps, "vsync":DisplayServer.window_get_vsync_mode(), "profile":preset})
				snapshots.append(point)
	_animate(animation_clock,stage_time)
	if lab_clock-last_monitor < 0.45: return
	last_monitor = lab_clock
	if not monitor.is_visible_in_tree(): return
	if lab_clock - last_device > 5.0: _poll_android()
	var stats := Bench.statistics(recent)
	var counters := Bench.render_counters(get_viewport())
	var fps := Engine.get_frames_per_second()
	var suffix := "  ·  Тест %d/%d с" % [int(lab_clock-run_started),int(run_seconds)] if is_benchmark_running() else ""
	var memory = counters.godot_static_bytes
	var video = counters.gpu_bytes
	var pss = device_metrics.get("pss_bytes")
	var rss = device_metrics.get("rss_bytes")
	var thermal = device_metrics.get("thermal_status")
	monitor.text = "%s · %d FPS · ср %s · 1%% Low %s · P95/P99 %s/%s мс%s\nDraw %d · примитивов %d · CPU/GPU рендера %s/%s мс · GPU (учёт движка) %s МиБ\nGodot %s · PSS %s · RSS %s МиБ · Термальный статус %s · дисплей %s Гц / лимит %d / VSync %d" % [
		renderer,fps,Bench.format_value(stats.get("fps")),Bench.format_value(stats.get("one_pct_low")),
		Bench.format_value(stats.get("p95_ms")), Bench.format_value(stats.get("p99_ms")),suffix,
		counters.draws,counters.primitives,Bench.format_value(counters.render_cpu_ms),Bench.format_value(counters.render_gpu_ms),
		Bench.format_value(float(video)/1048576.0 if video != null else null),Bench.format_value(float(memory)/1048576.0 if memory != null else null),
		Bench.format_value(float(pss)/1048576.0 if pss != null else null),Bench.format_value(float(rss)/1048576.0 if rss != null else null),
		str(thermal) if thermal != null else "н/д", Bench.format_value(diag.get("refresh_hz")), Engine.max_fps, DisplayServer.window_get_vsync_mode()]

func _drop_legacy():
	if is_instance_valid(old_model):
		old_model.hide()
		old_model.free()
	old_model = null
	legacy_script = null
	comparison_id = ""
	comparison_generation = CURRENT_GENERATION
	lights = lights.filter(func(l): return is_instance_valid(l))
	marked_details = marked_details.filter(func(o): return is_instance_valid(o))
	generation_picker.select(2)

func _use_legacy(enable: bool) -> bool:
	# Keep the previous API for regression/capture tooling.
	return select_generation(481 if enable else CURRENT_GENERATION)

func select_generation(generation: int) -> bool:
	if is_benchmark_running() or generation not in GENERATIONS: return false
	var id := _target_asset(scene_name)
	if generation != CURRENT_GENERATION and id not in TEST_TARGETS:
		note.text = "Чтобы сравнить модели, выберите один из шести объектов."
		return false
	if generation == comparison_generation: return true
	var mounted: Node3D
	var script: Script
	if generation != CURRENT_GENERATION:
		var kind := "character" if id == "actor" else "vehicles" if id in ["bus","taxi"] else "architecture"
		var path := ASSET_DIR + kind + "_%d.gd" % generation
		if not ResourceLoader.exists(path): return false
		script = load(path)
		var started := Time.get_ticks_usec()
		mounted = script.build(quality.detail > 0) if id == "actor" else script.call("build_" + id)
		if not is_instance_valid(mounted): return false
		elapsed_load_ms["%d_%s" % [generation,id]] = float(Time.get_ticks_usec() - started) / 1000.0
	_drop_legacy()
	comparison_generation = generation
	generation_picker.select(GENERATIONS.find(generation))
	if mounted != null:
		old_model = mounted
		add_child(mounted)
		mounted.position = POS[id]
		comparison_id = id
		legacy_script = script
		_scan(mounted)
		_refresh_legacy(true)
	note.text = "Модель " + model_version() + " · камера и профиль не изменены."
	_visibility()
	_lights()
	return true

func _refresh_legacy(materials: bool):
	if not is_instance_valid(old_model) or legacy_script == null or not comparison_id in ["house","cafe","apartment"]: return
	if materials:
		legacy_script.set_material_quality(old_model,mini(4,maxi(0,preset-1)),int(quality.textures))
	if comparison_id == "cafe":
		legacy_script.set_cafe_cutaway(old_model,scene_name=="cafe_inner")
		if scene_name=="cafe_inner":
			for node in old_model.get_children():
				if node is Node3D and str(node.name).begins_with("Roof"): node.show()
	var day := Lighting.sample(HOURS[selected_clock],0.23)
	if comparison_id in ["house","cafe"]: legacy_script.tint_windows(old_model,day.night)
	if comparison_id=="apartment": legacy_script.set_lighting(old_model,interior_lamps,1.0-day.night)

func _flush_stage():
	if not stage_data.has("frames"): return
	var data := stage_data.duplicate()
	data.erase("frames")
	data.stats = Bench.statistics(stage_data.frames)
	stage_results[str(run_stage)] = data
	stage_data.clear()

func _start_limit():
	if is_benchmark_running(): return
	_poll_android()
	if not _headroom(): return
	_use_legacy(false)
	set_target("street")
	previous_profile = preset
	previous_settings = quality.duplicate()
	start_benchmark(false,1)
	if not is_benchmark_running(): return
	is_limits = true
	isolated_run = false
	stages = ["street","street","street"]
	run_seconds = 42.0
	note.text = "Проверка GPU: три ступени по 14 секунд. «Стоп» прерывает тест."

func _limit_stage(stage: int) -> bool:
	_poll_android()
	if not _headroom():
		_finish("прерван перед следующей ступенью")
		return false
	_set_preset(3 + clampi(stage,0,2))
	var refresh = diag.get("refresh_hz")
	if refresh != null and float(refresh) >= 89.5:
		quality.cap = 120 if float(refresh) >= 119.5 else 90
		_apply()
	return true

func _notification(what: int):
	if what == NOTIFICATION_APPLICATION_PAUSED and is_benchmark_running():
		_finish("прерван: приложение ушло в фон")

func performance_context() -> Dictionary:
	var label: String = {"street":"Улица","house":"Жилой дом","cafe":"Кофейня","bus":"Автобус","taxi":"Такси","actor":"Персонаж","apartment":"Квартира"}.get(_target_asset(scene_name),"Тестовая сцена")
	return {"location":"Лаборатория: " + label,"phase":"play","profile":["minimum","low","medium","high","ultra","extreme"][clampi(preset,0,5)],"action":"Фоторежим" if photo_mode else "Графический тест" if is_benchmark_running() else "","scene":"benchmark","game_minute_of_day":HOURS[selected_clock],"night_factor":Lighting.sample(HOURS[selected_clock],0.23).night,"hide_hud":photo_mode or capturing,"npc_registry":176}
