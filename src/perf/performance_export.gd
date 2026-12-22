extends RefCounted
## Telemetry reports are local and inert. Explicit Android Share uses the owning
## package's existing read-only FileProvider grant for only the selected export.

const ROOT := "user://performance/exports"
const MAX_EXPORT_BYTES := 32 * 1024 * 1024
const MAX_EXPORT_FILES := 12
const MAX_POINTS := 16384
const MAX_EVENTS := 600
const MAX_RETIRED_EVENT_SUMMARIES := 2048
const MAX_LOCATIONS := 384
const MAX_EVENT_CONTEXT := 160
const MIB := 1048576.0
const LAB_QUALITY := ["textures","detail","shadow_map","shadow_distance","lights","reflection","aa","ao","post","scale","far","cap"]
const LAB_ASSETS := ["street","house","cafe","cafe_inner","bus","bus_inner","taxi","taxi_inner","actor","face","apartment","living","kitchen","bedroom","bathroom","setting","hands","hair","actor_front","actor_profile","actor_angle","actor_full","actor_hair","actor_hands","taxi_front","taxi_side","taxi_rear","taxi_wheel","taxi_lights","taxi_driver","taxi_passenger","apartment_overview","apartment_eye","apartment_detail"]
const METRIC_KEYS := [
	"t", "reason_scope_us", "game_minute_of_day", "night_factor", "fps", "fps_now", "mean_fps", "min_fps", "max_fps", "frame_ms", "instant_frame_ms", "mean_frame_ms", "max_frame_ms", "low_1", "low_01",
	"p50", "p95", "p99", "p999", "p50_ms", "p95_ms", "p99_ms", "p999_ms", "frames", "samples", "count", "frame_count",
	"render_cpu_ms", "render_gpu_ms", "process_ms", "physics_ms", "physics_process_ms", "draw_calls", "objects", "primitives", "shadow_primitives", "shadow_draw_calls", "adaptive_enabled", "adaptive_scale", "adaptive_reason", "adaptive_changes",
	"route_catalog_hits", "route_catalog_active", "npc_budget_deferred", "npc_creation_spent_usec", "presentation_goal_hits", "presentation_goal_misses", "presentation_goal_entries", "legacy_models_retired", "legacy_glow_retired", "npc_registry", "npc_active", "npc_visible", "npc_navigation", "npc_animated", "npc_simplified", "npc_animation", "npc_home", "npc_sleep", "npc_work", "npc_outside", "npc_nearby", "npc_pooled", "npc_pending_visual", "npc_prewarm_failed", "npc_in_transport", "npc_named_visible", "npc_batched_visible",
	"godot_bytes", "godot_static_bytes", "pss_bytes", "rss_bytes", "gpu_bytes", "gpu_memory_bytes", "available_memory_bytes",
	"pss_peak_bytes", "rss_peak_bytes", "gpu_peak_bytes", "thermal_status", "thermal", "real_refresh_hz", "refresh_hz", "fps_cap", "vsync",
	"renderer", "renderer_driver", "driver", "profile", "render_width", "render_height", "render_size", "render_scale",
	"viewport", "resolution", "screen_px", "resources", "low_memory", "loading", "pss_source", "rss_source", "memory_source", "gpu_memory_source", "stutters", "target_fps", "target_budget_ms",
	"duration_ms", "duration_seconds", "dropped_events", "series_resolution_sec", "frame_id", "sample_frame_id", "sample_usec", "monotonic_usec", "aggregate_id", "sample_age_ms", "physical_memory_bytes", "total_memory_bytes", "npc_decorative", "warmup_max_frame_ms", "camera_switch_cpu_ms", "second", "stage", "target", "scale", "model_version", "markers", "sampled_at_usec", "temperature_c", "process_cpu_ms", "gpu_utilization_pct", "vulkan_supported", "critical", "diagnostic_reasons", "diagnostic_unavailable", "autosave_diagnostics", "resource_diagnostics",
]
const CONTEXT_KEYS := ["location", "phase", "scene", "action", "profile", "tag", "label", "kind", "name", "reason",
	"confidence", "peak_ms", "severity", "start_t", "end_t", "duration_ms", "peak_frames", "observed_frames", "sample_age_ms",
	"render_target", "loading", "fps_below_30", "time", "cpu_ms", "gpu_ms", "ts", "resource_loading", "type", "utc", "sustained", "truncated", "window_complete", "window_state", "event_id", "start_frame_id", "peak_frame_id", "end_frame_id", "category", "reason_status", "scope_id", "metric_source", "cause_status", "event_kind"]
const DEVICE_KEYS := ["model", "device_model", "manufacturer", "os", "android", "os_version", "android_version", "processor",
	"gpu", "gpu_name", "driver", "cpu", "cpu_name", "cpu_threads", "cpu_count", "adapter", "renderer", "total_memory_bytes", "physical_memory_bytes", "mobile_vulkan", "vulkan", "resolution", "screen_px", "platform", "version"]
const SUBSYSTEM_KEYS := ["npc_ai", "npc", "ai", "pathfinding", "npc_routes", "npc_animation", "economy", "needs", "physics", "animation",
	"animations", "transport", "lighting", "resources", "resource_load", "loading", "spawn", "despawn", "object_create", "object_delete", "save",
	"autosave", "ui", "network", "transition", "textures", "texture_load", "shader_compile", "shader", "telemetry_memory", "npc_visual", "world_load", "save_snapshot", "save_serialize", "save_compress", "save_checksum", "save_write", "save_flush", "save_atomic_replace", "save_backup", "save_validation", "save_main_thread_wait", "save_total", "resource_request", "resource_wait", "resource_ready", "scene_instantiate", "scene_attach", "world_restore", "npc_initialize", "npc_visual_create", "animation_initialize", "navigation_initialize", "shader_warmup", "scene_cleanup"]
const JOB_KEYS := ["domestic_submitted", "domestic_completed", "domestic_errors", "domestic_prepare_us", "domestic_worker_us", "location_submitted", "location_completed", "location_errors", "location_prepare_us", "location_worker_us", "active", "queued", "coalesced", "errors", "completed", "cancelled", "job_elapsed_us", "wait_us", "main_thread_wait_us", "active_tasks", "queue_size", "loaded_bytes", "objects_created", "requests", "ready", "waiting", "loaded", "load_count", "budget_usec", "resource_count", "wait_usec", "elapsed_usec", "load_usec"]
const MARKERS := ["save", "autosave", "load_world", "load_resources", "switch_location", "npc_visual_create", "thermal_change", "heavy_operation"]
const MIME := {"json": "application/json", "csv": "text/csv", "html": "text/html", "txt": "text/plain", "zip": "application/zip"}
const CHARTS := [
	["fps", "FPS", "кадр/с", 1.0, "#34d399"],
	["frame_ms", "Время кадра", "мс", 1.0, "#fbbf24"],
	["render_cpu_ms", "CPU Render Time", "мс", 1.0, "#93c5fd"],
	["render_gpu_ms", "GPU Render Time", "мс", 1.0, "#c4b5fd"],
	["pss_bytes", "Память процесса PSS", "МиБ", MIB, "#f9a8d4"],
	["gpu_bytes", "Учёт памяти GPU", "МиБ", MIB, "#67e8f9"],
	["npc_active", "Активные NPC", "шт.", 1.0, "#a3e635"],
	["draw_calls", "Draw Calls", "шт.", 1.0, "#fed7aa"],
	["shadow_primitives", "Примитивы теневого прохода (viewport)", "шт.", 1.0, "#fca5a5"],
	["adaptive_scale", "Адаптивный масштаб 3D", "%", 100.0, "#f0abfc"],
]
const METRIC_NAMES := {
	"game_minute_of_day":"Игровые минуты суток (0–1439)", "night_factor":"Фактор ночи (0–1)", "fps": "FPS", "fps_now": "Текущий FPS", "mean_fps": "Средний FPS", "min_fps": "Минимальный FPS", "max_fps": "Максимальный FPS", "samples": "Измерено кадров", "max_frame_ms": "Макс. время кадра, мс", "stutters":"Просадки", "low_1": "1% Low", "low_01": "0,1% Low",
	"p50": "P50, мс", "p95": "P95, мс", "p99": "P99, мс", "p999": "P99.9, мс", "frame_ms": "Время кадра, мс",
	"render_cpu_ms": "CPU Render Time, мс", "render_gpu_ms": "GPU Render Time, мс", "process_ms": "Process Time, мс",
	"physics_ms": "Physics Process Time, мс", "draw_calls": "Draw Calls", "objects": "Объекты", "primitives": "Примитивы",
	"npc_registry": "NPC в реестре", "npc_active": "Активные NPC", "npc_visible": "Отображаемые NPC (до отсечения)", "npc_navigation": "NPC с навигацией",
	"npc_animated": "NPC с анимацией", "npc_animation": "NPC с анимацией", "npc_simplified": "Упрощённые NPC (см. источник)",
	"npc_home":"Дома", "npc_sleep":"Спят", "npc_work":"Работают", "npc_outside":"На улице или в пути",
	"npc_nearby":"Кандидаты поблизости", "npc_pooled":"Риги в пуле", "npc_pending_visual":"Временные модели",
	"npc_prewarm_failed":"Неудачные ключи подготовки", "npc_in_transport":"В транспорте (счётчик недоступен)",
	"npc_named_visible":"Именованные пешеходы", "npc_batched_visible":"Пакетные модели",
	"pss_bytes": "PSS, байт", "rss_bytes": "RSS, байт", "gpu_bytes": "Учёт GPU, байт", "available_memory_bytes": "Доступная память, байт",
	"godot_static_bytes": "Godot Memory, байт", "thermal_status": "Термальный статус", "fps_cap": "Лимит FPS",
	"refresh_hz": "Дисплей, Гц", "vsync": "VSync", "renderer": "Рендерер", "profile": "Графический профиль",
}

static func safe_report(raw: Dictionary) -> Dictionary:
	var result := _flat(raw, ["schema", "schema_version", "session_id", "version", "version_code", "started_at", "ended_at",
		"duration_seconds", "event_count", "event_count_lower_bound", "dropped_events", "retired_event_dropped", "series_resolution_sec", "series_stride", "timeline_offset", "pending_event_windows",
		"target_fps", "observer_mean_us", "observer_max_us", "checkpoint_snapshot_ms", "export_snapshot_ms", "physical_android", "background_seconds", "snapshot_at", "finalized"])
	for key in ["thresholds_ms", "threshold_counts"]:
		if raw.get(key) is Array:
			var numbers: Array = []
			for value in raw[key].slice(0, 8):
				if (value is int or value is float) and is_finite(float(value)): numbers.append(value)
			result[key] = numbers
	result["build_identity"] = _flat(raw.get("build_identity"), ["source_commit","ci_run","version","version_code"])
	result["production_features"] = _flat(raw.get("production_features"), ["engine","production_graphics","graphics_cli","android_runtime","hardware_attested","professional_city_active","resource_retirement","presentation_cache","route_catalog_active","npc_creation_budget"])
	result["summary"] = _point(raw.get("summary"), METRIC_KEYS + CONTEXT_KEYS)
	result["steady_summary"] = _point(raw.get("steady_summary"), METRIC_KEYS + CONTEXT_KEYS)
	result["device"] = _point(raw.get("device"), DEVICE_KEYS + METRIC_KEYS)
	result["sources"] = _scrub_map(raw.sources, METRIC_KEYS + DEVICE_KEYS + ["scope_us", "shader_compile", "texture_load"]) if raw.get("sources") is Dictionary else {}
	result["series"] = _rows(raw.get("series"), METRIC_KEYS + CONTEXT_KEYS, MAX_POINTS)
	result["events"] = _rows(raw.get("events"), METRIC_KEYS + CONTEXT_KEYS, MAX_EVENTS, true)
	if raw.get("retired_event_summaries") is Array:
		result["retired_event_summaries"] = _rows(raw.retired_event_summaries, METRIC_KEYS + CONTEXT_KEYS, MAX_RETIRED_EVENT_SUMMARIES, true)
	result["locations"] = _rows(raw.get("locations"), METRIC_KEYS + CONTEXT_KEYS, MAX_LOCATIONS)
	if raw.get("benchmark") is Dictionary:
		var lab: Dictionary = raw.benchmark
		result["benchmark"] = _flat(lab, ["duration_seconds","state","warmup_s","warmup_seconds","camera_switches","profile","sample_limit","route","plan","route_id","plan_id","measured_seconds","scenario","camera","scene_count","device_scope","stepped_gpu"])
		result.benchmark["device"] = _point(lab.get("device"), DEVICE_KEYS + METRIC_KEYS)
		result.benchmark["summary"] = _point(lab.get("summary"), METRIC_KEYS + CONTEXT_KEYS)
		result.benchmark["locations"] = _rows(lab.get("locations"), METRIC_KEYS + CONTEXT_KEYS, MAX_LOCATIONS)
		result.benchmark["series"] = _rows(lab.get("series"), METRIC_KEYS + CONTEXT_KEYS, MAX_POINTS)
		if lab.get("route") is Array or lab.get("route") is PackedStringArray:
			result.benchmark["route"] = []
			for id in lab.route.slice(0, 200):
				if id is String and id in LAB_ASSETS: result.benchmark.route.append(id)
		if lab.get("plan") is Dictionary:
			var plan: Dictionary = lab.plan
			result.benchmark["plan"] = _flat(plan, ["version","start_scene","start_time","lamp","preset","duration_seconds","scenario","camera","warmup_seconds"])
			for pair in [["quality",LAB_QUALITY],["load",["house","bus","actor"]]]:
				if plan.get(pair[0]) is Dictionary: result.benchmark.plan[pair[0]] = _flat(plan[pair[0]],pair[1])
			var timing_keys := LAB_ASSETS.duplicate()
			for asset in LAB_ASSETS:
				for gen in [481,482,483]: timing_keys.append("%d_%s"%[gen,asset])
			if plan.get("asset_load_ms") is Dictionary:
				result.benchmark.plan.asset_load_ms = _flat(plan.asset_load_ms,timing_keys)
	return result

static func json_text(report: Dictionary) -> String:
	return JSON.stringify(safe_report(report), "\t", false)

static func build_csv(report: Dictionary) -> String:
	return csv_text(report)

static func csv_text(raw: Dictionary) -> String:
	var report := safe_report(raw)
	var fields: Array = ["row_type", "version", "session_id", "event_t", "metric_key", "metric_source", "scope_us", "subsystems"] + METRIC_KEYS + CONTEXT_KEYS
	var unique := []
	for field in fields:
		if not unique.has(field):
			unique.append(field)
	var lines := PackedStringArray([_csv_line(unique)])
	_append_csv(lines, unique, "summary", report.summary, report)
	_append_csv(lines, unique, "steady_summary", report.steady_summary, report)
	_append_csv(lines, unique, "device", report.device, report)
	for name in report.sources:
		_append_csv(lines, unique, "source", {"metric_key":name, "metric_source":report.sources[name]}, report)
	for type in ["series", "locations", "events"]:
		for item in report[type]:
			var data: Dictionary = item
			if type == "events":
				# Preserve last sampled counters, but event peak and context take precedence.
				data = item.get("metrics", {}).duplicate()
				data.merge(item, true)
				if item.has("evidence"): data["scope_us"] = item.evidence
			_append_csv(lines, unique, type, data, report)
			if type == "events":
				for field in ["window", "stamps"]:
					for point in item.get(field, []):
						_append_csv(lines, unique, "event_" + field, point, report, item.get("t"))
	return "\ufeff" + "\r\n".join(lines) + "\r\n"

static func _append_csv(lines: PackedStringArray, fields: Array, type: String, item: Dictionary, report: Dictionary, anchor: Variant = null) -> void:
	var line := []
	for field in fields:
		var value: Variant
		match field:
			"row_type": value = type
			"version", "session_id": value = report.get(field)
			"event_t": value = anchor
			_: value = item.get(field)
		if value is Array or value is Dictionary:
			value = JSON.stringify(value)
		line.append(value)
	lines.append(_csv_line(line))

static func build_html(report: Dictionary) -> String:
	return html_text(report)

# The full sanitized snapshot is embedded independently of SVG downsampling.
# Only the explicit telemetry allowlist enters this document, not game state.
const JSON_OPEN := "<script type='application/json' id='citychronicle-session'>"
const JSON_CLOSE := "</script></section></main></body></html>"
const MOBILE_COMPRESS_BYTES := 4 * 1024 * 1024
const DENSE_ENCODING := "gzip+base64"
const SUMMARY_FIELDS := ["mean_fps", "min_fps", "max_fps", "low_1", "low_01", "p50", "p95", "p99", "p999", "max_frame_ms", "samples", "stutters"]

static func html_text(raw: Dictionary) -> String:
	var report := safe_report(raw)
	var prefix := _html_sections(report)
	var plain := _json_for_html(report)
	if plain.length() + prefix.length() < (MOBILE_COMPRESS_BYTES >> 2):
		return prefix + plain + JSON_CLOSE
	var bytes := plain.to_utf8_buffer()
	if prefix.to_utf8_buffer().size() + bytes.size() >= MOBILE_COMPRESS_BYTES:
		var packed := _pack_dense(bytes)
		if not packed.is_empty() and packed.length() < bytes.size(): return prefix + packed + JSON_CLOSE
	return prefix + plain + JSON_CLOSE

static func write_html(raw: Dictionary, path: String) -> Error:
	# Safe on a single worker with an immutable detached snapshot. The caller
	# owns the temporary file and its atomic promotion/cleanup.
	var report := safe_report(raw)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	var prefix := _html_sections(report)
	var ok := file.store_string(prefix)
	var payload_start := file.get_position()
	var first := true
	if ok: ok = file.store_string("{")
	for key in report:
		if not ok: break
		ok = file.store_string(("" if first else ",") + _json_for_html(key) + ":")
		first = false
		if not ok: break
		var value: Variant = report[key]
		if value is Array:
			ok = file.store_string("[")
			for index in value.size():
				if not ok: break
				ok = file.store_string(("" if index == 0 else ",") + _json_for_html(value[index]))
			if ok: ok = file.store_string("]")
		else:
			ok = file.store_string(_json_for_html(value))
	if ok: ok = file.store_string("}")
	var payload_end := file.get_position()
	if ok: ok = file.store_string(JSON_CLOSE)
	file.flush()
	var err := file.get_error()
	file.close()
	if not ok and err == OK: return ERR_FILE_CANT_WRITE
	if err != OK or payload_end < MOBILE_COMPRESS_BYTES: return err
	var raw_size := payload_end-payload_start
	if raw_size <= 0 or raw_size > MAX_EXPORT_BYTES: return ERR_OUT_OF_MEMORY
	# Read and repack only for unusually large sessions. The temporary file is
	# still private and not promoted until the caller verifies the result.
	var read := FileAccess.open(path,FileAccess.READ)
	if read == null: return FileAccess.get_open_error()
	read.seek(payload_start)
	var bytes := read.get_buffer(raw_size)
	read.close()
	if bytes.size() != raw_size: return ERR_FILE_CORRUPT
	var packed := _pack_dense(bytes)
	if packed.is_empty(): return ERR_CANT_CREATE
	# Keep the original if an abnormal incompressible report would grow.
	if packed.length() >= raw_size: return OK
	var packed_file := FileAccess.open(path,FileAccess.WRITE)
	if packed_file == null: return FileAccess.get_open_error()
	ok = packed_file.store_string(prefix) and packed_file.store_string(packed) and packed_file.store_string(JSON_CLOSE)
	packed_file.flush()
	err = packed_file.get_error()
	packed_file.close()
	return ERR_FILE_CANT_WRITE if not ok and err == OK else err

static func _pack_dense(bytes: PackedByteArray) -> String:
	var zipped := bytes.compress(FileAccess.COMPRESSION_GZIP)
	if zipped.is_empty(): return ""
	return _json_for_html({"encoding":DENSE_ENCODING,"raw_size":bytes.size(),"data":Marshalls.raw_to_base64(zipped)})

static func extract_payload(html: String) -> Dictionary:
	var start := html.find(JSON_OPEN)
	if start < 0: return {}
	start += JSON_OPEN.length()
	var ending := html.find("</script>",start)
	if ending <= start or ending-start > MAX_EXPORT_BYTES: return {}
	var parsed: Variant = JSON.parse_string(html.substr(start,ending-start))
	if not parsed is Dictionary: return {}
	if parsed.get("encoding") != DENSE_ENCODING: return parsed
	var size := _number(parsed.get("raw_size"),0.0)
	var data: Variant = parsed.get("data")
	if size < 1 or size > MAX_EXPORT_BYTES or size != floorf(size) or not data is String or data.length() > MAX_EXPORT_BYTES:
		return {}
	var bytes := Marshalls.base64_to_raw(data)
	if bytes.is_empty(): return {}
	var unpacked := bytes.decompress(int(size),FileAccess.COMPRESSION_GZIP)
	if unpacked.size() != int(size): return {}
	var decoded: Variant = JSON.parse_string(unpacked.get_string_from_utf8())
	return decoded if decoded is Dictionary else {}

static func _json_for_html(value: Variant) -> String:
	# Script data is raw text in HTML, so character entities would corrupt the
	# data. JSON Unicode escapes preserve exact strings and neutralize all
	# script end tags (including mixed case), comments and CDATA sequences.
	return JSON.stringify(value, "", false, true).replace("<", "\\u003c").replace(">", "\\u003e").replace("&", "\\u0026")

static func _html_sections(report: Dictionary) -> String:
	var elapsed := maxf(0, _number(report.get("duration_seconds"), 0.0))
	var series: Array = report.series
	if not series.is_empty():
		elapsed = maxf(elapsed, _number(series[-1].get("t"), 0.0))
	var html := PackedStringArray([
		"<!doctype html><html lang='ru'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>",
		"<meta http-equiv='Content-Security-Policy' content=\"default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'\"><title>CityChronicle: отчёт производительности</title>",
		"<style>:root{color-scheme:dark}*{box-sizing:border-box}body{margin:auto;max-width:1050px;padding:clamp(.7rem,3vw,2rem);font:16px/1.45 system-ui;color:#e2e8f0;background:#0b1425}h1,h2{line-height:1.2}small,.dim{color:#b6c5de}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,300px),1fr));gap:.65rem}header,section,article{background:#142036;border-radius:10px;padding:.85rem;margin:.65rem 0}article{background:#0b1425;min-width:0}article h3{margin:0 0 .45rem;font-size:1rem}svg{display:block;width:100%;height:auto}svg text{fill:#b6c5de;font:13px system-ui}.scroll{overflow:auto}table{border-collapse:collapse;width:100%}th,td{text-align:left;padding:.45em .65em;border-bottom:1px solid #304261;vertical-align:top}td.wrap{min-width:78px;overflow-wrap:anywhere}dl{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:.35em;padding:0;margin:.5em 0}dt,dd{overflow-wrap:anywhere}dd{margin:0}summary{cursor:pointer;padding:.3em 0}a{color:#93c5fd}.hot{color:#fda4af}nav{display:flex;gap:.7em;flex-wrap:wrap;margin:1em 0}</style></head><body><main>",
		"<header><h1>CityChronicle: отчёт производительности</h1><p class='dim'>Версия %s · %s · %.1f с активной сессии</p><h3>Краткое резюме</h3>" % [
			_esc(report.get("version")), _esc(report.get("started_at")), elapsed],
	])
	var ranked: Array = report.locations.duplicate()
	ranked.sort_custom(func(a, b): return _number(a.get("p99"), -1.0) > _number(b.get("p99"), -1.0))
	var trouble: Dictionary = {}
	for l in ranked:
		if l.get("phase") in ["play", "interior", "street", "benchmark"] and l.get("p99") != null:
			trouble = l
			break
	var heaviest: Dictionary = {}
	for e in report.events + report.get("retired_event_summaries",[]):
		if _number(e.get("peak_ms"), -1.0) > _number(heaviest.get("peak_ms"), -1.0): heaviest = e
	html.append(_details({
		"Средний FPS (весь сеанс)": report.summary.get("mean_fps"),
		"1% Low": report.summary.get("low_1"), "P95, мс":report.summary.get("p95"), "P99, мс":report.summary.get("p99"),
		"События нестабильности":report.get("event_count"), "Сохранено как минимум (если полный счёт неизвестен)":report.get("event_count_lower_bound"), "Локация с наибольшим P99 среди игровых": trouble.get("location"),
		"Максимальный кадр события, мс": heaviest.get("peak_ms"), "Длительность этого события, мс":heaviest.get("duration_ms"),
		"Вероятный источник / гипотеза для этого события":heaviest.get("reason"),
		"Пиковый PSS, МиБ":_mib(report.summary.get("pss_peak_bytes")), "Пиковый RSS, МиБ":_mib(report.summary.get("rss_peak_bytes")),
		"Макс. зарегистрированная блокировка сохранения, мс":_peak_save_wait(ranked,series)
	}))
	html.append("</header><nav aria-label='Навигация'><a href='#s3'>Игровой процесс</a><a href='#s4'>Локации</a><a href='#s12'>События</a><a href='#s14'>Выводы</a><a href='#s15'>Исходные данные</a></nav>")
	var settings: Dictionary = {
		"Версия игры":report.get("version"), "Version Code":report.get("version_code"),
		"Commit сборки":report.build_identity.get("source_commit"), "CI build":report.build_identity.get("ci_run"),
		"Godot":report.production_features.get("engine"), "Production graphics feature":report.production_features.get("production_graphics"), "Профессиональный город активен":report.production_features.get("professional_city_active"),
		"Android runtime (не доказательство физического GPU)":report.production_features.get("android_runtime"),
		"Идентификатор сеанса":report.get("session_id"), "Начало сеанса":report.get("started_at"),
		"Окончание сеанса":report.get("ended_at"), "Активное время, с":report.get("duration_seconds"),
		"В фоне, с":report.get("background_seconds"), "Платформа":report.device.get("platform"),
		"Модель устройства":report.device.get("model"), "Версия ОС":report.device.get("version"),
		"CPU":report.device.get("cpu"), "Логические ядра":report.device.get("cpu_count"), "GPU":report.device.get("gpu"),
		"Физическая память, МиБ":_mib(report.summary.get("total_memory_bytes") if report.summary.get("total_memory_bytes") != null else report.device.get("physical_memory_bytes")),
		"Рендерер":report.summary.get("renderer",report.device.get("renderer")), "Драйвер":report.device.get("driver"),
		"Графический профиль":report.summary.get("profile"), "Разрешение дисплея, px":report.device.get("screen_px"),
		"Разрешение рендеринга, px":report.summary.get("resolution"),
		"Частота дисплея, Гц":report.summary.get("refresh_hz",report.device.get("refresh_hz")),
		"Лимит FPS (0 — нет)":report.summary.get("fps_cap"), "VSync (режим)":report.summary.get("vsync")
	}
	html.append(_section(1,"Общая информация",_details(settings)))
	var stats := _select(report.summary,SUMMARY_FIELDS)
	stats["События нестабильности"] = report.get("event_count")
	html.append(_section(2,"Общая производительность", "<p class='dim'>Включены запуск, загрузка и переходы; фон не считается просадкой.</p>"+_details(stats)))
	html.append(_section(3,"Стабильный игровой процесс","<p class='dim'>Отдельная сводка только по игровому процессу, без смешивания с загрузочными фазами. Длинные кадры в пределах игрового процесса сохранены.</p>" + _details(_select(report.steady_summary,SUMMARY_FIELDS))))
	html.append(_section(4,"Производительность по локациям","<p class='dim'>Сортировка по P99; недоступные значения в конце. Эта таблица не определяет причины просадок.</p>" +
		_location_bars(ranked) + _table(ranked, ["location","phase","duration_seconds","mean_fps","low_1","p95","p99","stutters","max_frame_ms","pss_peak_bytes"],
			["Локация","Фаза","Время, с","Средний FPS","1% Low","P95, мс","P99, мс","Просадки","Макс., мс","Пик PSS, байт"])))
	var marks := _chart_markers(series, report.events)
	html.append(_section(5,"Производительность CPU и GPU","<p class='dim'>CPU/GPU Render Time не равны проценту загрузки. Измерения движка могут относиться к соседним кадрам; значения не складываются с TIME_PROCESS. Время кадра на графике — максимум в сохранённом интервале, а не каждый измеренный кадр.</p>" + _charts(series, marks, elapsed, [
		CHARTS[0], CHARTS[1], CHARTS[2], CHARTS[3], ["process_ms","TIME_PROCESS","мс",1.0,"#60a5fa"],
		["physics_ms","TIME_PHYSICS_PROCESS","мс",1.0,"#a78bfa"], CHARTS[7], ["primitives","Примитивы","шт.",1.0,"#e2e8f0"], ["objects","Объекты","шт.",1.0,"#93c5fd"]], report)))
	html.append(_section(6,"Оперативная память","<p class='dim'>PSS и RSS — разные показатели процесса; их не складывают с учётом GPU. На Android память CPU и GPU может быть общей.</p>" +
		_charts(series, marks, elapsed, [CHARTS[4],["rss_bytes","Память процесса RSS","МиБ",MIB,"#c084fc"],CHARTS[5],["available_memory_bytes","Доступная системная память","МиБ",MIB,"#4ade80"]], report)))
	html.append(_section(7,"NPC и искусственный интеллект","<p class='dim'>До 0.4.9.2 упрощённые NPC считались как разность логического населения и детализированных ригов. С 0.4.9.2 это число фактически отправленных пакетных моделей, не включая спящих и невидимых жителей. Сравнивать эти два показателя напрямую нельзя.</p>" + _details(_select(report.summary,["route_catalog_hits","route_catalog_active","npc_budget_deferred","npc_creation_spent_usec","npc_registry","npc_active","npc_visible","npc_navigation","npc_animated","npc_simplified","npc_home","npc_sleep","npc_work","npc_outside","npc_nearby","npc_pooled","npc_pending_visual","npc_prewarm_failed","npc_in_transport","npc_named_visible","npc_batched_visible"])) +
		_charts(series,marks,elapsed,[CHARTS[6],["npc_visible","Отображаемые NPC (до отсечения)","шт.",1.0,"#bef264"],["npc_outside","На улице или в пути","шт.",1.0,"#4ade80"],["npc_sleep","Спящие NPC","шт.",1.0,"#818cf8"],["npc_home","NPC дома","шт.",1.0,"#60a5fa"],
			["scope_us.npc_ai","AI NPC (накоплено за интервал)","мс",1000.0,"#eab308"],["scope_us.npc_visual","Визуализация NPC (накоплено за интервал)","мс",1000.0,"#f97316"]],report) +
		_scope_table(ranked,["npc_ai","npc_visual","npc_visual_create","pathfinding","npc_initialize"])))
	html.append(_section(8,"Транспорт",_charts(series,marks,elapsed,[["scope_us.transport","Транспорт (накоплено за интервал)","мс",1000.0,"#4ade80"]],report)+_scope_table(ranked,["transport"])))
	html.append(_section(9,"Сохранения и автосохранения", "<p class='dim'>Операции могут быть вложенными или фоновыми. Обычное время сохранения и блокировка основного потока показаны раздельно; точной покадровой привязки фоновой операции нет.</p>" +
		_charts(series,marks,elapsed,[["scope_us.save","Сохранение (накоплено за интервал)","мс",1000.0,"#67e8f9"],
			["autosave_diagnostics.save_main_thread_wait","Последняя известная блокировка автосохранения","мс",1000.0,"#7dd3fc"]],report) +
		_scope_table(ranked,["save","autosave","save_total","save_main_thread_wait","save_snapshot","save_serialize","save_write","save_flush","save_atomic_replace","save_validation","save_backup","save_checksum","save_compress"]) +
		_details(report.summary.get("autosave_diagnostics",{}))))
	html.append(_section(10,"Загрузка ресурсов и переходы",_charts(series,marks,elapsed,[["scope_us.resource_load","Загрузка ресурсов (накоплено за интервал)","мс",1000.0,"#67e8f9"]],report)+
		_scope_table(ranked,["resource_load","resource_wait","resource_ready","resource_request","world_load","scene_instantiate","scene_attach","world_restore","transition","scene_cleanup","shader_warmup"]) +
		_details(report.summary.get("resource_diagnostics",{}))))
	html.append(_section(11,"Термальное состояние Android","<p class='dim'>Шкала Android 0–6: норма, лёгкая, умеренная, серьёзная, критическая, аварийная, отключение. Это не температура в градусах.</p>"+
		_charts(series,marks,elapsed,[["thermal_status","Термальный статус","статус",1.0,"#fb7185"]],report)))
	html.append(_section(12,"Просадки и события нестабильности",_events_section(report,heaviest)))
	html.append(_section(13,"Нагрузка мониторинга",_observer_chart(report)+_details({
		"Среднее время наблюдателя, мкс":report.get("observer_mean_us"), "Максимум, мкс":report.get("observer_max_us"),
		"Контрольный снимок, мс":report.get("checkpoint_snapshot_ms"), "Создание снимка при экспорте, мс":report.get("export_snapshot_ms")})))
	var lab_html := ""
	if report.get("benchmark") is Dictionary:
		var lab: Dictionary = report.benchmark
		lab_html = "<details><summary>Отдельный тест экспериментальной площадки</summary><p>Эти показатели не смешиваются с глобальным игровым сеансом.</p>" + _details({
			"Время сценария, с":lab.get("duration_seconds"), "Статус":lab.get("state"), "Устройство":lab.device.get("model")})
		lab_html += _details(_select(lab.summary,SUMMARY_FIELDS))
		lab_html += _charts(lab.series,[],_number(lab.get("duration_seconds"),0.0),[CHARTS[0],CHARTS[1],CHARTS[2],CHARTS[3]],lab)
		lab_html += _table(lab.locations,["location","duration_seconds","mean_fps","p95","p99","model_version","warmup_max_frame_ms","camera_switch_cpu_ms"],["Этап","Длительность, с","Средний FPS","P95, мс","P99, мс","Модель","Прогрев: макс. кадр, мс","Камера: CPU, мс"])+"</details>"
	html.append(_section(14,"Диагностические выводы","<p>События — зарегистрированные отклонения, а причины — классификация по имеющимся измерениям. Корреляция не доказывает причинность. Вложенные операции не суммируются; накопленная длительность не равна одному кадру. По одному снимку нельзя подтвердить утечку памяти или троттлинг.</p>" +
		"<details><summary>Источники и единицы измерений</summary>" + _details(report.sources) + "</details>" +
		"<details><summary>Причины отсутствия измерений</summary>" + _details(report.summary.get("diagnostic_unavailable", report.summary.get("diagnostic_reasons",{}))) + "</details>"+lab_html))
	html.append("<section id='s15'><h2>15. Полные исходные данные JSON</h2><p>Структурированный снимок телеметрии встроен в этот файл в элемент <code>script[type=application/json]#citychronicle-session</code>. Он читается автоматическим анализатором и включает сохранённые выборки и незавершённые события. Для крупных отчётов используется упаковка без потерь: если у JSON есть <code>encoding: gzip+base64</code>, декодируйте Base64 из поля <code>data</code>, распакуйте gzip и разберите UTF-8 JSON. <code>raw_size</code> содержит исходный размер в байтах. Приватные поля не включаются.</p>")
	html.append(_details({"Версия схемы":report.get("schema",report.get("schema_version")), "Выборок в ряду":series.size(),
		"Разрешение временного ряда, с":report.get("series_resolution_sec"), "Коэффициент агрегации":report.get("series_stride")}))
	html.append("<p class='dim'>Данные сохранены в том объёме, в котором их удерживает мониторинг, а не как журнал всех кадров. Прореживание SVG не изменяет встроенный JSON. Если файл превышает ограничение мобильного чата на размер вложения, передайте его через ChatGPT в браузере или на компьютере.</p>" + JSON_OPEN)
	return "".join(html)

static func _section(i: int, title: String, content: String) -> String:
	return "<section id='s%d'><h2>%d. %s</h2>%s</section>" % [i,i,_esc(title),content]

static func _select(from: Dictionary, keys: Array) -> Dictionary:
	var result := {}
	for key in keys: result[key] = from.get(key)
	return result

static func _mib(value: Variant) -> Variant:
	var f := _number(value,NAN)
	return null if is_nan(f) else f / MIB

static func _scope_peak_ms(locations: Array, key: String) -> Variant:
	var peak := -1.0
	for row in locations:
		var scopes: Dictionary = row.get("subsystems", {})
		var scope: Variant = scopes.get(key)
		if scope is Dictionary: peak = maxf(peak,_number(scope.get("max_usec"),-1.0))
	return peak / 1000.0 if peak >= 0 else null

static func _scope_table(locations: Array, keys: Array) -> String:
	var rows := []
	for l in locations:
		var scopes: Dictionary = l.get("subsystems",{})
		for key in keys:
			var scope: Variant = scopes.get(key)
			if not scope is Dictionary: continue
			rows.append({"location":l.get("location"),"phase":l.get("phase"),"scope":key,"calls":scope.get("calls"),
				"total": _usec_to_ms(scope.get("usec")), "peak":_usec_to_ms(scope.get("max_usec"))})
	return _table(rows,["location","phase","scope","calls","total","peak"],["Локация","Фаза","Подсистема","Вызовы","Суммарно, мс","Макс. вызов, мс"])

static func _peak_save_wait(locations: Array, points: Array) -> Variant:
	var peak := _number(_scope_peak_ms(locations,"save_main_thread_wait"), -1.0)
	for point in points:
		var us := _number(_chart_value(point,"autosave_diagnostics.save_main_thread_wait"), -1.0)
		# Initial zero is a placeholder until the first completed sample.
		if us > 0: peak = maxf(peak,us/1000.0)
	return peak if peak >= 0.0 else null

static func _usec_to_ms(value: Variant) -> Variant:
	var f := _number(value,NAN)
	return null if is_nan(f) else f / 1000.0

static func _events_section(report: Dictionary, worst: Dictionary) -> String:
	var out := PackedStringArray([_details({
		"Зарегистрировано":report.get("event_count"), "Известно как минимум":report.get("event_count_lower_bound"), "В отчёте":report.events.size(),
		"Детальные окна удалены при ротации":report.get("dropped_events"), "Сохранено кратких записей":report.get("retired_event_summaries",[]).size() if report.has("retired_event_summaries") else null,"Кратких записей удалено по лимиту":report.get("retired_event_dropped"), "Активные / незавершённые окна":report.get("pending_event_windows")})])
	var recorded := _number(report.get("event_count"),NAN)
	var lost := _number(report.get("dropped_events"),NAN)
	if not is_nan(recorded) and not is_nan(lost) and int(recorded-lost) != report.events.size():
		out.append("<p class='hot'>Счётчики и сохранённые записи не сходятся. Возможно, это более старый снимок с неполными окнами.</p>")
	out.append(_threshold_bars(report))
	if not report.get("retired_event_summaries",[]).is_empty():
		var archived: Array = report.retired_event_summaries.duplicate()
		archived.sort_custom(func(a,b): return float(a.get("peak_ms",0.0)) > float(b.get("peak_ms",0.0)))
		out.append("<details><summary>Наиболее тяжёлые ранние события (краткие записи, все доступны во встроенном JSON)</summary>")
		for e in archived.slice(0,20):
			out.append(_details({"ID":e.get("event_id"),"Время, с":e.get("t"),"Макс. кадр, мс":e.get("peak_ms"),"Локация":e.get("location"),"Игровые минуты":e.get("game_minute_of_day"),"Причина":e.get("reason"),"Уверенность":e.get("confidence")}))
		out.append("</details>")
	out.append("<p class='dim'>Максимальный кадр выделен. CPU/GPU — последнее доступное измерение; его возраст может не совпадать с кадром просадки.</p>")
	for e in report.events:
		var m: Dictionary = e.get("metrics",{})
		var heading := "№%s · %s с · %s мс · %s" % [_esc(e.get("event_id")),_esc(e.get("t")),_esc(e.get("peak_ms")),_esc(e.get("location"))]
		out.append("<details><summary%s>%s</summary>" % [" class='hot'" if e == worst else "", heading])
		out.append(_details({
			"ID":e.get("event_id"), "Начало, с":e.get("t"), "Время UTC":e.get("utc"), "Последний проблемный кадр, с":e.get("end_t"),
			"Длительность события, мс":e.get("duration_ms"), "Макс. кадр, мс":e.get("peak_ms"), "Локация":e.get("location"),
			"Фаза":e.get("phase"), "Действие":e.get("action"), "Тип":e.get("event_kind"), "CPU Render Time, мс":m.get("render_cpu_ms"),
			"GPU Render Time, мс":m.get("render_gpu_ms"), "TIME_PROCESS, мс":m.get("process_ms"), "TIME_PHYSICS_PROCESS, мс":m.get("physics_ms"),
			"Возраст сэмпла, мс":e.get("sample_age_ms"), "Оценка причины":e.get("reason"), "Статус классификации":e.get("cause_status"),
			"Уверенность":e.get("confidence"), "Состояние окна":e.get("window_state"), "Окно завершено":e.get("window_complete"),
			"Сохранённые отсчёты окна":e.get("window",[]).size()
		}))
		out.append("<h3>Измерения подсистем, мкс (не суммировать)</h3>"+_details(e.get("evidence",e.get("subsystems",{}))))
		if m.get("diagnostic_unavailable") is Dictionary: out.append(_details(m.diagnostic_unavailable))
		out.append("</details>")
	if report.events.is_empty(): out.append("<p>Нет сохранённых записей о событиях.</p>")
	return "".join(out)

static func _charts(series: Array, marks: Array, elapsed: float, specs: Array, report: Dictionary) -> String:
	var out := PackedStringArray(["<div class='grid'>"])
	for spec in specs:
		var reasons: Variant = report.summary.get("diagnostic_unavailable", report.summary.get("diagnostic_reasons"))
		var reason: Variant = null
		if reasons is Dictionary:
			reason = reasons.get(spec[0])
			if reason == null and spec[0] in ["thermal_status","pss_bytes","rss_bytes","available_memory_bytes"]: reason = reasons.get("android")
		out.append(_chart(series,marks,elapsed,spec,str(reason) if reason != null else "Мониторинг не записал этот показатель для выбранного сеанса."))
	out.append("</div><p class='dim'>Метки: <span class='hot'>фриз</span> · синий — загрузка/переход · зелёный — сохранение/автосохранение · фиолетовый — изменение термального статуса.</p>")
	return "".join(out)

static func _chart_markers(series: Array, events: Array) -> Array:
	var marks := []
	for event in events:
		marks.append({"t":event.get("t"),"kind":"freeze"})
		for stamp in event.get("stamps", []):
			if stamp.get("type") in ["save","autosave","load_world","load_resources","switch_location","thermal_change"]:
				marks.append({"t":stamp.get("t"),"kind":stamp.get("type")})
	for point in series:
		for marker in point.get("markers", []):
			if marker in ["save","autosave","load_world","load_resources","switch_location","thermal_change"]:
				marks.append({"t":point.get("t"),"kind":marker})
	return marks

static func _location_bars(locations: Array) -> String:
	var bars := []
	for l in locations:
		if l.get("p99") != null: bars.append([l.get("location"),l.p99])
		if bars.size() >= 10: break
	return _bars("Локации: P99, мс",bars,"мс")

static func _threshold_bars(report: Dictionary) -> String:
	var bars := []
	var thresholds: Array = report.get("thresholds_ms",[])
	var counts: Array = report.get("threshold_counts",[])
	for i in mini(thresholds.size(),counts.size()):
		bars.append(["> %s мс" % thresholds[i],counts[i]])
	return _bars("Длинные кадры по порогам (пороги вложены)",bars,"кадров")

static func _observer_chart(report: Dictionary) -> String:
	var bars := []
	for pair in [["observer_mean_us","Среднее"],["observer_max_us","Максимум"]]:
		if report.get(pair[0]) != null: bars.append([pair[1],report[pair[0]]])
	return _bars("Время выполнения наблюдателя",bars,"мкс")

static func _bars(title: String, rows: Array, unit: String) -> String:
	var out := PackedStringArray(["<article><h3>%s</h3>" % _esc(title)])
	if rows.is_empty(): return out[0]+"<p class='dim'>Нет измерений для этого графика.</p></article>"
	var peak := 0.0
	for row in rows: peak = maxf(peak,_number(row[1],0.0))
	out.append("<svg viewBox='0 0 480 %d' role='img' aria-label='%s'>" % [rows.size()*24+10,_esc(title)])
	for i in rows.size():
		var row: Array = rows[i]
		var y := i*24+5
		var value := _number(row[1],0.0)
		out.append("<text x='0' y='%d'>%s</text><rect x='155' y='%d' width='%.1f' height='15' rx='3' fill='#60a5fa'><title>%s: %s %s</title></rect><text x='376' y='%d'>%s %s</text>" %
			[y+12,_esc(str(row[0]).left(22)),y,clampf(value/maxf(peak,1.0),0.0,1.0)*210.0,_esc(row[0]),_esc(row[1]),_esc(unit),y+12,_esc(row[1]),_esc(unit)])
	return "".join(out)+"</svg></article>"


static func save_report(report: Dictionary, format: String) -> String:
	if not MIME.has(format):
		return ""
	var folder := ProjectSettings.globalize_path(ROOT)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return ""
	var strings := Time.get_datetime_dict_from_system(true)
	var filename := "CityChronicle-perf-%04d%02d%02d-%02d%02d%02d-%d.%s" % [
		strings.year, strings.month, strings.day, strings.hour, strings.minute, strings.second,
		Time.get_ticks_usec(), format]
	var path := folder.path_join(filename)
	var tmp := path + ".tmp"
	var err: Error
	if format == "zip":
		err = _make_zip(report, tmp)
	elif format == "html":
		err = write_html(report,tmp)
	else:
		var file := FileAccess.open(tmp, FileAccess.WRITE)
		if file == null:
			return ""
		file.store_string(_report_text(report, format))
		file.flush()
		err = file.get_error()
		file.close()
	var size := _file_bytes(tmp)
	if err == OK and size > 0 and size <= MAX_EXPORT_BYTES:
		err = DirAccess.rename_absolute(tmp, path)
	else:
		err = ERR_CANT_CREATE
	if err != OK:
		DirAccess.remove_absolute(tmp)
		return ""
	_rotate_exports(folder, path.get_file(), size)
	return path

static func _report_text(report: Dictionary, format: String) -> String:
	match format:
		"json": return json_text(report)
		"csv": return csv_text(report)
		"html": return html_text(report)
		"txt": return txt_text(report)
	return ""

static func txt_text(raw: Dictionary) -> String:
	var report := safe_report(raw)
	var lines := PackedStringArray(["CityChronicle — отчёт производительности", "Версия: %s" % str(report.get("version", "н/д")),
		"События: %s; экспортировано: %d; потеряно: %s; окна в ожидании: %s" % [str(report.get("event_count", "н/д")), report.events.size(), str(report.get("dropped_events", "н/д")), str(report.get("pending_event_windows", "н/д"))]])
	for key in ["summary", "steady_summary"]:
		lines.append("\nВся сессия" if key == "summary" else "\nСтабильный игровой процесс")
		for metric in ["mean_fps","low_1","low_01","p95","p99","max_frame_ms","stutters"]:
			var value: Variant = report[key].get(metric)
			lines.append("%s: %s" % [METRIC_NAMES.get(metric, metric), str(value) if value != null else "н/д"])
	return "\n".join(lines) + "\n"

static func _make_zip(report: Dictionary, path: String) -> Error:
	var zip := ZIPPacker.new()
	var err := zip.open(path)
	if err != OK:
		return err
	for extension in ["json", "csv", "html", "txt"]:
		err = zip.start_file("CityChronicle-perf." + extension)
		if err != OK: break
		err = zip.write_file(_report_text(report, extension).to_utf8_buffer())
		var file_err := zip.close_file()
		if err == OK: err = file_err
		if err != OK: break
	var zip_err := zip.close()
	return zip_err if err == OK else err

static func _file_bytes(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file != null else 0

static func _rotate_exports(folder: String, newest: String, used: int) -> void:
	var saved: Array[Dictionary] = []
	for name in DirAccess.get_files_at(folder):
		if name != newest and name.begins_with("CityChronicle-perf-") and MIME.has(name.get_extension()):
			var path := folder.path_join(name)
			saved.append({"name":name,"path":path,"changed":FileAccess.get_modified_time(path)})
	saved.sort_custom(func(a: Dictionary,b: Dictionary): return a.name > b.name if a.changed == b.changed else a.changed > b.changed)
	var kept := 1
	for item in saved:
		var bytes := _file_bytes(item.path)
		if kept >= MAX_EXPORT_FILES or used + bytes > MAX_EXPORT_BYTES:
			DirAccess.remove_absolute(item.path)
		else:
			used += bytes
			kept += 1

static func share_report(path: String) -> Error:
	var absolute := ProjectSettings.globalize_path(path).simplify_path()
	var folder := ProjectSettings.globalize_path(ROOT).simplify_path()
	if not absolute.get_base_dir() == folder or not absolute.get_file().begins_with("CityChronicle-perf-") or not MIME.has(absolute.get_extension()):
		return ERR_INVALID_PARAMETER
	if not FileAccess.file_exists(absolute):
		return ERR_FILE_NOT_FOUND
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return ERR_UNAVAILABLE
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	var java = Engine.get_singleton("JavaClassWrapper")
	if activity == null or not runtime.has_method("createRunnableFromGodotCallable"):
		return ERR_UNAVAILABLE
	var intents = java.wrap("android.content.Intent")
	var files = java.wrap("java.io.File")
	var providers = java.wrap("androidx.core.content.FileProvider")
	var clip_data = java.wrap("android.content.ClipData")
	if not intents or not files or not providers or not clip_data:
		return ERR_UNAVAILABLE
	var intent = intents.Intent()
	var file = files.File(absolute)
	if not intent or not file:
		return ERR_CANT_CREATE
	var uri = providers.getUriForFile(activity, activity.getPackageName() + ".fileprovider", file)
	if not uri:
		return ERR_UNAVAILABLE
	intent.setAction("android.intent.action.SEND")
	intent.setType(MIME[absolute.get_extension()])
	intent.putExtra("android.intent.extra.STREAM", uri)
	intent.setClipData(clip_data.newRawUri("Отчёт CityChronicle", uri))
	intent.addFlags(1) # FLAG_GRANT_READ_URI_PERMISSION, never grant write permission.
	var chooser = intents.createChooser(intent, "Поделиться отчётом")
	if not chooser:
		return ERR_UNAVAILABLE
	var runnable = runtime.createRunnableFromGodotCallable(func(): activity.startActivity(chooser))
	if not runnable:
		return ERR_UNAVAILABLE
	activity.runOnUiThread(runnable)
	return OK

static func _rows(value: Variant, keys: Array, limit: int, chronological: bool = false) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not value is Array:
		return rows
	var start := maxi(0, value.size() - limit) if chronological else 0
	var end := mini(value.size(), start + limit)
	for i in range(start, end):
		var raw: Variant = value[i]
		if not raw is Dictionary:
			continue
		var row := _point(raw, keys)
		if raw.get("subsystems") is Dictionary:
			row["subsystems"] = _scrub_map(raw.subsystems, SUBSYSTEM_KEYS)
		if chronological:
			for field in ["evidence", "stamps", "recent", "context", "before", "after", "pre", "post", "window", "metrics"]:
				if raw.get(field) is Array:
					var safe_context: Array = []
					for entry in raw[field].slice(0, MAX_EVENT_CONTEXT):
						if entry is Dictionary:
							safe_context.append(_point(entry, METRIC_KEYS + CONTEXT_KEYS))
						row[field] = safe_context
				elif raw.get(field) is Dictionary:
					row[field] = _point(raw[field], METRIC_KEYS + CONTEXT_KEYS + SUBSYSTEM_KEYS)
					if field == "evidence": row[field] = _scrub_map(raw[field], SUBSYSTEM_KEYS)
		if not row.is_empty():
			rows.append(row)
	return rows

static func _scrub_map(raw: Dictionary, keys: Array) -> Dictionary:
	var safe := _flat(raw, keys)
	for k in keys:
		if raw.get(k) is Dictionary:
			safe[k] = _flat(raw[k], ["ms", "total_ms", "max_ms", "mean_ms", "calls", "usec", "max_usec", "unit", "source", "availability", "value"])
	return safe

static func _point(raw: Variant, keys: Array) -> Dictionary:
	var result := _flat(raw, keys)
	if raw is Dictionary and raw.get("scope_us") is Dictionary:
		result["scope_us"] = _scrub_map(raw.scope_us, SUBSYSTEM_KEYS)
	if raw is Dictionary and raw.get("markers") is Array:
		result["markers"] = raw.markers.slice(0, 16).filter(func(mark): return mark in MARKERS)
	if raw is Dictionary and raw.get("diagnostic_reasons") is Dictionary:
		result["diagnostic_reasons"] = _scrub_map(raw.diagnostic_reasons, METRIC_KEYS + DEVICE_KEYS)
	if raw is Dictionary and raw.get("diagnostic_unavailable") is Dictionary:
		result["diagnostic_unavailable"] = _scrub_map(raw.diagnostic_unavailable, METRIC_KEYS + DEVICE_KEYS + ["scope_us"])
	if raw is Dictionary and raw.get("autosave_diagnostics") is Dictionary:
		result["autosave_diagnostics"] = _numeric_diagnostics(raw.autosave_diagnostics)
	if raw is Dictionary and raw.get("resource_diagnostics") is Dictionary:
		result["resource_diagnostics"] = _numeric_diagnostics(raw.resource_diagnostics)
	return result

static func _numeric_diagnostics(raw: Dictionary) -> Dictionary:
	var result := {}
	for key in JOB_KEYS + SUBSYSTEM_KEYS:
		var value: Variant = raw.get(key)
		if value == null and raw.has(key) or value is bool or value is int or value is float and is_finite(value):
			result[key] = value
	return result

static func _flat(raw: Variant, keys: Array) -> Dictionary:
	var result := {}
	if not raw is Dictionary:
		return result
	for key in keys:
		if raw.has(key):
			var value: Variant = raw[key]
			if key in ["resolution", "screen_px"] and value is Array and value.size() == 2 and _pixel_dimension(value[0]) and _pixel_dimension(value[1]):
				result[key] = [int(value[0]), int(value[1])]
			elif value is Vector2i or value is Vector2:
				result[key] = "%s×%s" % [value.x, value.y]
			else:
				result[key] = _scalar(value)
	return result

static func _pixel_dimension(value: Variant) -> bool:
	var n := _number(value, NAN)
	return not is_nan(n) and n >= 0 and n <= 1048576 and n == floorf(n)

static func _scalar(value: Variant) -> Variant:
	if value == null or value is bool or value is int:
		return value
	if value is float:
		return value if is_finite(value) else null
	if value is String or value is StringName:
		return str(value).left(320)
	return null

static func _csv_line(values: Array) -> String:
	var cells := PackedStringArray()
	for value in values:
		var item := "" if value == null else str(value)
		# CSV quoting alone does not stop spreadsheet formula evaluation.
		if value is String and not item.is_empty() and (item[0] in ["=", "+", "-", "@", "\t", "\r", "\n"] or item.strip_edges().left(1) in ["=", "+", "-", "@"]):
			item = "'" + item
		cells.append('"' + item.replace('"', '""') + '"')
	return ",".join(cells)

static func _details(values: Variant) -> String:
	if not values is Dictionary or values.is_empty():
		return "<p class='dim'>Нет данных.</p>"
	var result := PackedStringArray(["<dl>"])
	for k in values:
		result.append("<dt>%s</dt><dd>%s</dd>" % [_esc(METRIC_NAMES.get(k, k)), "Недостаточно данных" if values[k] == null and k in ["p50", "p95", "p99", "p999", "low_1", "low_01"] else _esc(values[k])])
	result.append("</dl>")
	return "".join(result)

static func _table(rows: Array, keys: Array, headers: Array) -> String:
	if rows.is_empty():
		return "<p class='dim'>Нет данных.</p>"
	var result := PackedStringArray(["<div class='scroll'><table><thead><tr>"])
	for title in headers:
		result.append("<th scope='col'>%s</th>" % _esc(title))
	result.append("</tr></thead><tbody>")
	for row in rows:
		result.append("<tr>")
		for k in keys:
			result.append("<td class='wrap'>%s</td>" % _esc(row.get(k)))
		result.append("</tr>")
	result.append("</tbody></table></div>")
	return "".join(result)

static func _chart_value(point: Dictionary, key: String) -> Variant:
	var i := key.find(".")
	if i < 0: return point.get(key)
	var parent: Variant = point.get(key.left(i))
	if not parent is Dictionary: return null
	var value: Variant = parent.get(key.substr(i+1))
	if key == "autosave_diagnostics.save_main_thread_wait" and _number(value,0.0) <= 0.0: return null
	return value

static func _chart(series: Array, events: Array, elapsed: float, spec: Array, missing: String) -> String:
	var key: String = spec[0]
	var points := PackedVector2Array()
	var peak := 0.0
	var found := false
	# Bound SVG to approximately 480 points per chart. Preserve troughs and peaks.
	var stride := maxi(1, ceili(float(series.size()) / 240.0))
	for offset in range(0, series.size(), stride):
		var vmin := INF
		var vmax := -INF
		var tmin := 0.0
		var tmax := 0.0
		for i in range(offset, mini(series.size(), offset + stride)):
			var point: Dictionary = series[i]
			var value := _number(_chart_value(point,key), NAN) / float(spec[3])
			var t := _number(point.get("t"), NAN)
			if is_nan(value) or is_nan(t):
				continue
			if value < vmin:
				vmin = value
				tmin = t
			if value > vmax:
				vmax = value
				tmax = t
		if vmin == INF:
			points.append(Vector2(NAN, NAN))
			continue
		found = true
		peak = maxf(peak, vmax)
		if tmin <= tmax:
			points.append(Vector2(tmin, vmin))
			if tmax > tmin:
				points.append(Vector2(tmax, vmax))
		else:
			points.append(Vector2(tmax, vmax))
			points.append(Vector2(tmin, vmin))
	if not found:
		return "<article><h3>%s</h3><p class='dim'>Нет данных. %s</p></article>" % [_esc(spec[1]),_esc(missing)]
	var scale := maxf(elapsed, 1.0)
	var poly := PackedStringArray()
	var picture := PackedStringArray(["<article><h3>%s</h3>" % _esc(spec[1]),
		"<svg viewBox='0 0 440 160' role='img' aria-label='%s'><path d='M38 18V130H426' fill='none' stroke='#4d6281'/>" % _esc(spec[1]),
		"<text x='3' y='18'>%.1f</text><text x='12' y='132'>0</text><text x='38' y='153'>0 с</text><text x='335' y='153'>%.1f с · %s</text>" % [peak, elapsed, _esc(spec[2])]])
	var drawn := {}
	for event in events:
		var stamp := _number(event.get("t"), NAN)
		if not is_nan(stamp) and stamp >= 0.0 and stamp <= scale:
			var x := 38.0 + clampf(stamp / scale, 0.0, 1.0) * 388.0
			var kind: String = event.get("kind","freeze")
			var color := "#fb7185" if kind == "freeze" else ("#4ade80" if kind in ["save","autosave"] else ("#a78bfa" if kind == "thermal_change" else "#60a5fa"))
			var dedup := str(roundi(x/4.0)) + color
			if drawn.has(dedup): continue
			drawn[dedup] = true
			picture.append("<path d='M%.1f 18V130' fill='none' stroke='%s' stroke-opacity='.48'><title>%s: %.1f с</title></path>" % [x,color,_esc(kind),stamp])
	for p in points:
		if is_nan(p.x):
			if not poly.is_empty():
				picture.append(_polyline(poly, spec[4]))
				poly.clear()
			continue
		poly.append("%.1f,%.1f" % [38.0 + clampf(p.x / scale, 0.0, 1.0) * 388.0, 130.0 - clampf(p.y / maxf(peak, 0.000001), 0.0, 1.0) * 108.0])
	if not poly.is_empty():
		picture.append(_polyline(poly, spec[4]))
	picture.append("</svg></article>")
	return "".join(picture)

static func _polyline(points: PackedStringArray, color: String) -> String:
	if points.size() == 1:
		var xy := points[0].split(",")
		return "<circle cx='%s' cy='%s' r='2.5' fill='%s'/>" % [xy[0], xy[1], color]
	return "<polyline fill='none' stroke='%s' stroke-width='2' points='%s'/>" % [color, " ".join(points)]

static func _number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float and is_finite(value)) or value is int else fallback

static func _esc(value: Variant) -> String:
	if value == null:
		return "н/д"
	var rendered := JSON.stringify(value) if value is Array or value is Dictionary else str(value)
	return rendered.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;").replace("'", "&#39;")
