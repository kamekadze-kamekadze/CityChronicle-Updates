extends RefCounted
const THRESHOLDS := [25.0,33.3,41.7,50.0,100.0,250.0,500.0,1000.0]
const MERGE_SECONDS := 0.25
const LOW_SECONDS := 0.75
var active := false
var last_bad := 0.0
var since_low := -1.0
var sustained := false
var severity := 0

# 0: normal, 1: open, 2: extend, 3: close.
func observe(ms: float, now: float, target: int, measured_fps: float) -> int:
	var low_limit := minf(30.0, 0.8 * target)
	if measured_fps >= low_limit:
		since_low = -1
	else:
		if since_low < 0: since_low = now
	sustained = since_low >= 0 and now - since_low + 0.00001 >= LOW_SECONDS
	# Thresholds always recorded. On a cap below 40, normal cadence isn't
	# a stutter: only frames significantly slower than the configured budget.
	var budget := 1000.0 / maxi(1, target)
	var limit := maxf(1.35 * budget, 25.0) if target >= 40 else maxf(1.2 * budget, 25.0)
	var bad := ms > limit or sustained or ms > 33.3 and ms >= 1.55 * budget
	if target < 40 and ms > 33.3 and measured_fps >= low_limit:
		# Preserve fixed-threshold outliers only when outside expected cap cadence.
		bad = bad or ms > budget * 1.1
	if bad:
		var level := 0
		for threshold in THRESHOLDS:
			if ms <= threshold: break
			level += 1
		last_bad = now
		if not active:
			active = true
			severity = level
			return 1
		severity = maxi(severity, level)
		return 2
	if active and now - last_bad > MERGE_SECONDS:
		active = false
		return 3
	return 0

func reset() -> void:
	active = false
	last_bad = 0
	since_low = -1
	sustained = false
	severity = 0
