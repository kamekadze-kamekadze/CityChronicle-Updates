extends RefCounted
## Optional lab diagnostics. Null means unreported, never an invented zero.
## Sample at the existing multi-second cadence, not once per rendered frame.

const AndroidGate = preload("res://perf/android_bridge_gate.gd")

const THERMAL_CRITICAL := 4 # Android PowerManager, API 29+
const MIB := 1024 * 1024

static func sample() -> Dictionary:
	var result := {
		"pss_bytes": null, "pss_source": null, "rss_bytes": null, "rss_source": null,
		"thermal_status": null, "temperature_c": null,
		"available_memory_bytes": null, "total_memory_bytes": null, "memory_source": null,
		"low_memory": null, "vulkan_supported": null, "critical": false,
		"process_cpu_ms": null, "sampled_at_usec": Time.get_ticks_usec(),
		"diagnostic_unavailable": {}, "gpu_utilization_pct": null, "godot_static_bytes": positive_or_null(OS.get_static_memory_usage()),
	}
	if OS.get_name() != "Android":
		result.diagnostic_unavailable = {"android":"Android API unavailable on this platform"}
		return result
	var memory := OS.get_memory_info()
	# Godot 4.7.2 Unix reports MemFree + SwapFree as "available".
	# Do not use that field to infer a real device low-memory condition.
	var system := _read_proc("/proc/meminfo", ["MemTotal", "MemAvailable"], 128)
	var total := int(system.get("MemTotal", memory.get("physical", -1)))
	var available := int(system.get("MemAvailable", -1))
	result.total_memory_bytes = positive_or_null(total)
	if available >= 0 and total > 0 and available <= total:
		result.available_memory_bytes = available
		result.memory_source = "proc/meminfo:MemAvailable"
	result.low_memory = memory_low(result.available_memory_bytes, result.total_memory_bytes)
	result.rss_bytes = _read_proc("/proc/self/status", ["VmRSS"], 128).get("VmRSS")
	if result.rss_bytes != null: result.rss_source = "proc/self/status:VmRSS"
	if AndroidGate.mutex.try_lock():
		_sample_java(result)
		AndroidGate.mutex.unlock()
	if result.pss_bytes == null or result.rss_bytes == null:
		var rolled := _read_proc("/proc/self/smaps_rollup", ["Pss", "Rss"], 32)
		if result.pss_bytes == null and rolled.has("Pss"):
			result.pss_bytes = rolled.Pss
			result.pss_source = "proc/self/smaps_rollup:Pss"
		if result.rss_bytes == null and rolled.has("Rss"):
			result.rss_bytes = rolled.Rss
			result.rss_source = "proc/self/smaps_rollup:Rss"
	var unavailable := {}
	if result.rss_bytes == null: unavailable.rss_bytes = "VmRSS and smaps_rollup data unavailable to this process"
	if result.available_memory_bytes == null: unavailable.available_memory_bytes = "MemAvailable and ActivityManager.MemoryInfo.availMem unavailable"
	if result.total_memory_bytes == null: unavailable.total_memory_bytes = "No physical memory value from procfs, Godot or ActivityManager.MemoryInfo.totalMem"
	if result.thermal_status == null: unavailable.thermal_status = "Android PowerManager API 29+ not exposed or bridging call unavailable"
	if result.godot_static_bytes == null: unavailable.godot_static_bytes = "Godot export template does not expose the static memory counter"
	result.diagnostic_unavailable = unavailable
	result.critical = should_stop(result.thermal_status, result.low_memory)
	return result

static func positive_or_null(value: Variant) -> Variant:
	if value is int and value > 0:
		return value
	if value is float and is_finite(value) and value > 0.0:
		return value
	return null

static func memory_low(available: Variant, total: Variant) -> Variant:
	if not (available is int and total is int and total > 0 and available >= 0 and available <= total):
		return null
	return available < maxi(128 * MIB, total >> 5)

static func should_stop(thermal: Variant, low_memory: Variant) -> bool:
	return low_memory == true or (thermal is int and thermal >= THERMAL_CRITICAL and thermal <= 6)

static func process_cpu_one_core_pct(previous: Dictionary, current: Dictionary) -> Variant:
	var a: Variant = previous.get("process_cpu_ms")
	var b: Variant = current.get("process_cpu_ms")
	var t0: Variant = previous.get("sampled_at_usec")
	var t1: Variant = current.get("sampled_at_usec")
	if not (a is int and b is int and t0 is int and t1 is int):
		return null
	if a < 0 or b < a or t0 < 0 or t1 - t0 < 250000:
		return null
	return float(b - a) * 100000.0 / float(t1 - t0)

static func configure_viewport_timing(viewport: Viewport, enabled: bool) -> void:
	if is_instance_valid(viewport) and viewport.get_viewport_rid().is_valid():
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), enabled)

static func sample_viewport_timing(viewport: Viewport) -> Dictionary:
	var result := {"render_cpu_ms": null, "render_gpu_ms": null}
	if not is_instance_valid(viewport) or not viewport.get_viewport_rid().is_valid():
		return result
	var rid := viewport.get_viewport_rid()
	result.render_cpu_ms = positive_or_null(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	result.render_gpu_ms = positive_or_null(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	return result

static func parse_kib_field(line: String, key: String) -> Variant:
	var prefix := key + ":"
	if not line.begins_with(prefix):
		return null
	var parts := line.substr(prefix.length()).replace("\t", " ").strip_edges().split(" ", false)
	if parts.size() != 2 or parts[1] != "kB" or not parts[0].is_valid_int():
		return null
	var kib := int(parts[0])
	return kib * 1024 if kib >= 0 and kib <= 9007199254740991 else null

static func _read_proc(path: String, keys: Array[String], max_lines: int) -> Dictionary:
	var result := {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return result
	# Procfs reports length zero for these virtual files; read incrementally.
	for _i in range(max_lines):
		var line := file.get_line()
		for key in keys:
			if result.has(key):
				continue
			var found: Variant = parse_kib_field(line, key)
			if found != null:
				result[key] = found
		if result.size() == keys.size() or file.eof_reached():
			break
	return result

static func _sample_java(result: Dictionary) -> void:
	if not Engine.has_singleton("JavaClassWrapper"):
		return
	var java = Engine.get_singleton("JavaClassWrapper")
	if java == null:
		return
	var debug = java.wrap("android.os.Debug")
	if _method(debug, "getPss"):
		var pss = debug.getPss()
		if _java_ok(java) and pss is int and pss > 0:
			result.pss_bytes = pss * 1024
			result.pss_source = "android.os.Debug.getPss"
	var process = java.wrap("android.os.Process")
	if _method(process, "getElapsedCpuTime"):
		var cpu = process.getElapsedCpuTime()
		if _java_ok(java) and cpu is int and cpu >= 0:
			result.process_cpu_ms = cpu
			result.sampled_at_usec = Time.get_ticks_usec()
	if not Engine.has_singleton("AndroidRuntime"):
		return
	var runtime = Engine.get_singleton("AndroidRuntime")
	if runtime == null:
		return
	var context = null
	if runtime.has_method("getApplicationContext"):
		context = runtime.getApplicationContext()
	if not _method(context, "getSystemService") and runtime.has_method("getActivity"):
		context = runtime.getActivity()
	if _method(context, "getSystemService"):
		if result.available_memory_bytes == null or result.total_memory_bytes == null:
			_sample_activity_memory(java, context, result)
		var power = context.getSystemService("power")
		# Check the actual method instead of relying on static Java field wrapping.
		if _java_ok(java) and _method(power, "getCurrentThermalStatus"):
			var thermal = power.getCurrentThermalStatus()
			if _java_ok(java) and thermal is int and thermal >= 0 and thermal <= 6:
				result.thermal_status = thermal
	if _method(context, "getPackageManager"):
		var manager = context.getPackageManager()
		if _java_ok(java) and _method(manager, "hasSystemFeature"):
			var supported = manager.hasSystemFeature("android.hardware.vulkan.version")
			if _java_ok(java) and supported is bool:
				result.vulkan_supported = supported

# Godot JavaObject wraps callable methods, not mutable instance fields.
# Use java.lang.Class.getField for the documented public MemoryInfo fields.
static func _sample_activity_memory(java: Object, context: Object, result: Dictionary) -> void:
	var activity_manager = context.getSystemService("activity")
	if not _java_ok(java) or not _method(activity_manager,"getMemoryInfo"): return
	var info_class = java.wrap("android.app.ActivityManager$MemoryInfo")
	if not _java_ok(java) or not _method(info_class,"MemoryInfo"): return
	var info = info_class.MemoryInfo()
	if not _java_ok(java) or not info is Object: return
	activity_manager.getMemoryInfo(info)
	if not _java_ok(java) or not _method(info,"getClass"): return
	var reflected_class = info.getClass()
	if not _java_ok(java) or not _method(reflected_class,"getField"): return
	var total: Variant = _read_memory_info_field(java,reflected_class,info,"totalMem")
	var avail: Variant = _read_memory_info_field(java,reflected_class,info,"availMem")
	var low: Variant = _read_memory_info_field(java,reflected_class,info,"lowMemory")
	if result.total_memory_bytes == null and total is int and total > 0:
		result.total_memory_bytes = total
	if result.available_memory_bytes == null and avail is int and avail >= 0 and (result.total_memory_bytes == null or avail <= result.total_memory_bytes):
		result.available_memory_bytes = avail
		result.memory_source = "android.app.ActivityManager.MemoryInfo.availMem"
	if low is bool:
		result.low_memory = low
	elif result.low_memory == null:
		result.low_memory = memory_low(result.available_memory_bytes,result.total_memory_bytes)

static func _read_memory_info_field(java: Object, reflected_class: Object, info: Object, label: String) -> Variant:
	var field = reflected_class.getField(label)
	if not _java_ok(java): return null
	if label == "lowMemory" and _method(field,"getBoolean"):
		var value = field.getBoolean(info)
		return value if _java_ok(java) else null
	if label != "lowMemory" and _method(field,"getLong"):
		var value = field.getLong(info)
		return value if _java_ok(java) else null
	return null

static func _java_ok(java: Object) -> bool:
	return not java.has_method("get_exception") or java.get_exception() == null

static func _method(value: Variant, method: StringName) -> bool:
	return value is Object and value.has_method("has_java_method") and value.has_java_method(method)
