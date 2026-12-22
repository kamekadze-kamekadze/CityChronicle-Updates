extends RefCounted
## Telemetry reports are local and inert. Explicit Android Share uses the owning
## package's existing read-only FileProvider grant for only the selected export.

const ROOT := "user://performance/exports"
const MAX_EXPORT_BYTES := 32 * 1024 * 1024
const MAX_EXPORT_FILES := 12
const MAX_POINTS := 16384
const MAX_EVENTS := 600
const MAX_LOCATIONS := 384
const MAX_EVENT_CONTEXT := 160
const MIB := 1048576.0
const METRIC_KEYS := [
	"t", "fps", "fps_now", "mean_fps", "min_fps", "max_fps", "frame_ms", "instant_frame_ms", "mean_frame_ms", "max_frame_ms", "low_1", "low_01",
	"p50", "p95", "p99", "p999", "p50_ms", "p95_ms", "p99_ms", "p999_ms", "frames", "samples", "count", "frame_count",
	"render_cpu_ms", "render_gpu_ms", "process_ms", "physics_ms", "physics_process_ms", "draw_calls", "objects", "primitives",
	"npc_registry", "npc_active", "npc_visible", "npc_navigation", "npc_animated", "npc_simplified", "npc_animation",
	"godot_bytes", "godot_static_bytes", "pss_bytes", "rss_bytes", "gpu_bytes", "gpu_memory_bytes", "available_memory_bytes",
	"pss_peak_bytes", "rss_peak_bytes", "gpu_peak_bytes", "thermal_status", "thermal", "real_refresh_hz", "refresh_hz", "fps_cap", "vsync",
	"renderer", "renderer_driver", "driver", "profile", "render_width", "render_height", "render_size", "render_scale",
	"viewport", "resolution", "screen_px", "resources", "low_memory", "loading", "pss_source", "rss_source", "memory_source", "gpu_memory_source", "stutters", "target_fps", "target_budget_ms",
	"duration_ms", "duration_seconds", "dropped_events", "series_resolution_sec", "frame_id", "sample_frame_id", "sample_usec", "monotonic_usec", "aggregate_id", "sample_age_ms", "physical_memory_bytes", "total_memory_bytes", "npc_decorative", "markers", "sampled_at_usec", "diagnostic_reasons", "diagnostic_unavailable", "autosave_diagnostics", "resource_diagnostics",
]
const CONTEXT_KEYS := ["location", "phase", "scene", "action", "profile", "tag", "label", "kind", "name", "reason",
	"confidence", "peak_ms", "severity", "start_t", "end_t", "duration_ms", "peak_frames", "observed_frames", "sample_age_ms",
	"render_target", "loading", "fps_below_30", "time", "cpu_ms", "gpu_ms", "ts", "resource_loading", "type", "utc", "sustained", "truncated", "window_complete", "window_state", "event_id", "start_frame_id", "peak_frame_id", "end_frame_id", "category", "reason_status", "scope_id", "metric_source", "cause_status", "event_kind"]
const DEVICE_KEYS := ["model", "device_model", "manufacturer", "os", "android", "os_version", "android_version", "processor",
	"gpu", "gpu_name", "driver", "cpu", "cpu_name", "cpu_threads", "cpu_count", "adapter", "renderer", "total_memory_bytes", "physical_memory_bytes", "mobile_vulkan", "vulkan", "resolution", "screen_px", "platform", "version"]
const SUBSYSTEM_KEYS := ["npc_ai", "npc", "ai", "pathfinding", "npc_routes", "npc_animation", "economy", "needs", "physics", "animation",
	"animations", "transport", "lighting", "resources", "resource_load", "loading", "spawn", "despawn", "object_create", "object_delete", "save",
	"autosave", "ui", "network", "transition", "textures", "texture_load", "shader_compile", "shader", "telemetry_memory", "npc_visual", "world_load", "save_snapshot", "save_serialize", "save_compress", "save_checksum", "save_write", "save_flush", "save_atomic_replace", "save_backup", "save_validation", "save_main_thread_wait", "save_total", "resource_request", "resource_wait", "resource_ready", "scene_instantiate", "scene_attach", "world_restore", "npc_initialize", "npc_visual_create", "animation_initialize", "navigation_initialize", "shader_warmup", "scene_cleanup"]
const JOB_KEYS := ["active", "queued", "coalesced", "errors", "completed", "cancelled", "job_elapsed_us", "wait_us", "main_thread_wait_us", "active_tasks", "queue_size", "loaded_bytes", "objects_created", "requests", "ready", "waiting", "loaded", "load_count", "budget_usec", "resource_count", "wait_usec", "elapsed_usec", "load_usec"]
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
]
const METRIC_NAMES := {
	"fps": "FPS", "fps_now": "Текущий FPS", "mean_fps": "Средний FPS", "low_1": "1% Low", "low_01": "0,1% Low",
	"p50": "P50, мс", "p95": "P95, мс", "p99": "P99, мс", "p999": "P99.9, мс", "frame_ms": "Время кадра, мс",
	"render_cpu_ms": "CPU Render Time, мс", "render_gpu_ms": "GPU Render Time, мс", "process_ms": "Process Time, мс",
	"physics_ms": "Physics Process Time, мс", "draw_calls": "Draw Calls", "objects": "Объекты", "primitives": "Примитивы",
	"npc_registry": "NPC в реестре", "npc_active": "Активные NPC", "npc_visible": "Видимые NPC", "npc_navigation": "NPC с навигацией",
	"npc_animated": "NPC с анимацией", "npc_animation": "NPC с анимацией", "npc_simplified": "Упрощённые NPC",
	"pss_bytes": "PSS, байт", "rss_bytes": "RSS, байт", "gpu_bytes": "Учёт GPU, байт", "available_memory_bytes": "Доступная память, байт",
	"godot_static_bytes": "Godot Memory, байт", "thermal_status": "Термальный статус", "fps_cap": "Лимит FPS",
	"refresh_hz": "Дисплей, Гц", "vsync": "VSync", "renderer": "Рендерер", "profile": "Графический профиль",
}

static func safe_report(raw: Dictionary) -> Dictionary:
	var result := _flat(raw, ["schema", "schema_version", "session_id", "version", "version_code", "started_at", "ended_at",
		"duration_seconds", "event_count", "dropped_events", "series_resolution_sec", "series_stride", "timeline_offset", "pending_event_windows",
		"target_fps", "observer_mean_us", "observer_max_us", "checkpoint_snapshot_ms", "physical_android", "background_seconds"])
	for key in ["thresholds_ms", "threshold_counts"]:
		if raw.get(key) is Array:
			var numbers: Array = []
			for value in raw[key].slice(0, 8):
				if (value is int or value is float) and is_finite(float(value)): numbers.append(value)
			result[key] = numbers
	result["summary"] = _point(raw.get("summary"), METRIC_KEYS + CONTEXT_KEYS)
	result["steady_summary"] = _point(raw.get("steady_summary"), METRIC_KEYS + CONTEXT_KEYS)
	result["device"] = _flat(raw.get("device"), DEVICE_KEYS + METRIC_KEYS)
	result["sources"] = _scrub_map(raw.sources, METRIC_KEYS + DEVICE_KEYS + ["scope_us", "shader_compile", "texture_load"]) if raw.get("sources") is Dictionary else {}
	result["series"] = _rows(raw.get("series"), METRIC_KEYS + CONTEXT_KEYS, MAX_POINTS)
	result["events"] = _rows(raw.get("events"), METRIC_KEYS + CONTEXT_KEYS, MAX_EVENTS, true)
	result["locations"] = _rows(raw.get("locations"), METRIC_KEYS + CONTEXT_KEYS, MAX_LOCATIONS)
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

static func html_text(raw: Dictionary) -> String:
	var report := safe_report(raw)
	var elapsed := maxf(0, _number(report.get("duration_seconds"), 0.0))
	var series: Array = report.series
	if not series.is_empty():
		elapsed = maxf(elapsed, _number(series[-1].get("t"), 0.0))
	var html := PackedStringArray([
		"<!doctype html><html lang='ru'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>",
		"<meta http-equiv='Content-Security-Policy' content=\"default-src 'none'; style-src 'unsafe-inline'\"><title>CityChronicle: производительность</title>",
		"<style>:root{color-scheme:dark}*{box-sizing:border-box}body{margin:auto;max-width:1150px;padding:1rem;font:16px system-ui;color:#e2e8f0;background:#0b1425}h1,h2{line-height:1.2}small,.dim{color:#a8b8d3}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,320px),1fr));gap:.8rem}section,article{background:#142036;border-radius:10px;padding:1rem;margin:.6rem 0}article h3{margin:0 0 .6rem}svg{display:block;width:100%;height:auto}svg text{fill:#a8b8d3;font:13px system-ui}.scroll{overflow:auto}table{border-collapse:collapse;white-space:nowrap;width:100%}th,td{text-align:left;padding:.45em .75em;border-bottom:1px solid #304261;vertical-align:top}td.wrap{white-space:normal;min-width:180px}dl{display:grid;grid-template-columns:minmax(120px,1fr) 1fr;gap:.35em;padding:0;margin:.5em 0}dd{margin:0;overflow-wrap:anywhere}summary{cursor:pointer}</style>",
		"<h1>CityChronicle: производительность</h1><p class='dim'>Версия %s · %s · %.1f с активной сессии</p>" % [
			_esc(report.get("version")), _esc(report.get("started_at")), elapsed],
		"<section><h2>Сводка</h2>", _details(report.summary), "<h3>Стабильный игровой процесс</h3>", _details(report.steady_summary), "</section>",
		"<h2>Графики сессии</h2><p class='dim'>Красные отметки показывают интервалы, в которых обнаружена просадка. Графики отражают выборки; пропуски означают недоступность измерения. CPU/GPU Render Time не равны полной загрузке процессоров. Учёт GPU движком не равен выделенной видеопамяти на устройствах с общей памятью.</p><div class='grid'>",
	])
	for chart in CHARTS:
		html.append(_chart(series, report.events, elapsed, chart))
	html.append("</div><section><h2>Просадки</h2><p class='dim'>Причина и уверенность — предположение по сопутствующим измерениям, а не доказательство.</p>")
	var chronology: Array = report.events
	html.append(_table(chronology, ["event_id", "t", "end_t", "location", "phase", "action", "peak_ms", "duration_ms", "reason", "confidence", "window_state"],
		["ID", "Начало, с", "Окончание, с", "Локация", "Режим", "Действие", "Пик, мс", "Длительность, мс", "Предполагаемая причина", "Уверенность", "Окно"]))
	for event in chronology:
		if not event.has("evidence") and not event.has("stamps") and not event.has("metrics"):
			continue
		html.append("<details><summary>%.1f с: %s · контекст события</summary><p>Окно: %d выборок%s.</p>%s<p>События: %s</p><p>Замеры подсистем (мкс): %s</p></details>" % [
			_number(event.get("t"), 0.0), _esc(event.get("location")), event.get("window", []).size(),
			" (неполное)" if event.get("window_complete") != true else "", _details(event.get("metrics", {})),
			_esc(event.get("stamps")), _esc(event.get("evidence"))])
	var ranked: Array = report.locations
	ranked.sort_custom(func(a, b): return _number(a.get("p99"), -1.0) > _number(b.get("p99"), -1.0))
	html.append("</section><section><h2>Проблемные локации</h2><p class='dim'>Сортировка по P99, недоступные значения в конце. Загрузка, пауза и переходы отмечены отдельно.</p>")
	html.append(_table(ranked, ["location", "phase", "duration_seconds", "mean_fps", "low_1", "p95", "p99", "stutters", "max_frame_ms", "pss_peak_bytes", "subsystems"],
		["Локация", "Режим", "Время, с", "Средний FPS", "1% Low", "P95, мс", "P99, мс", "Просадки", "Макс., мс", "Пик PSS, байт", "Подсистемы"]))
	var npc_only := {}
	for k in ["npc_registry", "npc_active", "npc_visible", "npc_navigation", "npc_animated", "npc_animation", "npc_simplified"]:
		if report.summary.has(k):
			npc_only[k] = report.summary[k]
	html.append("</section><section><h2>NPC</h2>" + _details(npc_only) + "</section>")
	var settings: Dictionary = report.device.duplicate()
	for key in ["renderer", "profile", "resolution", "fps_cap", "vsync", "refresh_hz", "pss_source", "rss_source", "memory_source"]:
		if report.summary.has(key):
			settings[key] = report.summary[key]
	html.append("<section><h2>Устройство и настройки</h2>" + _details(settings) + "</section>")
	html.append("<section><h2>Источники измерений</h2>" + _details(report.sources) + "</section></html>")
	return "".join(html)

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
		result["diagnostic_unavailable"] = _scrub_map(raw.diagnostic_unavailable, METRIC_KEYS + DEVICE_KEYS)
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
			if key in ["resolution", "screen_px"] and value is Array and value.size() == 2 and value[0] is int and value[1] is int:
				result[key] = value.duplicate()
			elif value is Vector2i or value is Vector2:
				result[key] = "%s×%s" % [value.x, value.y]
			else:
				result[key] = _scalar(value)
	return result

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

static func _details(values: Dictionary) -> String:
	if values.is_empty():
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

static func _chart(series: Array, events: Array, elapsed: float, spec: Array) -> String:
	var key: String = spec[0]
	var points := PackedVector2Array()
	var peak := 0.0
	var found := false
	# Bound SVG to approximately 1440 points per chart. Preserve troughs and peaks.
	var stride := maxi(1, ceili(float(series.size()) / 720.0))
	for offset in range(0, series.size(), stride):
		var vmin := INF
		var vmax := -INF
		var tmin := 0.0
		var tmax := 0.0
		for i in range(offset, mini(series.size(), offset + stride)):
			var point: Dictionary = series[i]
			var value := _number(point.get(key), NAN) / float(spec[3])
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
		return "<article><h3>%s</h3><p class='dim'>Недостаточно данных.</p></article>" % _esc(spec[1])
	var scale := maxf(elapsed, 1.0)
	var poly := PackedStringArray()
	var picture := PackedStringArray(["<article><h3>%s</h3>" % _esc(spec[1]),
		"<svg viewBox='0 0 440 160' role='img' aria-label='%s'><path d='M38 18V130H426' fill='none' stroke='#4d6281'/>" % _esc(spec[1]),
		"<text x='3' y='18'>%.1f</text><text x='12' y='132'>0</text><text x='38' y='153'>0 с</text><text x='335' y='153'>%.1f с · %s</text>" % [peak, elapsed, _esc(spec[2])]])
	for event in events:
		var stamp := _number(event.get("t"), NAN)
		if not is_nan(stamp):
			var x := 38.0 + clampf(stamp / scale, 0.0, 1.0) * 388.0
			picture.append("<path d='M%.1f 18V130' fill='none' stroke='#fb7185' stroke-opacity='.48'/>" % x)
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
