extends Node
## Collection is independent of visibility. No world data is read or exported.
const Frames = preload("res://perf/frame_histogram.gd")
const Detector = preload("res://perf/stutter_detector.gd")
const Android = preload("res://benchmark/android_metrics_483.gd")
const Bench = preload("res://benchmark/bench_run_481.gd")
const POLL_USEC := 500000
const DISPLAY_USEC := 2000000
const HISTORY_SIZE := 1802
const MAX_EVENTS := 128
const MAX_RETIRED_EVENT_SUMMARIES := 2048
const MAX_CONTEXTS := 40
const ReleaseVersion := preload("res://updates.gd")
const VERSION := ReleaseVersion.VERSION
const VERSION_CODE := ReleaseVersion.CODE
const SOURCES := {
	"game_minute_of_day": "Minute of day (0–1439) from sampled main or laboratory clock; for multi-point aggregate the first retained sample, null when lighting classes mix",
	"night_factor": "VisualLighting night fraction 0–1, first retained sample in multi-point aggregate; null when lighting classes mix; not a per-frame GPU value",
	"fps": "frames / monotonic elapsed, 1 s sliding interval (FPS)",
	"mean_fps": "frames / monotonic elapsed by scope (FPS); min/max use individual intervals",
	"low_1": "reciprocal mean of slowest ceil(1%) frame intervals (FPS, >=100 frames)",
	"low_01": "reciprocal mean of slowest ceil(0.1%) frame intervals (FPS, >=1000 frames)",
	"frame_ms": "maximum Time.get_ticks_usec frame interval in the plotted half-second bucket (ms); not simulation delta",
	"instant_frame_ms": "last measured frame interval (ms)",
	"p50": "nearest rank, histogram estimate (ms, >=2 frames)",
	"p95": "nearest rank, histogram estimate (ms, >=20 frames)",
	"p99": "nearest rank, histogram estimate (ms, >=100 frames)",
	"p999": "nearest rank, histogram estimate (ms, >=1000 frames)",
	"render_cpu_ms": "Godot viewport CPU render timestamp (ms, where available)",
	"render_gpu_ms": "Godot viewport GPU timestamp (ms, where available; not GPU percentage)",
	"process_ms": "Godot TIME_PROCESS (ms); scopes are nested, not additive",
	"physics_ms": "Godot TIME_PHYSICS_PROCESS (ms); latest engine sample",
	"draw_calls": "RenderingServer total previous frame (count, all viewports)",
	"primitives": "RenderingServer total previous frame (count, not mesh triangle count)",
	"objects": "RenderingServer total previous frame (render objects)",
	"npc_registry": "resident registry (count)",
	"npc_active": "authoritative simulated residents in playable world (count)",
	"npc_visible": "Submitted nearby street models and named walkers, not per-pixel or occlusion visibility",
	"npc_navigation": "authoritative agents with travel phase on local host (count)",
	"npc_animated": "Crowd detailed pose rigs plus moving batched figures and animated named walkers submitted (count)",
	"npc_simplified": "Submitted fallback batched street models (not all off-screen or sleeping residents)",
	"npc_home": "Host residents sheltered at registered home; null on client",
	"npc_sleep": "Host active sleep tasks; null on client",
	"npc_work": "Host active work tasks; null on client",
	"npc_outside": "Host resident records outdoors or traveling; null on client",
	"npc_nearby": "Nearby visual crowd candidates plus public named rows, before render budget; not a frustum test",
	"npc_pooled": "Retained visual rigs, including prewarmed models; not logical NPC states",
	"npc_pending_visual": "Visible fallback representations awaiting detailed/professional visuals",
	"npc_prewarm_failed": "Cached failed prewarm keys, not current resident errors",
	"npc_in_transport": "Unavailable: no authoritative resident vehicle-occupancy counter",
	"npc_named_visible": "Submitted named street walkers",
	"npc_batched_visible": "Submitted fallback batched street models",
	"gpu_bytes": "RenderingServer video memory accounting (bytes, shared memory on most Android devices)",
	"pss_bytes": "Android Debug.getPss or proc smaps_rollup (bytes, source recorded)",
	"rss_bytes": "proc /self/status or /self/smaps_rollup (bytes, source recorded)",
	"available_memory_bytes": "proc MemAvailable (bytes, if accessible)",
	"godot_static_bytes": "OS.get_static_memory_usage (bytes, can be unavailable in release)",
	"thermal_status": "Android PowerManager status 0–6 (API 29+, when available)",
	"refresh_hz": "DisplayServer screen refresh (Hz, not game FPS)",
	"fps_cap": "Engine.max_fps (0 = uncapped)",
	"vsync": "DisplayServer VSync enum",
	"renderer": "RenderingServer active render method",
	"resolution": "effective viewport 3D size estimate (px)",
	"adaptive_enabled": "Explicit opt-in render governor (boolean)",
	"adaptive_scale": "Governor effective 3D scale, 0–1",
	"adaptive_reason": "Last governor decision; frame-only unconfirmed if GPU unavailable",
	"adaptive_changes": "Cumulative scale changes since profile configured",
	"shadow_primitives": "Measured viewport shadow pass submitted primitives; mobile/forward+ only",
	"shadow_draw_calls": "Measured viewport shadow pass draw calls; mobile/forward+ only",
	"profile": "current world/lab graphics profile",
	"scope_us": "monotonic CPU wall duration per named scope (µs); overlaps possible",
	"shader_compile": "Godot does not expose reliable per-frame compile duration here",
	"texture_load": "covered by instrumented resources where identifiable; per-texture compile cost unavailable",
}
# Scopes publish only these fixed identifiers (never an action payload).
const SCOPES := [&"npc_ai",&"pathfinding",&"economy",&"needs",&"physics",&"animation",&"transport",&"lighting",&"resource_load",&"spawn",&"despawn",&"save",&"autosave",&"ui",&"network",&"transition",&"world_load",&"npc_visual", &"texture_load",&"save_snapshot",&"save_serialize",&"save_compress",&"save_checksum",&"save_write",&"save_flush",&"save_atomic_replace",&"save_backup",&"save_validation",&"save_main_thread_wait",&"save_total",&"resource_request",&"resource_wait",&"resource_ready",&"scene_instantiate",&"scene_attach",&"world_restore",&"npc_initialize",&"npc_visual_create",&"animation_initialize",&"navigation_initialize",&"shader_warmup",&"scene_cleanup"]
const SCOPE_INDEX := {&"npc_ai":0, &"pathfinding":1, &"economy":2, &"needs":3, &"physics":4, &"animation":5, &"transport":6, &"lighting":7, &"resource_load":8, &"spawn":9, &"despawn":10, &"save":11, &"autosave":12, &"ui":13, &"network":14, &"transition":15, &"world_load":16, &"npc_visual":17, &"texture_load":18, &"save_snapshot":19, &"save_serialize":20, &"save_compress":21, &"save_checksum":22, &"save_write":23, &"save_flush":24, &"save_atomic_replace":25, &"save_backup":26, &"save_validation":27, &"save_main_thread_wait":28, &"save_total":29, &"resource_request":30, &"resource_wait":31, &"resource_ready":32, &"scene_instantiate":33, &"scene_attach":34, &"world_restore":35, &"npc_initialize":36, &"npc_visual_create":37, &"animation_initialize":38, &"navigation_initialize":39, &"shader_warmup":40, &"scene_cleanup":41}
const EVENT_TYPES := [&"load_world",&"switch_location",&"open_phone",&"app_screen",&"save",&"autosave",&"network",&"household_action",&"construction",&"benchmark",&"settings",&"load_resources",&"telemetry_export"]
static var active: Node
var disabled := false
var background := false
var frame := Frames.new()
var _steady_frames := Frames.new()
var _background_at := 0
var _background_seconds := 0.0
var _aggregate_id := 0
var _last_sample_usec := 0
var _last_thermal: Variant = null
var _ui_cached := {}
var _ui_next := 0
var rolling_frames := PackedInt64Array([0,0])
var rolling_time := PackedFloat64Array([0,0])
var rolling_index := 0
var fps := 0.0
var elapsed := 0.0
var _last := 0
var _next_poll := 0
var _next_memory := 0
var _next_display := 0
var _display_refresh := -1.0
var _display_vsync := 0
var _next_checkpoint := 30.0
var _last_frame_ms := 0.0
var _scope_usec := PackedInt64Array()
var _scope_max := PackedInt64Array()
var _scope_calls := PackedInt64Array()
var _scope_frame := PackedInt64Array()
var _frame_interval_peak := 0.0
var _root_view: Viewport
var _measured: Viewport
var _headless := false
var _memory := {}
var _worker := Thread.new()
var _panel
var _journal
var _exporter
var _report_service
var _timed_report: Dictionary = {}
var _device := {}
var _snap := {}
var _context := {"location":"Главное меню", "phase":"menu", "profile":"", "action":"", "scene":"main", "npc_registry":176}
var _contexts := {}
var _context_key := ""
var _current: Dictionary
var _forced_phase := ""
var _force_until := 0
var _event_ring: Array[Dictionary] = []
var _event_pre: Array[Dictionary] = []
var _event: Dictionary = {}
var _pending_events: Array[Dictionary] = []
var _events: Array[Dictionary] = []
# Preserve compact classified records even after their expensive windows expire.
var _retired_event_summaries: Array[Dictionary] = []
var _retired_event_dropped := 0
var _stutters := 0
var _peaks := {"pss_peak_bytes":0,"rss_peak_bytes":0,"gpu_peak_bytes":0}
var _dropped_events := 0
var _thresholds := PackedInt64Array([0,0,0,0,0,0,0,0])
var _series: Array[Dictionary] = []
var _series_stride := 1
var _series_count := 0
var _bucket: Dictionary = {}
var _recent: Array[Dictionary] = []
var _recent_head := 0
var _recent_count := 0
var _detector := Detector.new()
var _session_id := ""
var _started_at := ""
var _target_fps := 60
var _last_checkpoint_ms := 0.0
var _observer_total := 0
var _observer_samples := 0
var _observer_max := 0
var _observer_start := 0
var _manual_duration := 0
var _manual_start := 0.0
var _manual_result := ""
var _manual_histogram
var _manual_points: Array[Dictionary] = []
var _manual_started_at := ""
var _manual_interval := 0.0
var _build_identity: Dictionary = {}
var _production_features: Dictionary = {}

func _ready() -> void:
	disabled = "--performance-off" in OS.get_cmdline_user_args()
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	if disabled:
		set_process(false)
		return
	active = self
	_last = Time.get_ticks_usec()
	_headless = DisplayServer.get_name() == "headless"
	_root_view = get_tree().root
	_started_at = Time.get_datetime_string_from_system(true) + "Z"
	_session_id = "%020d-%015d" % [int(Time.get_unix_time_from_system() * 1000.0), OS.get_process_id()]
	_scope_usec.resize(SCOPES.size())
	_scope_max.resize(SCOPES.size())
	_scope_calls.resize(SCOPES.size())
	_scope_frame.resize(SCOPES.size())
	_recent.resize(HISTORY_SIZE)
	_apply_context(_context)
	_device = Bench.device()
	if FileAccess.file_exists("res://build_identity.json"):
		var identity = JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json"))
		if identity is Dictionary and identity.get("version") == VERSION and int(identity.get("version_code",-1)) == VERSION_CODE:
			_build_identity = identity
	_production_features = {"engine":str(Engine.get_version_info().get("string","")), "production_graphics":OS.has_feature("city_graphics_049_candidate"),"graphics_cli": "--city-graphics-candidate-049" in OS.get_cmdline_user_args(), "android_runtime":OS.get_name() == "Android", "hardware_attested":false}
	_device.erase("thermal")
	_set_viewport(_root_view)
	_report_service = load("res://perf/report_service_0486.gd").new()
	_report_service.setup()
	if ResourceLoader.exists("res://perf/performance_panel.gd"):
		_panel = load("res://perf/performance_panel.gd").new()
		add_child(_panel)
		_panel.setup(self)
	if ResourceLoader.exists("res://perf/performance_journal.gd"):
		_journal = load("res://perf/performance_journal.gd").new()
		_journal.setup()
	if ResourceLoader.exists("res://perf/performance_export.gd"):
		_exporter = load("res://perf/performance_export.gd")

static func span_start() -> int:
	return Time.get_ticks_usec() if is_instance_valid(active) and not active.background else 0

static func span_end(key: StringName, start: int) -> void:
	if start == 0 or not is_instance_valid(active): return
	var index:int = SCOPE_INDEX.get(key,-1)
	if index >= 0: active._record(index, Time.get_ticks_usec() - start)

static func marker(key: StringName) -> void:
	if EVENT_TYPES.has(key) and is_instance_valid(active) and not active.background:
		active._mark(key)

static func phase(key: String, seconds: float) -> void:
	if key in ["startup","loading","transition"] and is_instance_valid(active):
		active._force_phase(key, seconds)

# Deliberately do not call snapshot(): that computes histogram percentiles.
static func adaptive_timing() -> Dictionary:
	if not is_instance_valid(active) or active.background: return {}
	var sample: Dictionary = active._snap
	if sample.get("phase") != "play" or sample.get("viewport") != "root": return {}
	if Time.get_ticks_usec() - int(sample.get("sample_usec",0)) > 1500000: return {}
	return sample

static func cached_memory() -> Dictionary:
	return active._memory.duplicate() if is_instance_valid(active) else {}

func _record(index: int, usec: int) -> void:
	_scope_usec[index] += usec
	_scope_frame[index] += usec
	_scope_max[index] = maxi(_scope_max[index], usec)
	_scope_calls[index] += 1

func _mark(key: StringName) -> void:
	if _event_ring.size() >= 32: _event_ring.pop_front()
	_event_ring.append({"t":elapsed,"frame_id":frame.frames+1,"type":str(key)})

func _force_phase(key: String, seconds: float) -> void:
	if _context.phase != key:
		_finish_event(true)
		_detector.reset()
	_forced_phase = key
	_force_until = Time.get_ticks_usec() + int(seconds * 1e6)
	var ctx := _context.duplicate()
	ctx.phase = key
	ctx.location = "Переход" if key == "transition" else ("Запуск" if key == "startup" else "Загрузка")
	_apply_context(ctx)

func _notification(what: int) -> void:
	if disabled or _session_id.is_empty(): return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		set_background(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		set_background(false)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_checkpoint()

func set_background(value: bool) -> void:
	if value == background: return
	background = value
	if value:
		_background_at = Time.get_ticks_usec()
	elif _background_at > 0:
		_background_seconds += (Time.get_ticks_usec()-_background_at)/1000000.0
		_background_at = 0
	_last = 0
	rolling_frames.fill(0)
	rolling_time.fill(0.0)
	fps = 0.0
	_finish_event(true)
	_detector.reset()
	if background:
		_complete_windows(true)
		_checkpoint()
	else:
		_next_poll = 0
		_next_memory = 0

func _exit_tree() -> void:
	if active != self: return
	active = null
	if _worker.is_started(): _worker.wait_to_finish()
	if _report_service != null: _report_service.finish()
	_finish_event(true)
	_complete_windows(true)
	_commit_scopes()
	if _journal != null:
		var final_report := report() if frame.frames > 0 else {}
		if not final_report.is_empty(): final_report.finalized = true
		_journal.finish(final_report)

func _process(_dt: float) -> void:
	if background: return
	var now := Time.get_ticks_usec()
	_observer_start = now
	if _last > 0 and now > _last:
		_sample_frame(float(now - _last) / 1000.0)
	_last = now
	if now >= _next_poll:
		_poll(now)
		_next_poll = now + POLL_USEC
		if _journal != null: _journal.pump()
		if _report_service != null: _report_service.pump()
	_scope_frame.fill(0)
	if elapsed >= _next_checkpoint:
		_next_checkpoint = elapsed + 30.0
		_checkpoint()
	if _manual_duration > 0 and (elapsed - _manual_start >= _manual_duration or _memory.get("critical", false)):
		_finish_duration("Безопасная остановка по памяти или нагреву." if _memory.get("critical", false) else "Замер завершён.")
	var observer_usec := Time.get_ticks_usec() - _observer_start
	_observer_samples += 1
	_observer_total += observer_usec
	_observer_max = maxi(_observer_max, observer_usec)

func _sample_frame(ms: float) -> void:
	elapsed += ms * 0.001
	_last_frame_ms = ms
	_frame_interval_peak = maxf(_frame_interval_peak,ms)
	if _manual_duration > 0: _manual_histogram.push(ms)
	frame.push(ms)
	if _context.phase == "play" and _context.scene != "benchmark": _steady_frames.push(ms)
	_current.frames.push(ms)
	rolling_frames[rolling_index] += 1
	rolling_time[rolling_index] += ms
	if ms > Detector.THRESHOLDS[0]:
		var i := 0
		for limit in Detector.THRESHOLDS:
			if ms <= limit: break
			_thresholds[i] += 1
			i += 1
	var state := _detector.observe(ms, elapsed, _target_fps, fps if fps > 0 else _target_fps)
	match state:
		1:
			_stutters += 1
			_current.stutters += 1
			_event = {"event_id":_stutters,"start_frame_id":frame.frames,"window_state":"active","t":maxf(0.0,elapsed-ms*0.001), "utc":Time.get_datetime_string_from_system(true)+"Z", "location":_context.location,
				"phase":_context.phase,"profile":_context.profile,"scene":_context.scene,"action":_context.action,"game_minute_of_day":_context.get("game_minute_of_day"),"night_factor":_context.get("night_factor"),"frames":0,
				"peak_ms":0.0, "metrics":{}, "stamps":_event_ring.duplicate(), "sample_age_ms":null}
			_event_pre = _recent_points(float(_event.t)-10.0,float(_event.t))
			_update_event(ms)
		2: _update_event(ms)
		3: _finish_event(false)

func _update_event(ms: float) -> void:
	if _event.is_empty(): return
	_event.frames += 1
	_event.end_frame_id = frame.frames
	_event.severity = _detector.severity
	_event.sustained = bool(_event.get("sustained",false)) or _detector.sustained
	if ms <= _event.peak_ms: return
	_event.peak_ms = ms
	_event.peak_frame_id = frame.frames
	_event.metrics = _snap.duplicate()
	_event.metrics.frame_ms = ms
	_event.metrics.resources = _scope_frame[8] > 0 or _scope_frame[16] > 0 or _scope_frame[18] > 0
	_event.sample_age_ms = (Time.get_ticks_usec() - _last_sample_usec) / 1000.0 if _last_sample_usec > 0 else null
	_event.evidence = _frame_scopes()

func _finish_event(truncated: bool) -> void:
	if _event.is_empty(): return
	_event.duration_ms = maxf(float(_event.peak_ms), 1000.0 * (_detector.last_bad - float(_event.t)))
	_event.end_t = _detector.last_bad
	_event.window_state = "pending"
	_event.truncated = truncated
	_classify(_event)
	_event.pre_cache = _event_pre
	_event_pre = []
	_pending_events.append(_event)
	_event = {}
	if _pending_events.size() >= MAX_EVENTS: _complete_windows(true)

func _classify(event: Dictionary) -> void:
	var m: Dictionary = event.metrics
	var s: Dictionary = event.evidence
	var reason := "Неопределённая причина"
	var confidence := "низкая"
	var limit := minf(16.7, float(event.peak_ms) * 0.40)
	# Choose the strongest measured frame-local scope, not the first label
	# exceeding a threshold. Nested scopes overlap; never sum them. Prefer a
	# specific child only when it accounts for most of its containing scope.
	var candidates := {
		"autosave":"Сохранение", "save":"Сохранение", "save_snapshot":"Снимок сохранения",
		"save_main_thread_wait":"Ожидание записи", "world_load":"Загрузка мира", "resource_load":"Загрузка ресурсов",
		"resource_wait":"Ожидание ресурсов", "scene_instantiate":"Создание сцены", "scene_attach":"Подключение сцены",
		"world_restore":"Восстановление мира", "navigation_initialize":"Подготовка навигации",
		"pathfinding":"Навигация NPC", "npc_ai":"Симуляция NPC", "npc_visual":"Визуализация NPC",
		"npc_visual_create":"Создание модели NPC", "economy":"Вероятное ограничение CPU: экономика",
		"ui":"Обновление интерфейса", "physics":"Физика", "shader_warmup":"Подготовка шейдеров",
		"scene_cleanup":"Освобождение сцены", "transition":"Переход", "transport":"Транспорт",
		"lighting":"Освещение", "animation":"Анимации"
	}
	var best_scope := ""
	var best_us := limit*1000.0
	for key in candidates:
		var value := float(s.get(key,0.0))
		if value >= best_us:
			best_scope=key;best_us=value
	if not best_scope.is_empty():
		for pair in [["npc_ai","pathfinding"],["npc_visual","npc_visual_create"],["autosave","save_snapshot"],["autosave","save_main_thread_wait"],["save","save_snapshot"],["save","save_main_thread_wait"],["world_load","scene_attach"],["world_load","scene_instantiate"]]:
			if best_scope==pair[0] and float(s.get(pair[1],0.0)) >= best_us*0.65:
				best_scope=pair[1];best_us=float(s[best_scope]);break
		reason=candidates[best_scope]
		confidence="средняя"
		event.scope_id=best_scope
		event.reason_scope_us=best_us
	if reason == "Неопределённая причина":
		if int(m.get("thermal_status") if m.get("thermal_status") != null else -1) >= 3: reason = "Возможный перегрев"
		elif m.get("low_memory") == true: reason = "Возможная нехватка памяти"
		elif m.get("physics_ms") != null and float(m.physics_ms) >= float(event.peak_ms) * 0.55: reason = "Физика"
		elif m.get("render_gpu_ms") != null and float(m.render_gpu_ms) >= float(event.peak_ms) * 0.7: reason = "Вероятное ограничение GPU"
		elif (m.get("process_ms") != null and float(m.process_ms) >= float(event.peak_ms) * 0.7) or (m.get("render_cpu_ms") != null and float(m.render_cpu_ms) >= float(event.peak_ms) * 0.7): reason = "Вероятное ограничение CPU"
	event.reason = reason
	event.confidence = confidence
	event.cause_status = "probable" if confidence == "средняя" else ("possible" if reason != "Неопределённая причина" else "unknown")
	event.event_kind = "load_delay" if event.phase in ["startup","loading","transition"] else ("stall" if float(event.peak_ms) > 100.0 else ("sustained" if event.sustained else ("microstutter" if float(event.peak_ms)> 41.7 else "long_frame")))

func _frame_scopes(per_frame: bool = true) -> Dictionary:
	var result := {}
	var data := _scope_frame if per_frame else _scope_usec
	for k in SCOPES.size():
		if data[k] > 0: result[str(SCOPES[k])] = data[k]
	return result

func _poll(now: int) -> void:
	var previous_phase: String = _context.phase
	var ctx := _scene_context()
	if now < _force_until:
		ctx.phase = _forced_phase
		ctx.location = "Переход" if _forced_phase == "transition" else ("Запуск" if _forced_phase == "startup" else "Загрузка")
	elif get_tree().paused:
		ctx.phase = "pause"
		ctx.location = "Пауза"
	if ctx.phase != previous_phase or ctx.location != _context.location or ctx.profile != _context.profile:
		_finish_event(true)
		_detector.reset()
	var scopes := _frame_scopes(false)
	_apply_context(ctx)
	var view = ctx.get("viewport")
	_set_viewport(view if is_instance_valid(view) else _root_view)
	var cap := Engine.max_fps
	if now >= _next_display:
		_next_display = now + DISPLAY_USEC
		_display_refresh = DisplayServer.screen_get_refresh_rate()
		_display_vsync = int(DisplayServer.window_get_vsync_mode())
	var vsync := _display_vsync
	var hz := _display_refresh
	_target_fps = maxi(1, mini(cap if cap > 0 else 240, roundi(hz) if hz > 0 and vsync != 0 else (cap if cap > 0 else 60)))
	if _worker.is_started() and not _worker.is_alive():
		_memory = _worker.wait_to_finish()
	if now >= _next_memory and not _worker.is_started():
		_next_memory = now + 5000000
		_worker.start(Android.sample)
	var count := 0
	var ms := 0.0
	for i in rolling_frames.size():
		count += rolling_frames[i]
		ms += rolling_time[i]
	fps = float(count) * 1000.0 / ms if ms > 0.0 else 0.0
	rolling_index = (rolling_index + 1) % rolling_frames.size()
	rolling_frames[rolling_index] = 0
	rolling_time[rolling_index] = 0
	var markers: Array[String] = []
	for item in _event_ring:
		if int(item.get("frame_id",-1)) <= int(_snap.get("frame_id",-1)): continue
		var marker_type := str(item.type)
		if marker_type in ["autosave","load_world","load_resources","switch_location"] and not markers.has(marker_type): markers.append(marker_type)
	if scopes.has("npc_visual_create"): markers.append("npc_visual_create")
	if _frame_interval_peak > 100.0: markers.append("heavy_operation")
	var thermal: Variant = _memory.get("thermal_status")
	if thermal != null and _last_thermal != thermal:
		if _last_thermal != null: markers.append("thermal_change")
		_last_thermal = thermal
	_aggregate_id += 1
	_last_sample_usec = Time.get_ticks_usec()
	var point := {"frame_id":frame.frames,"sample_frame_id":frame.frames,"sample_usec":_last_sample_usec,"sample_age_ms":0.0,"aggregate_id":_aggregate_id,"metric_source":"Godot last published counters; engine frame ID unavailable","t":elapsed, "fps":fps if count >= 2 else null, "frame_ms":_frame_interval_peak if _frame_interval_peak > 0 else null, "instant_frame_ms":_last_frame_ms if frame.frames > 0 else null,
		"location":_context.location,"phase":_context.phase,"scene":_context.scene,"action":_context.action,"profile":_context.profile,
		"game_minute_of_day":_context.get("game_minute_of_day"),"night_factor":_context.get("night_factor"),
		"draw_calls":null, "objects":null, "primitives":null, "gpu_bytes":null, "render_cpu_ms":null,"render_gpu_ms":null,
		"refresh_hz":hz if hz > 0.0 else null,"fps_cap":cap,"vsync":vsync,"target_fps":_target_fps,
		"renderer":_device.get("renderer"), "stutters":_stutters,
		"process_ms":Android.positive_or_null(1000.0 * Performance.get_monitor(Performance.TIME_PROCESS)),
		"physics_ms":Android.positive_or_null(1000.0 * Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)),
		"scope_us":scopes,"markers":markers}
	_frame_interval_peak = 0.0
	for k in ["route_catalog_hits","route_catalog_active","npc_budget_deferred","npc_creation_spent_usec","presentation_goal_hits","presentation_goal_misses","presentation_goal_entries","legacy_models_retired","legacy_glow_retired","npc_registry","npc_active","npc_visible","npc_navigation","npc_animated","npc_simplified","npc_home","npc_sleep","npc_work","npc_outside","npc_nearby","npc_pooled","npc_pending_visual","npc_prewarm_failed","npc_in_transport","npc_named_visible","npc_batched_visible"]:
		point[k] = ctx.get(k)
	if ctx.get("adaptive_render") is Dictionary:
		var adaptation: Dictionary = ctx.adaptive_render
		for key in ["enabled","scale","reason","changes"]: point["adaptive_"+key] = adaptation.get(key)
	if ctx.get("autosave_diagnostics") is Dictionary: point.autosave_diagnostics = ctx.autosave_diagnostics.duplicate()
	if ctx.get("resource_diagnostics") is Dictionary: point.resource_diagnostics = ctx.resource_diagnostics.duplicate()
	# Whitelist device details. Never copy full game state, networking or chats.
	for k in ["pss_bytes","pss_source","rss_bytes","rss_source","available_memory_bytes","memory_source","low_memory","thermal_status","godot_static_bytes","total_memory_bytes","sampled_at_usec","diagnostic_unavailable"]:
		point[k] = _memory.get(k)
	if not _headless and is_instance_valid(_measured):
		point.merge(Android.sample_viewport_timing(_measured), true)
		point.draw_calls = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		point.objects = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		point.primitives = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if _device.get("renderer") in ["mobile","forward_plus"]:
			var viewport_rid := _measured.get_viewport_rid()
			point.shadow_primitives = RenderingServer.viewport_get_render_info(viewport_rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			point.shadow_draw_calls = RenderingServer.viewport_get_render_info(viewport_rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		point.gpu_bytes = Android.positive_or_null(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
		var size := Vector2i(_measured.get_visible_rect().size * _measured.scaling_3d_scale)
		point.resolution = [size.x,size.y]
		point.viewport = "interior" if _measured != _root_view else "root"
	for metrics in [["pss_peak_bytes","pss_bytes"],["rss_peak_bytes","rss_bytes"],["gpu_peak_bytes","gpu_bytes"]]:
		if point[metrics[1]] != null:
			var bytes := int(point[metrics[1]])
			_current[metrics[0]] = maxi(_current[metrics[0]],bytes)
			_peaks[metrics[0]] = maxi(_peaks[metrics[0]],bytes)
	_commit_scopes()
	_snap = point
	_add_point(point)
	if _manual_duration > 0 and elapsed - _manual_interval >= 1.0:
		_manual_interval = elapsed
		_manual_points.append(point)
	_complete_windows(false)
	if is_instance_valid(_panel):
		_panel.set_photo_suppressed(bool(ctx.get("hide_hud",false)))
		if _panel.mode != "hidden" or _panel.settings_open():
			if now >= _ui_next:
				_ui_cached = frame.summary()
				_ui_next = now + 2000000
			var view_data := _snap.duplicate()
			view_data.merge(_ui_cached)
			_panel.render(view_data)

func _scene_context() -> Dictionary:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("performance_context"):
		return scene.performance_context()
	return {"location":"Главное меню","phase":"menu","profile":"","action":"","scene":"main","npc_registry":176}

func _commit_scopes() -> void:
	if _current.is_empty(): return
	for i in SCOPES.size():
		if _scope_calls[i] == 0: continue
		var key := str(SCOPES[i])
		var row: Dictionary = _current.subsystems.get(key, {"usec":0,"max_usec":0,"calls":0})
		row.usec += _scope_usec[i]
		row.max_usec = maxi(row.max_usec, _scope_max[i])
		row.calls += _scope_calls[i]
		_current.subsystems[key] = row
	_scope_usec.fill(0)
	_scope_max.fill(0)
	_scope_calls.fill(0)

func _apply_context(ctx: Dictionary) -> void:
	_context = ctx.duplicate()
	_context.erase("viewport")
	var key := str([ctx.phase,ctx.location,ctx.profile])
	if key == _context_key: return
	_commit_scopes() # charge work buffered before this boundary to the prior context
	if _contexts.size() >= MAX_CONTEXTS and not _contexts.has(key): key = "other"
	if not _contexts.has(key):
		_contexts[key] = {"location":ctx.location if key != "other" else "Другие",
			"phase":ctx.phase,"profile":ctx.profile,"frames":Frames.new(),"stutters":0,"pss_peak_bytes":0,"rss_peak_bytes":0,"gpu_peak_bytes":0,"subsystems":{}}
	_context_key = key
	_current = _contexts[key]

func _set_viewport(view: Viewport) -> void:
	if _headless or is_instance_valid(_measured) and _measured == view: return
	if is_instance_valid(_measured): Android.configure_viewport_timing(_measured,false)
	_measured = view
	Android.configure_viewport_timing(_measured,true)

func _add_point(point: Dictionary) -> void:
	_recent[_recent_head] = point
	_recent_head = (_recent_head + 1) % HISTORY_SIZE
	_recent_count = mini(_recent_count + 1, HISTORY_SIZE)
	_series_count += 1
	if _bucket.is_empty(): _bucket = point.duplicate()
	elif _bucket.location == point.location and _bucket.phase == point.phase:
		# A downsampled peak cannot be attributed to a different lighting class.
		var before: Variant = _bucket.get("night_factor")
		var after: Variant = point.get("night_factor")
		if before == null or after == null or int(float(before)*4.0) != int(float(after)*4.0):
			_bucket.night_factor = null
			_bucket.game_minute_of_day = null
		if float(point.get("fps",0.0) if point.get("fps") != null else INF) < float(_bucket.get("fps",0.0) if _bucket.get("fps") != null else INF): _bucket.fps = point.fps
		if _bucket.frame_ms == null or point.frame_ms != null and point.frame_ms > _bucket.frame_ms: _bucket.frame_ms = point.frame_ms
	if _series_count >= _series_stride:
		_series.append(_bucket)
		_bucket = {}
		_series_count = 0
	if _series.size() >= 1800:
		var reduced: Array[Dictionary] = []
		for i in range(0, _series.size()-1, 2):
			var a := _series[i]
			var b := _series[i+1]
			if a.frame_ms == null or b.frame_ms != null and b.frame_ms >= a.frame_ms: reduced.append(b)
			else: reduced.append(a)
		_series = reduced
		_series_stride *= 2

func _complete_windows(force: bool) -> void:
	while not _pending_events.is_empty():
		var event: Dictionary = _pending_events.front()
		if not force and elapsed < float(event.end_t) + 10.0: return
		_pending_events.pop_front()
		var before: Array = event.pre_cache
		event.erase("pre_cache")
		var after := _recent_points(float(event.end_t),float(event.end_t)+10.0)
		var during := _recent_points(float(event.t),float(event.end_t))
		var middle: Array[Dictionary] = []
		if during.size() > 100:
			var stride := ceili(during.size()/100.0)
			for i in range(0,during.size(),stride): middle.append(during[i])
		else: middle = during
		event.window = before + middle + after
		var complete := float(event.t) >= 10.0 and elapsed >= float(event.end_t) + 10.0
		event.window_complete = complete and not before.is_empty() and not after.is_empty() and float(before[0].t) <= float(event.t) - 9.2 and float(after[-1].t) >= float(event.end_t) + 9.2
		event.window_state = "complete" if event.window_complete else "truncated"
		if _events.size() >= MAX_EVENTS:
			_retire_event(_events.pop_front())
			_dropped_events += 1
		_events.append(event)

func _retire_event(e: Dictionary) -> void:
	var compact := {}
	for k in ["event_id","t","end_t","utc","frames","location","phase","profile","scene","action","game_minute_of_day","night_factor","peak_ms","duration_ms","severity","reason","confidence","cause_status","event_kind","start_frame_id","peak_frame_id","end_frame_id","sample_age_ms","evidence"]:
		if e.has(k): compact[k]=e[k]
	compact.window_state="metadata_only"
	compact.window_complete=false
	if _retired_event_summaries.size() >= MAX_RETIRED_EVENT_SUMMARIES:
		_retired_event_summaries.pop_front()
		_retired_event_dropped+=1
	_retired_event_summaries.append(compact)

func _recent_points(from: float, to: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for k in range(_recent_count - 1, -1, -1):
		var i := posmod(_recent_head - _recent_count + k, HISTORY_SIZE)
		var point: Dictionary = _recent[i]
		if float(point.t) < from: break
		if float(point.t) < to: result.append(point)
	result.reverse()
	return result

func graph_points(seconds: int) -> Array[Dictionary]:
	if seconds <= 0: return _series.duplicate()
	var result: Array[Dictionary] = []
	# Recent entries are time ordered. Short graph windows must not scan
	# all 1802 samples from a long session on every HUD update.
	var from := elapsed-seconds
	for k in range(_recent_count - 1, -1, -1):
		var i := posmod(_recent_head - _recent_count + k, HISTORY_SIZE)
		var point: Dictionary = _recent[i]
		if float(point.t) < from: break
		result.append(point)
	result.reverse()
	return result

func snapshot() -> Dictionary:
	var data := _snap.duplicate()
	data.merge(frame.summary(), true)
	for k in _peaks: data[k] = _peaks[k] if _peaks[k] > 0 else null
	return data

func _report_events() -> Array[Dictionary]:
	# Never consume pending events on export. Copy editable peak records and
	# only refer to immutable graph points, as the journal serializes in worker.
	var events := _events.duplicate()
	for item in _pending_events:
		var row := item.duplicate()
		row.erase("pre_cache")
		row.window = item.pre_cache + _recent_points(float(item.t),float(item.end_t)+10.0).slice(0,120)
		row.window_complete = false
		events.append(row)
	if not _event.is_empty():
		var row := _event.duplicate()
		row.end_t = _detector.last_bad
		row.duration_ms = maxf(float(row.peak_ms),1000.0*(float(row.end_t)-float(row.t)))
		row.window = _event_pre + _recent_points(float(row.t),float(row.end_t)+0.001).slice(0,120)
		row.window_complete = false
		_classify(row)
		events.append(row)
	return events

func report() -> Dictionary:
	_commit_scopes()
	var locations: Array[Dictionary] = []
	for key in _contexts:
		var s: Dictionary = _contexts[key]
		var row := s.duplicate()
		row.erase("frames")
		row.merge(s.frames.summary())
		row.duration_seconds = s.frames.total / 1000.0
		for k in ["pss_peak_bytes","rss_peak_bytes","gpu_peak_bytes"]:
			if row[k] == 0: row[k] = null
		row.subsystems = s.subsystems.duplicate(true)
		locations.append(row)
	locations.sort_custom(func(a: Dictionary,b: Dictionary): return a.stutters > b.stutters)
	var output := {"schema":1,"session_id":_session_id,"started_at":_started_at,"version":VERSION,
		"version_code":VERSION_CODE,"finalized":false,"ended_at":Time.get_datetime_string_from_system(true)+"Z","duration_seconds":elapsed,"summary":snapshot(),"locations":locations,"series":graph_points(0),"events":_report_events(),"steady_summary":_steady_frames.summary(),"background_seconds":_background_seconds+((Time.get_ticks_usec()-_background_at)/1000000.0 if _background_at>0 else 0.0),
		"sources":SOURCES,"device":_device.duplicate(),"event_count":_stutters,"dropped_events":_dropped_events,
		"retired_event_summaries":_retired_event_summaries.duplicate(),"retired_event_dropped":_retired_event_dropped,
		"thresholds_ms":Detector.THRESHOLDS,"threshold_counts":Array(_thresholds),
		"series_stride":_series_stride,"series_resolution_sec":_series_stride*float(POLL_USEC)/1000000.0,"pending_event_windows":_pending_events.size() + (0 if _event.is_empty() else 1),
		"observer_mean_us":float(_observer_total)/maxi(1,_observer_samples),"observer_max_us":_observer_max,
		"checkpoint_snapshot_ms":_last_checkpoint_ms,"physical_android":null if OS.get_name() == "Android" and not _headless else false}
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	output.build_identity = _build_identity.duplicate()
	output.production_features = _production_features.duplicate()
	if is_instance_valid(scene) and scene.has_method("performance_feature_state"):
		output.production_features.merge(scene.performance_feature_state(),true)
	if is_instance_valid(scene) and scene.has_method("performance_benchmark_report"):
		var result: Dictionary = scene.performance_benchmark_report()
		if not result.is_empty(): output.benchmark = result
	return output

func _checkpoint() -> void:
	if _journal != null and frame.frames > 0:
		var t := Time.get_ticks_usec()
		_journal.queue_snapshot(report())
		_last_checkpoint_ms = float(Time.get_ticks_usec() - t) / 1000.0

func history() -> Array:
	return _journal.history() if _journal != null else []

func clear_history() -> bool:
	if _report_service != null and _report_service.clear() != OK: return false
	_timed_report = {}
	if _journal != null and _journal.clear() != OK: return false
	_manual_duration = 0
	_manual_points.clear()
	_manual_result = ""
	_started_at = Time.get_datetime_string_from_system(true) + "Z"
	_session_id = "%020d-%015d" % [int(Time.get_unix_time_from_system()*1000.0), OS.get_process_id()]
	frame = Frames.new()
	_steady_frames = Frames.new()
	_background_seconds = 0.0
	_aggregate_id = 0
	_ui_cached = {}
	_ui_next = 0
	_stutters = 0
	_dropped_events = 0
	_retired_event_dropped = 0
	_retired_event_summaries.clear()
	_thresholds.fill(0)
	_contexts.clear()
	_current = {}
	_context_key = ""
	_apply_context(_context)
	_detector.reset()
	_event_ring.clear()
	_event.clear()
	_event_pre.clear()
	_pending_events.clear()
	_events.clear()
	_series.clear()
	_series_stride = 1
	_series_count = 0
	_bucket = {}
	_recent.fill({})
	_recent_head = 0
	_recent_count = 0
	_last = 0
	_last_frame_ms = 0.0
	_frame_interval_peak = 0.0
	_next_poll = 0
	_next_checkpoint = 30.0
	elapsed = 0.0
	fps = 0.0
	rolling_frames.fill(0)
	rolling_time.fill(0.0)
	_scope_frame.fill(0)
	_scope_usec.fill(0)
	_scope_max.fill(0)
	_scope_calls.fill(0)
	_observer_samples = 0
	_observer_total = 0
	_observer_max = 0
	for k in _peaks: _peaks[k] = 0
	_snap.clear()
	return true


# Public UI uses one asynchronously generated HTML file. Journal JSON remains internal.
func report_sessions() -> Array:
	var rows: Array = []
	if not _timed_report.is_empty():
		rows.append({"session_id":"timed","started_at":_timed_report.started_at,"version":VERSION,
			"duration_seconds":_timed_report.duration_seconds,"summary":_timed_report.summary,"stutters":_timed_report.event_count})
	for row in history():
		if str(row.get("session_id")) != _session_id:
			rows.append(row)
	return rows

func request_html_report(session_id: String = "current") -> bool:
	if _report_service == null or _report_service.status().get("busy",false): return false
	var start := Time.get_ticks_usec()
	if session_id == "current":
		var data := report()
		data.export_snapshot_ms = (Time.get_ticks_usec()-start)/1000.0
		_tag_export()
		return _report_service.request(data)
	if session_id == "timed":
		if _timed_report.is_empty(): return false
		_tag_export()
		return _report_service.request(_timed_report)
	var rows := report_sessions()
	if session_id == "last":
		for row in rows:
			if row.session_id != "timed":
				session_id = row.session_id
				break
	if _journal == null: return false
	for row in rows:
		if row.session_id == session_id and session_id != "timed":
			# The journal owns validated IDs; disk read is on the report worker.
			_tag_export()
			return _report_service.request({},_journal.session_path(session_id))
	return false

func report_status() -> Dictionary:
	return _report_service.status() if _report_service != null else {}

func request_save_report() -> bool:
	return _report_service != null and _report_service.save_public()

func open_html_report() -> bool:
	return _report_service != null and _report_service.open()

func share_html_report() -> bool:
	return _report_service != null and _report_service.share()

func report_history() -> Array:
	return _report_service.history() if _report_service != null else []

func select_html_report(path: String) -> bool:
	return _report_service != null and _report_service.select(path)

func report_json() -> String:
	_tag_export()
	return _exporter.json_text(report()) if _exporter != null else JSON.stringify(report())

func export_report(format: String) -> String:
	_tag_export()
	return _exporter.save_report(report(),format) if _exporter != null else ""

func export_last_report(format: String) -> String:
	if _journal == null or _exporter == null: return ""
	for item in _journal.history():
		if item.session_id == _session_id: continue
		var data: Dictionary = _journal.load_session(str(item.session_id))
		if not data.is_empty(): return _exporter.save_report(data,format)
	return ""

func export_event_report() -> String:
	if _exporter == null: return ""
	_tag_export()
	var data := report()
	data.series = []
	return _exporter.save_report(data,"json")

func share_report(path: String = "") -> bool:
	if path.is_empty(): path = export_report("html")
	return not path.is_empty() and _exporter.share_report(path) == OK

func open_settings() -> void:
	if is_instance_valid(_panel): _panel.open_settings()

func start_duration(minutes: int) -> bool:
	if _manual_duration > 0 or minutes not in [1,5,15,30,60] or _memory.get("critical",false): return false
	_manual_duration = minutes * 60
	_manual_start = elapsed
	_manual_interval = elapsed - 1.0
	_manual_started_at = Time.get_datetime_string_from_system(true)+"Z"
	_manual_result = ""
	_manual_histogram = Frames.new()
	_manual_points = []
	return true

func duration_state() -> Dictionary:
	return {"running":_manual_duration > 0,"seconds_left":maxi(0,ceili(_manual_duration-(elapsed-_manual_start))),"result":_manual_result}

func stop_duration() -> void:
	if _manual_duration > 0: _finish_duration("Замер остановлен.")

func _finish_duration(note: String) -> void:
	_manual_duration = 0
	var data := report()
	var timed_events: Array[Dictionary] = []
	for event in data.events:
		if float(event.t) >= _manual_start: timed_events.append(event)
	data.session_id = _session_id + "-sample" # manual export is not a journal entry
	data.started_at = _manual_started_at
	data.finalized = true
	data.duration_seconds = maxf(0.0, elapsed - _manual_start)
	data.series = _manual_points
	data.summary = _manual_histogram.summary()
	data.locations = [] # no session-wide location numbers in a timed export
	data.events = timed_events
	data.retired_event_summaries = data.retired_event_summaries.filter(func(e): return float(e.t)>=_manual_start)
	var retained: int = timed_events.size()+data.retired_event_summaries.size()
	data.event_count = retained if _retired_event_dropped == 0 else null
	if _retired_event_dropped > 0: data.event_count_lower_bound=retained
	data.dropped_events = data.retired_event_summaries.size() if _retired_event_dropped == 0 else null
	data.retired_event_dropped = null # evictions beyond compact capacity are session-wide
	data.pending_event_windows = timed_events.filter(func(e): return e.window_state in ["active","pending"]).size()
	data.erase("steady_summary")
	data.erase("threshold_counts")
	data.series_stride = 2
	data.series_resolution_sec = 1.0
	data.timeline_offset = _manual_start
	for i in data.series.size():
		var entry: Dictionary = data.series[i].duplicate()
		entry.t -= _manual_start
		data.series[i] = entry
	for i in data.retired_event_summaries.size():
		var compact: Dictionary = data.retired_event_summaries[i].duplicate()
		compact.t -= _manual_start
		compact.end_t -= _manual_start
		data.retired_event_summaries[i] = compact
	for i in data.events.size():
		var event: Dictionary = data.events[i].duplicate(true)
		event.t -= _manual_start
		event.end_t -= _manual_start
		for point in event.window: point.t -= _manual_start
		for point in event.stamps: point.t -= _manual_start
		data.events[i] = event
	_manual_points = []
	_timed_report = data
	_manual_result = note + " Выберите завершённый замер для создания HTML."
	if request_html_report("timed"):
		_manual_result = note + " Формируется HTML-отчёт."

func settings_open() -> bool:
	return is_instance_valid(_panel) and _panel.settings_open()

func close_settings() -> bool:
	if not settings_open(): return false
	_panel.close_settings()
	return true

func set_photo_suppressed(value: bool) -> void:
	if is_instance_valid(_panel): _panel.set_photo_suppressed(value)


func _tag_export() -> void:
	_mark(&"telemetry_export")
	if _context.phase == "menu": return
	_finish_event(true)
	_detector.reset()
	var context := _context.duplicate()
	context.phase = "telemetry"
	context.location = "Экспорт статистики"
	_apply_context(context)
