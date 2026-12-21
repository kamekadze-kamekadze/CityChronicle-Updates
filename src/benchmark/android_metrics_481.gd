extends RefCounted
## Optional Android diagnostics for the experimental benchmark only.
## Android uses a system-reported severity, not an absolute temperature.
## Query at a bounded cadence outside frame sampling; smaps/PSS can be expensive.
const THERMAL_CRITICAL := 4 # PowerManager.THERMAL_STATUS_CRITICAL, API 29+.

static func sample() -> Dictionary:
	var result := {
		"pss_bytes": null,
		"thermal_status": null,
		"available_memory_bytes": null,
		"total_memory_bytes": null,
		"low_memory": null,
		"vulkan_supported": null,
		"critical": false,
	}
	if OS.get_name() != "Android" or not Engine.has_singleton("JavaClassWrapper") or not Engine.has_singleton("AndroidRuntime"):
		return result
	var java = Engine.get_singleton("JavaClassWrapper")
	var runtime = Engine.get_singleton("AndroidRuntime")
	if java == null or runtime == null:
		return result

	var debug = java.wrap("android.os.Debug")
	if debug != null and debug.has_java_method("getPss"):
		var pss_kib = debug.getPss()
		if java.get_exception() == null and typeof(pss_kib) == TYPE_INT and pss_kib > 0:
			result.pss_bytes = pss_kib * 1024

	var context = runtime.getApplicationContext()
	if not _method(context, "getSystemService"):
		return result
	var versions = java.wrap("android.os.Build$VERSION")
	if versions != null:
		var sdk = versions.SDK_INT
		if typeof(sdk) == TYPE_INT and sdk >= 29:
			var power = context.getSystemService("power")
			if java.get_exception() == null and _method(power, "getCurrentThermalStatus"):
				var level = power.getCurrentThermalStatus()
				if java.get_exception() == null and typeof(level) == TYPE_INT and level >= 0 and level <= 6:
					result.thermal_status = level
					result.critical = level >= THERMAL_CRITICAL

	var memory = context.getSystemService("activity")
	if java.get_exception() == null and _method(memory, "getMemoryInfo"):
		var memory_class = java.wrap("android.app.ActivityManager$MemoryInfo")
		if memory_class != null:
			var info = memory_class.MemoryInfo()
			if java.get_exception() == null and info != null:
				memory.getMemoryInfo(info)
				if java.get_exception() == null:
					var available = info.availMem
					var total = info.totalMem
					var low = info.lowMemory
					if typeof(available) == TYPE_INT and available >= 0:
						result.available_memory_bytes = available
					if typeof(total) == TYPE_INT and total > 0:
						result.total_memory_bytes = total
					if typeof(low) == TYPE_BOOL:
						result.low_memory = low
						result.critical = result.critical or low

	if _method(context, "getPackageManager"):
		var manager = context.getPackageManager()
		if java.get_exception() == null and _method(manager, "hasSystemFeature"):
			var supported = manager.hasSystemFeature("android.hardware.vulkan.version")
			if java.get_exception() == null and typeof(supported) == TYPE_BOOL:
				result.vulkan_supported = supported
	return result

static func _method(value, method: StringName) -> bool:
	if value == null or not value is Object or not value.has_method("get_java_class"):
		return false
	var typ = value.get_java_class()
	return typ != null and typ.has_java_method(method)
