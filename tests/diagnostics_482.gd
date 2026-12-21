extends SceneTree
const Metrics = preload("res://benchmark/android_metrics_482.gd")
var failures := 0

func _initialize() -> void:
	_check(Metrics.parse_kib_field("VmRSS:\t   765 kB", "VmRSS") == 783360, "RSS kiB to bytes")
	_check(Metrics.parse_kib_field("Pss_Dirty: 87 kB", "Pss") == null, "no prefix collisions")
	_check(Metrics.parse_kib_field("Pss: -1 kB", "Pss") == null, "invalid negative counter")
	_check(Metrics.parse_kib_field("Pss: 12 MB", "Pss") == null, "unexpected units")
	_check(Metrics.parse_kib_field("MemAvailable: 0 kB", "MemAvailable") == 0, "confirmed zero availability")
	_check(Metrics.positive_or_null(0) == null and Metrics.positive_or_null(NAN) == null, "unavailable counter")
	_check(Metrics.memory_low(127 * Metrics.MIB, 4096 * Metrics.MIB) == true, "low memory below floor")
	_check(Metrics.memory_low(128 * Metrics.MIB, 4096 * Metrics.MIB) == false, "floor boundary")
	_check(Metrics.memory_low(200 * Metrics.MIB, 8192 * Metrics.MIB) == true, "scaled memory floor")
	_check(Metrics.memory_low(null, 8192 * Metrics.MIB) == null, "unknown memory remains unknown")
	_check(not Metrics.should_stop(null, null) and not Metrics.should_stop(3, false), "not stopped without threshold")
	_check(Metrics.should_stop(4, null) and Metrics.should_stop(null, true), "positive watchdog evidence")
	_check(not Metrics.should_stop(9, null), "invalid thermal level")
	var old := {"process_cpu_ms": 100, "sampled_at_usec": 1000000}
	var current := {"process_cpu_ms": 1600, "sampled_at_usec": 2000000}
	_check(is_equal_approx(Metrics.process_cpu_one_core_pct(old, current), 150.0), "multicore process CPU percentage")
	_check(Metrics.process_cpu_one_core_pct(current, old) == null and Metrics.process_cpu_one_core_pct(old, {}) == null, "invalid process timing")
	var result := Metrics.sample()
	_check(result.has("critical") and result.has("rss_bytes"), "stable schema")
	if OS.get_name() == "Linux":
		var proc := Metrics._read_proc("/proc/self/status", ["VmRSS"], 128)
		_check(proc.get("VmRSS", 0) > 0, "read zero-size Linux process virtual file")
	if OS.get_name() != "Android":
		_check(result.pss_bytes == null and result.rss_bytes == null and result.thermal_status == null and result.gpu_utilization_pct == null, "no simulated Android values")
	_check(Metrics.sample_viewport_timing(null) == {"render_cpu_ms": null, "render_gpu_ms": null}, "missing viewport is safe")
	if failures == 0:
		print("diagnostics_482 PASS")
	quit(1 if failures else 0)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
