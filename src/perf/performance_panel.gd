extends CanvasLayer
## Presentation only: diagnostics keep sampling when this overlay is hidden.
const Surface = preload("res://interface_theme.gd")
const MODES := ["hidden", "compact", "expanded", "full"]
const PERIODS := [30, 60, 300, 900, 0]
const SERIES := [
	["fps", "FPS", "FPS"], ["frame_ms", "Макс. время кадра за интервал", "мс"],
	["render_cpu_ms", "CPU рендер", "мс"], ["render_gpu_ms", "GPU рендер", "мс"],
	["pss_bytes", "Память PSS", "МиБ"], ["gpu_bytes", "Память GPU (учёт)", "МиБ"],
	["npc_active", "Активные NPC", ""], ["draw_calls", "Вызовы отрисовки", ""],
]
const MIB := 1048576.0
const GREEN := Color("#91F0BC")
const YELLOW := Color("#FFE079")
const ORANGE := Color("#FFB47E")
const RED := Color("#FF9B9B")
const MUTED := Color("#B5D1CF")

const MARKER_COLORS := {
	"autosave": Color("#FFCF64"), "save": Color("#FFD580"),
	"load_world": Color("#7BE1FF"), "load_resources": Color("#7BE1FF"),
	"switch_location": Color("#B1A2FF"), "npc_visual_create": Color("#82EAB8"),
	"thermal_change": Color("#F8A4DE"), "heavy_operation": Color("#FFA78C"),
}

class Plot extends Control:
	var points: Array = []
	var metric := "fps"
	var unit := "FPS"
	var seconds := 30

	func _draw():
		if size.x < 60 or size.y < 32:
			return
		var font := get_theme_default_font()
		var bounds := Rect2(Vector2(42, 5), Vector2(size.x - 48, size.y - 21))
		draw_rect(bounds, Color("#172B37"))
		var vmax := 0.0
		var samples := 0
		var end := 0.0
		var first := INF
		for point in points:
			var t := float(point.get("t", 0))
			end = maxf(end, t)
			first = minf(first, t)
			var value: Variant = point.get(metric)
			if (value is float or value is int) and is_finite(float(value)) and value >= 0:
				samples += 1
				vmax = maxf(vmax, float(value) / (1048576.0 if unit == "МиБ" else 1.0))
		if samples < 2:
			draw_string(font, Vector2(8, size.y * 0.55), "Недостаточно данных", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#B5D1CF"))
			return
		var lo := end - maxf(1.0, end - first) if seconds == 0 else end - seconds
		var span := maxf(1.0, end - lo)
		var maximum := maxf(1, vmax) * 1.06
		if metric == "frame_ms":
			maximum = maxf(maximum, 16.67 * 1.06)
			for budget in [8.33, 11.11, 16.67, 22.22, 33.33, 41.67, 50.0, 100.0]:
				if budget > maximum: continue
				var y := bounds.end.y - float(budget) / maximum * bounds.size.y
				draw_dashed_line(Vector2(bounds.position.x,y),Vector2(bounds.end.x,y),Color("#5B5050"),1.0,4.0)
		for row in range(3):
			var y := bounds.position.y + bounds.size.y * row / 2.0
			draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), Color("#3F5865"))
			draw_string(font, Vector2(2, minf(size.y - 12.0, y + 7.0)), "%.1f" % (maximum * (1.0 - row / 2.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#B5D1CF"))
		draw_string(font, Vector2(bounds.position.x, size.y - 3), "−%d с  •  %s" % [roundi(span), unit], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#B5D1CF"))
		var previous := Vector2.ZERO
		var valid := false
		var last_events := -1
		for point in points:
			var t := float(point.get("t", 0))
			if t < lo:
				continue
			var x := bounds.position.x + (t - lo) / span * bounds.size.x
			var event_count := int(point.get("stutters", last_events))
			if bool(point.get("stutter", false)) or last_events >= 0 and event_count > last_events:
				draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), Color("#ED8E7FB0"))
			last_events = event_count
			var marks: Variant = point.get("markers", [])
			if marks is Array:
				var marker_x := x
				for mark in marks:
					if MARKER_COLORS.has(mark):
						draw_line(Vector2(marker_x, bounds.position.y), Vector2(marker_x, bounds.position.y + 8), MARKER_COLORS[mark], 2.0)
						marker_x += 2.0
			var value: Variant = point.get(metric)
			if not ((value is float or value is int) and is_finite(float(value)) and value >= 0):
				valid = false
				continue
			var y := bounds.end.y - bounds.size.y * float(value) / ((1048576.0 if unit == "МиБ" else 1.0) * maximum)
			var next := Vector2(x, y)
			if valid:
				draw_line(previous, next, Color("#8FE0CA"), 1.25)
			previous = next
			valid = true

var config_path := "user://performance_ui.cfg"
var mode := "compact"
var corner := 4
var opacity := 0.9
var period := 0
var series := 0
var photo_suppressed := false
var monitor: Node
var badge := Label.new()
var details := PanelContainer.new()
var summary := Label.new()
var plot := Plot.new()
var settings := PanelContainer.new()
var scrim := ColorRect.new()
var status_label := Label.new()
var history_label: Label
var history_box := VBoxContainer.new()
var session_picker := OptionButton.new()
var _report_session_ids: Array[String] = []
var report_meta := Label.new()
var generate_button: Button
var report_open_button: Button
var report_save_button: Button
var report_share_button: Button
var report_history_button: Button
var _report_revision := ""
var _report_message := ""
var _report_duration_result := ""
const ANDROID_CHAT_FILE_LIMIT := 5 * 1024 * 1024
var timing_label := Label.new()
var source_label := Label.new()
var stop_button: Button
var last_graph_usec := -1000000
var last_badge_color := Color.TRANSPARENT
var last_data := {}
var overlay := Control.new()
var mode_picker := OptionButton.new()
var corner_picker := OptionButton.new()
var period_picker := OptionButton.new()
var series_picker := OptionButton.new()
var opacity_picker := HSlider.new()
var clear_button: Button
var pending_clear := false
var setup_done := false

func setup(source: Node):
	if setup_done:
		return
	setup_done = true
	monitor = source
	layer = 65
	_load()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.theme = Surface.build()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.name = "PerformanceCompact"
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_stylebox_override("normal", Surface.card(Color("#162631F2"), 8, 4))
	overlay.add_child(badge)
	_no_input(badge)
	details.name = "PerformanceExpanded"
	details.add_theme_stylebox_override("panel", Surface.card(Color("#111F2BF5"), 12, 8))
	overlay.add_child(details)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	details.add_child(column)
	var heading := Label.new()
	heading.text = "ПРОИЗВОДИТЕЛЬНОСТЬ"
	heading.add_theme_font_size_override("font_size", 11)
	heading.add_theme_color_override("font_color", MUTED)
	column.add_child(heading)
	summary.add_theme_font_size_override("font_size", 11)
	summary.clip_text = true
	column.add_child(summary)
	plot.custom_minimum_size.y = 88
	column.add_child(plot)
	_no_input(details)
	_build_settings()
	get_viewport().size_changed.connect(_layout)
	_apply()
	render(source.snapshot() if source.has_method("snapshot") else {})

func _no_input(control: Control):
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.focus_mode = Control.FOCUS_NONE
	for child in control.get_children():
		if child is Control:
			_no_input(child)

func _load():
	var cfg := ConfigFile.new()
	if cfg.load(config_path) != OK:
		return
	var saved_mode := str(cfg.get_value("panel","mode","compact"))
	mode = saved_mode if saved_mode in MODES else "compact"
	corner = clampi(int(cfg.get_value("panel","corner",4)), 0, 4)
	opacity = clampf(float(cfg.get_value("panel","opacity",0.9)), 0.25, 1.0)
	if not is_finite(opacity):
		opacity = 0.9
	period = clampi(int(cfg.get_value("panel","period",0)), 0, PERIODS.size() - 1)
	series = clampi(int(cfg.get_value("panel","series",0)), 0, SERIES.size() - 1)

func _save():
	var cfg := ConfigFile.new()
	var values := {"mode":mode, "corner":corner, "opacity":opacity, "period":period, "series":series}
	for option in values:
		cfg.set_value("panel",option,values[option])
	if cfg.save(config_path) != OK:
		status_label.text = "Не удалось сохранить настройки счётчика."

func set_mode(value: String):
	if not value in MODES:
		return
	mode = value
	last_graph_usec = -1000000
	_save()
	_apply()
	render(last_data)

func set_corner(value: int):
	corner = clampi(value, 0, 4)
	_save()
	_apply()

func set_opacity(value: float):
	opacity = clampf(value, 0.25, 1.0)
	_save()
	_apply()

func set_photo_suppressed(value: bool):
	if photo_suppressed == value:
		return
	photo_suppressed = value
	last_graph_usec = -1000000
	if value:
		close_settings()
	_apply()

func fps_color(fps: float, target: float) -> Color:
	var reference := maxf(target, 1.0) / 60.0
	if fps >= 55 * reference: return GREEN
	if fps >= 40 * reference: return YELLOW
	if fps >= 30 * reference: return ORANGE
	return RED

func _apply():
	badge.visible = not photo_suppressed and mode == "compact"
	details.visible = not photo_suppressed and mode in ["expanded", "full"]
	badge.modulate.a = opacity
	details.modulate.a = opacity
	mode_picker.select(MODES.find(mode))
	corner_picker.select(corner)
	period_picker.select(period)
	series_picker.select(series)
	opacity_picker.set_value_no_signal(opacity)
	_layout.call_deferred()

func _layout():
	if not is_inside_tree():
		return
	var safe := Surface.safe_region(get_viewport()).grow(-8)
	var nsize := Vector2(minf(409, maxf(100, safe.size.x)), 0.0)
	summary.custom_minimum_size.x = nsize.x - 18
	details.size = nsize
	badge.size = Vector2.ZERO
	for control in [badge, details]:
		var x: float = safe.position.x if corner % 2 == 0 else safe.end.x - control.size.x
		var y: float = safe.position.y if corner < 2 else safe.end.y - control.size.y
		if corner == 4:
			x = safe.get_center().x - control.size.x * 0.5
			y = safe.position.y
		control.position = Vector2(x, y)
	scrim.position = get_viewport().get_visible_rect().position
	scrim.size = get_viewport().get_visible_rect().size
	settings.size = Vector2(minf(510, safe.size.x), minf(600, safe.size.y))
	settings.position = safe.get_center() - settings.size * 0.5

func _value(data: Dictionary, key: String, digits := 1, divisor := 1.0, empty := "н/д") -> String:
	var value: Variant = data.get(key)
	if not (value is int or value is float) or not is_finite(float(value)):
		return empty
	return ("%.*f" % [digits, float(value) / divisor])

func render(snapshot: Dictionary):
	last_data = snapshot
	if settings.visible:
		_refresh_run()
	if photo_suppressed or mode == "hidden":
		return
	var number := _value(snapshot,"fps",0)
	var text := "%s FPS" % number if number != "н/д" else "FPS · н/д"
	if mode == "compact":
		text += "\nСр. %s · 1%% low %s · фризы %s" % [_value(snapshot,"mean_fps",0), _value(snapshot,"low_1",0), _value(snapshot,"stutters",0)]
	if badge.text != text:
		badge.text = text
		if corner % 2 == 1 or corner == 4:
			_layout.call_deferred()
	var target: Variant = snapshot.get("target_fps", 60)
	var color := fps_color(float(snapshot.get("fps", 0)), float(target) if target is float or target is int else 60.0) if number != "н/д" else MUTED
	if color != last_badge_color:
		last_badge_color = color
		badge.add_theme_color_override("font_color", color)
	if mode not in ["expanded", "full"]:
		return
	var missing := "—"
	var resolution: Variant = snapshot.get("resolution")
	if resolution is Array and resolution.size() == 2:
		resolution = "%d × %d" % [int(resolution[0]), int(resolution[1])]
	var line := "%s · %s · %s · %s" % [str(snapshot.get("location","н/д")), str(snapshot.get("renderer","н/д")), str(snapshot.get("profile","н/д")), str(resolution) if resolution != null else "н/д"]
	var lines := PackedStringArray([
		line,
		"%s · ср. %s · мин./макс. %s/%s" % [text,_value(snapshot,"mean_fps"),_value(snapshot,"min_fps"),_value(snapshot,"max_fps")],
		"1%% Low: %s / 0,1%% Low: %s" % [_value(snapshot,"low_1",1,1.0,missing),_value(snapshot,"low_01",1,1.0,missing)],
		"Кадр %s мс · P50/P95/P99/P99.9: %s / %s / %s / %s" % [_value(snapshot,"instant_frame_ms" if snapshot.has("instant_frame_ms") else "frame_ms"),_value(snapshot,"p50",1,1.0,missing),_value(snapshot,"p95",1,1.0,missing),_value(snapshot,"p99",1,1.0,missing),_value(snapshot,"p999",1,1.0,missing)],
		"CPU/GPU %s/%s мс · Process/Physics %s/%s мс" % [_value(snapshot,"render_cpu_ms"),_value(snapshot,"render_gpu_ms"),_value(snapshot,"process_ms"),_value(snapshot,"physics_ms")],
		"Вызовы %s · примитивы %s · объекты %s · просадки %s" % [_value(snapshot,"draw_calls",0),_value(snapshot,"primitives",0),_value(snapshot,"objects",0),_value(snapshot,"stutters",0)],
		"NPC: %s в реестре · %s активных · %s видимых" % [_value(snapshot,"npc_registry",0),_value(snapshot,"npc_active",0),_value(snapshot,"npc_visible",0)],
		"Навигация %s · анимация %s · упрощённые %s" % [_value(snapshot,"npc_navigation",0),_value(snapshot,"npc_animated",0),_value(snapshot,"npc_simplified",0)],
		"МиБ PSS/RSS/Godot: %s/%s/%s" % [_value(snapshot,"pss_bytes",1,MIB),_value(snapshot,"rss_bytes",1,MIB),_value(snapshot,"godot_static_bytes",1,MIB)],
		"МиБ GPU (учёт) %s · доступно в системе %s" % [_value(snapshot,"gpu_bytes",1,MIB),_value(snapshot,"available_memory_bytes",1,MIB)],
		"Термальный статус %s · дисплей %s Гц · лимит %s · VSync %s" % [_value(snapshot,"thermal_status",0),_value(snapshot,"refresh_hz",0),_value(snapshot,"fps_cap",0),_value(snapshot,"vsync",0)],
		"График: " + str(SERIES[series][1]) + "  •  красная линия: просадка",
	])
	if snapshot.get("p999") == null or snapshot.get("low_01") == null:
		lines.insert(4,"— Недостаточно данных для оценки")
	if mode == "expanded":
		lines = lines.slice(0, 5)
	else:
		var unavailable: Variant = snapshot.get("diagnostic_unavailable")
		if unavailable is Dictionary and not unavailable.is_empty():
			var labels := PackedStringArray()
			for key in ["rss_bytes", "available_memory_bytes", "thermal_status", "godot_static_bytes", "total_memory_bytes"]:
				if unavailable.has(key): labels.append("%s: %s" % [key, unavailable[key]])
			if not labels.is_empty(): lines.append("н/д: " + "; ".join(labels))
	var new_text := "\n".join(lines)
	if summary.text != new_text:
		summary.text = new_text
	var now := Time.get_ticks_usec()
	if now - last_graph_usec < 1000000:
		return
	last_graph_usec = now
	if is_instance_valid(monitor) and monitor.has_method("graph_points"):
		plot.points = _limited_points(monitor.graph_points(PERIODS[period]), SERIES[series][0])
	plot.metric = SERIES[series][0]
	plot.unit = SERIES[series][2]
	plot.seconds = PERIODS[period]
	plot.queue_redraw()

func _limited_points(rows: Array, metric: String) -> Array:
	const LIMIT := 160
	if rows.size() <= LIMIT:
		return rows
	var result := []
	var previous_events := -1
	for i in range(LIMIT):
		var first := floori(float(i) * rows.size() / LIMIT)
		var after := floori(float(i + 1) * rows.size() / LIMIT)
		var best: Dictionary = rows[first]
		var markers: Array = best.get("markers", []).duplicate()
		var latest_events := int(rows[after - 1].get("stutters", previous_events))
		var event := bool(best.get("stutter", false)) or previous_events >= 0 and latest_events > previous_events
		previous_events = latest_events
		for j in range(first + 1, after):
			var point: Dictionary = rows[j]
			event = event or bool(point.get("stutter", false))
			for marker in point.get("markers", []):
				if marker not in markers and MARKER_COLORS.has(marker): markers.append(marker)
			var a: Variant = best.get(metric)
			var b: Variant = point.get(metric)
			if (b is float or b is int) and (a == null or (float(b) < float(a) if metric == "fps" else float(b) > float(a))):
				best = point
		if (event and not bool(best.get("stutter", false))) or not markers.is_empty():
			best = best.duplicate()
			best.stutter = event
			if not markers.is_empty(): best.markers = markers
		result.append(best)
	return result

func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(box: Container, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	box.add_child(button)
	return button

func _picker(box: Container, picker: OptionButton, title: String, values: Array, action: Callable):
	box.add_child(_label(title))
	for value in values:
		picker.add_item(str(value))
	picker.custom_minimum_size.y = 44
	picker.item_selected.connect(action)
	box.add_child(picker)

func _build_settings():
	scrim.color = Color("#080F1BBF")
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.hide()
	overlay.add_child(scrim)
	settings.hide()
	settings.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(settings)
	var layout := VBoxContainer.new()
	settings.add_child(layout)
	var title := _label("Производительность")
	title.add_theme_font_size_override("font_size", 23)
	layout.add_child(title)
	_button(layout,"Закрыть",close_settings)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_build_report_section(body)
	body.add_child(_label("Сбор продолжается, даже если счётчик скрыт. Данные остаются на устройстве, пока вы сами не поделитесь отчётом."))
	_picker(body,mode_picker,"Вид счётчика",["Скрытый","Компактный","Расширенный","Полная диагностика"],func(i): set_mode(MODES[i]))
	_picker(body,corner_picker,"Положение",["Слева сверху","Справа сверху","Слева снизу","Справа снизу","По центру сверху"],set_corner)
	body.add_child(_label("Непрозрачность"))
	opacity_picker.min_value = 0.25
	opacity_picker.max_value = 1.0
	opacity_picker.step = 0.05
	opacity_picker.custom_minimum_size.y = 40
	opacity_picker.value_changed.connect(func(v): opacity = v; badge.modulate.a = v; details.modulate.a = v)
	opacity_picker.drag_ended.connect(func(_changed): _save())
	opacity_picker.focus_exited.connect(_save)
	body.add_child(opacity_picker)
	_picker(body,period_picker,"Интервал графика",["30 секунд","1 минута","5 минут","15 минут","Вся игровая сессия"],func(i): period = i; _save(); last_graph_usec = -1000000; render(last_data))
	body.add_child(_label("График: красный — длинный кадр; жёлтый — запись; голубой — загрузка; сиреневый — переход; зелёный — NPC; розовый — термостатус."))
	var names := []
	for row in SERIES:
		names.append(row[1])
	_picker(body,series_picker,"Показатель графика",names,func(i): series = i; _save(); last_graph_usec = -1000000; render(last_data))
	body.add_child(_label("Замер в обычной игре"))
	body.add_child(_label("Выберите длительность и вернитесь в игру. Время вне приложения не входит в замер."))
	var duration_buttons := HFlowContainer.new()
	body.add_child(duration_buttons)
	for minutes in [1, 5, 15, 30, 60]:
		_button(duration_buttons, "%d мин" % minutes, _start_duration.bind(minutes))
	stop_button = _button(body,"Остановить замер",_stop_duration)
	stop_button.hide()
	timing_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(timing_label)
	source_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	source_label.add_theme_font_size_override("font_size",13)
	body.add_child(source_label)
	clear_button = _button(body,"Очистить статистику",_clear)

func _build_report_section(body: Container):
	var title := _label("Отчёт о производительности")
	title.add_theme_font_size_override("font_size", 19)
	body.add_child(title)
	body.add_child(_label("Один сеанс, один HTML. Графики и исходные данные открываются без интернета."))
	session_picker.name = "PerformanceReportSession"
	session_picker.fit_to_longest_item = false
	session_picker.custom_minimum_size.y = 44
	body.add_child(session_picker)
	generate_button = _button(body,"Сформировать отчёт",_generate_html)
	var actions := HFlowContainer.new()
	body.add_child(actions)
	report_open_button = _button(actions,"Открыть отчёт",_open_html)
	report_save_button = _button(actions,"Сохранить на телефон",_save_html)
	report_share_button = _button(actions,"Поделиться отчётом",_share_html)
	report_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report_meta.add_theme_font_size_override("font_size", 14)
	body.add_child(report_meta)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status_label)
	report_history_button = _button(body,"История отчётов",_toggle_report_history)
	history_label = _label("")
	history_label.add_theme_font_size_override("font_size", 13)
	history_box.add_child(history_label)
	history_box.hide()
	body.add_child(history_box)
	if OS.get_name() == "Android":
		body.add_child(_label("Ищите сохранённый HTML в «Загрузки» → CityChronicle → Reports. Если ChatGPT нет в меню отправки, прикрепите этот файл в чате."))

func settings_open() -> bool:
	return is_instance_valid(settings) and settings.visible

func _start_duration(minutes: int):
	if not is_instance_valid(monitor) or not monitor.has_method("start_duration"):
		return
	if monitor.start_duration(minutes):
		timing_label.text = "Замер запущен: %d мин. Можно закрыть настройки и продолжить игру." % minutes
	else:
		timing_label.text = "Замер не запущен. Проверьте свободную память и термальный статус."
	_refresh_run()

func _stop_duration():
	if not is_instance_valid(monitor) or not monitor.has_method("stop_duration"):
		return
	monitor.stop_duration()
	_refresh_run()

func _refresh_run():
	if not is_instance_valid(monitor):
		return
	_refresh_report_status()
	if monitor.has_method("duration_state"):
		var state: Dictionary = monitor.duration_state()
		var running := bool(state.get("running",false))
		stop_button.visible = running and monitor.has_method("stop_duration")
		if running:
			var seconds := int(state.get("seconds_left",0))
			timing_label.text = "Замер идёт: осталось %d:%02d." % [floori(seconds / 60.0), seconds % 60]
		elif not str(state.get("result","")).is_empty():
			timing_label.text = str(state.result)
			if timing_label.text != _report_duration_result:
				_report_duration_result = timing_label.text
				_refresh_sessions()
	var memory_sources := "PSS: %s · RSS: %s. GPU — учёт памяти рендерером, не отдельный объём VRAM." % [
		str(last_data.get("pss_source")) if last_data.get("pss_source") != null else "н/д",
		str(last_data.get("rss_source")) if last_data.get("rss_source") != null else "н/д",
	]
	if source_label.text != memory_sources:
		source_label.text = memory_sources

func open_settings():
	if not setup_done or photo_suppressed:
		return
	_refresh_sessions()
	if history_box.visible: _refresh_history()
	scrim.show()
	settings.show()
	_refresh_run()
	_layout()

func close_settings():
	settings.hide()
	scrim.hide()
	pending_clear = false
	clear_button.text = "Очистить статистику"
	status_label.text = ""

func _refresh_sessions():
	var previous := "current"
	if session_picker.selected >= 0 and session_picker.selected < _report_session_ids.size():
		previous = _report_session_ids[session_picker.selected]
	session_picker.clear()
	_report_session_ids.clear()
	session_picker.add_item("Текущий сеанс")
	_report_session_ids.append("current")
	if is_instance_valid(monitor) and monitor.has_method("report_sessions"):
		var completed := 0
		for row in monitor.report_sessions():
			if not row is Dictionary: continue
			var id := str(row.get("session_id", ""))
			if id.is_empty() or id in _report_session_ids: continue
			var title := "Последний замер по таймеру" if id == "timed" else ("Последний завершённый/восстановленный сеанс" if completed == 0 else "Сеанс из истории")
			if id != "timed": completed += 1
			var date := str(row.get("started_at", "")).replace("T", " ").trim_suffix("Z")
			session_picker.add_item("%s · %s" % [title, date] if not date.is_empty() else title)
			_report_session_ids.append(id)
	session_picker.select(maxi(0, _report_session_ids.find(previous)))

func _refresh_report_status():
	var state: Dictionary = monitor.report_status() if monitor.has_method("report_status") else {}
	var busy := bool(state.get("busy", false))
	var path := str(state.get("path", ""))
	var ready := not path.is_empty() and bool(state.get("available", true))
	generate_button.disabled = busy or not monitor.has_method("request_html_report")
	generate_button.text = "Подождите…" if busy else "Сформировать отчёт"
	report_open_button.disabled = busy or not ready
	report_save_button.disabled = busy or not ready
	report_share_button.disabled = busy or not ready
	session_picker.disabled = busy
	clear_button.disabled = busy
	var message := str(state.get("message", ""))
	if message != _report_message:
		_report_message = message
		status_label.text = message
	var location := str(state.get("location", ""))
	var saved := bool(state.get("saved", false))
	var text := "Отчёт ещё не сформирован."
	if ready:
		text = "%s · %.1f КиБ
Создан: %s · %.1f с · кадров: %s · событий: %s" % [
			str(state.get("name", path.get_file())), float(state.get("bytes", 0)) / 1024.0,
			str(state.get("created_at", "—")), float(state.get("duration_seconds", 0)),
			_value(state, "frames", 0), _value(state, "events", 0)]
		text += "
Сохранён: " + location if saved and not location.is_empty() else "
Готов в игре, но ещё не сохранён в «Загрузки»."
	elif not path.is_empty():
		text = "Внутренняя копия отчёта больше недоступна."
	if report_meta.text != text: report_meta.text = text
	var revision := "%s|%s|%s|%s|%s" % [path, saved, location, ready, busy]
	if revision != _report_revision:
		_report_revision = revision
		if history_box.visible: _refresh_history()

func _refresh_history():
	if not is_instance_valid(monitor): return
	var rows: Array = monitor.report_history() if monitor.has_method("report_history") else []
	var state: Dictionary = monitor.report_status() if monitor.has_method("report_status") else {}
	var busy := bool(state.get("busy", false))
	for child in history_box.get_children():
		if child == history_label: continue
		history_box.remove_child(child)
		child.queue_free()
	history_label.text = "Сформированных отчётов пока нет." if rows.is_empty() else "Выберите отчёт, чтобы открыть его или отправить снова."
	for row in rows:
		if not row is Dictionary: continue
		var path := str(row.get("path", ""))
		var available := not path.is_empty() and bool(row.get("available", true))
		var label := "%s · %s · %.0f с · %s FPS
Фризов: %s · %.1f КиБ · %s" % [
			str(row.get("version", "—")), str(row.get("created_at", "—")), float(row.get("duration_seconds", 0)),
			_value(row, "mean_fps"), _value(row, "events", 0), float(row.get("bytes", 0)) / 1024.0,
			"доступен" if available else "недоступен"]
		var button := _button(history_box, label, _select_html.bind(path))
		button.add_theme_font_size_override("font_size", 12)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = busy or not available

func _toggle_report_history():
	history_box.visible = not history_box.visible
	report_history_button.text = "Скрыть историю отчётов" if history_box.visible else "История отчётов"
	if history_box.visible: _refresh_history()

func _select_html(path: String):
	if monitor.has_method("select_html_report") and monitor.select_html_report(path):
		_refresh_report_status()
		status_label.text = "Отчёт выбран. Его можно открыть, сохранить или отправить."
	else:
		status_label.text = "Этот отчёт недоступен."
		_refresh_history()

func _generate_html():
	if session_picker.selected < 0 or session_picker.selected >= _report_session_ids.size(): return
	var previous := _report_message
	var accepted: bool = monitor.has_method("request_html_report") and monitor.request_html_report(_report_session_ids[session_picker.selected])
	_refresh_report_status()
	if _report_message.is_empty() or _report_message == previous:
		status_label.text = "Формируется HTML-отчёт…" if accepted else "Не удалось начать формирование. Проверьте доступность выбранного сеанса."

func _save_html():
	var previous := _report_message
	var accepted: bool = monitor.has_method("request_save_report") and monitor.request_save_report()
	_refresh_report_status()
	var state: Dictionary = monitor.report_status() if monitor.has_method("report_status") else {}
	if accepted and bool(state.get("saved", false)) and not bool(state.get("busy", false)):
		status_label.text = "Отчёт уже сохранён: " + str(state.get("location", ""))
	elif _report_message.is_empty() or _report_message == previous:
		status_label.text = "Сохранение отчёта…" if accepted else "Не удалось начать сохранение отчёта."

func _open_html():
	if monitor.has_method("open_html_report") and monitor.open_html_report():
		status_label.text = "Отчёт передан приложению для просмотра."
	else:
		status_label.text = "Не удалось открыть отчёт. Попробуйте открыть сохранённый файл в «Загрузках»."

func _share_html():
	if monitor.has_method("share_html_report") and monitor.share_html_report():
		status_label.text = "Выберите приложение для отправки. Если ChatGPT нет в списке, прикрепите сохранённый HTML прямо в чате."
	else:
		status_label.text = "Меню отправки недоступно. Сохраните HTML и прикрепите файл вручную."

func _clear():
	if not is_instance_valid(monitor) or not monitor.has_method("clear_history"):
		return
	if not pending_clear:
		pending_clear = true
		clear_button.text = "Подтвердить очистку"
		status_label.text = "Удалится только внутренняя история диагностики. Мир, игровые сохранения и файлы в «Загрузках» останутся."
		return
	var cleared: bool = monitor.clear_history()
	pending_clear = false
	clear_button.text = "Очистить статистику"
	if not cleared:
		status_label.text = "Не удалось очистить историю диагностики. Повторите позже."
		return
	_refresh_sessions()
	_refresh_report_status()
	if history_box.visible: _refresh_history()
	status_label.text = "История производительности очищена."

func _unhandled_input(event: InputEvent):
	if settings.visible and event.is_action_pressed("ui_cancel"):
		close_settings()
		get_viewport().set_input_as_handled()
