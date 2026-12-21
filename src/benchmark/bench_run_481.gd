extends RefCounted
const DURATIONS := [1, 5, 15, 30]
const MAX_SAMPLES := 160000
static func statistics(data: PackedFloat64Array) -> Dictionary:
	if data.is_empty(): return {}
	var sorted := data.duplicate()
	sorted.sort()
	var sum := 0.0
	for sample in data: sum += sample
	var result := {"samples": data.size(), "mean_ms": sum / data.size(),
		"fps": 1000.0 * data.size() / maxf(0.001, sum),
		"p95_ms": sorted[ceili(data.size() * 0.95) - 1]}
	if data.size() >= 100:
		result.p99_ms = sorted[ceili(data.size() * 0.99) - 1]
		var k := maxi(1, ceili(sorted.size() / 100.0))
		var tail := 0.0
		for i in range(sorted.size() - k, sorted.size()): tail += sorted[i]
		result.one_pct_low = 1000 * k / maxf(0.001, tail)
	return result

static func format_value(value) -> String:
	return "н/д" if value == null else "%.1f" % float(value)

static func device() -> Dictionary:
	var caps := {}
	var backend := str(RenderingServer.get_current_rendering_method())
	var driver := str(RenderingServer.get_current_rendering_driver_name())
	caps["renderer"] = backend
	caps["driver"] = driver
	# Compatibility cannot tell us whether this phone also supports Vulkan.
	caps["vulkan"] = "активен" if driver == "vulkan" else "не определено"
	caps["model"] = OS.get_model_name()
	caps["platform"] = OS.get_name()
	caps["version"] = OS.get_version()
	caps["cpu"] = OS.get_processor_name()
	caps["cpu_count"] = OS.get_processor_count()
	caps["gpu"] = RenderingServer.get_video_adapter_name()
	var view := DisplayServer.screen_get_size()
	caps["screen_px"] = [view.x, view.y]
	var refresh := DisplayServer.screen_get_refresh_rate()
	caps["refresh_hz"] = refresh if refresh > 0.0 else null
	var mem := OS.get_memory_info()
	var physical := int(mem.get("physical", 0))
	caps["physical_memory_bytes"] = physical if physical > 0 else null
	# No unsupported device temperature permission or fabricated readings.
	caps["thermal"] = null
	return caps

static func render_counters(view: Viewport) -> Dictionary:
	var video := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	var memory := int(OS.get_static_memory_usage())
	var cpu := float(RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid()))
	var gpu := float(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
	return {
		"draws": view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objects": view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		"primitives": view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"godot_static_bytes": memory if memory > 0 else null,
		"render_cpu_ms": cpu if cpu > 0.0 else null,
		"render_gpu_ms": gpu if gpu > 0.0 else null,
		"gpu_bytes": video if video > 0 else null,
	}

static func save_report(path: String, data: Dictionary) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	return f.get_error()
