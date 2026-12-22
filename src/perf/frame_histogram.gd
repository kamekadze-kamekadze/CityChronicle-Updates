extends RefCounted

# 0.25 ms buckets through 250 ms; 10 ms buckets through 2 seconds.
# Overflow keeps exact sum/max. Buckets never allocate after construction.
const FINE := 1000
const BINS := 1176
var counts := PackedInt64Array()
var sums := PackedFloat64Array()
var frames := 0
var total := 0.0
var fastest := INF
var slowest := 0.0

func _init() -> void:
	counts.resize(BINS)
	sums.resize(BINS)

func push(ms: float) -> void:
	var index := int(ms * 4.0) if ms < 250.0 else mini(BINS - 1, FINE + int((ms - 250.0) / 10.0))
	counts[index] += 1
	sums[index] += ms
	frames += 1
	total += ms
	fastest = minf(fastest, ms)
	slowest = maxf(slowest, ms)

func summary() -> Dictionary:
	var data := {"samples":frames, "mean_fps": null, "min_fps":null, "max_fps":null, "low_1":null, "low_01":null, "p50":null,"p95":null,"p99":null,"p999":null,"max_frame_ms":null}
	if frames == 0: return data
	data.mean_fps = 1000.0 * frames / total
	data.min_fps = 1000.0 / slowest
	data.max_fps = 1000.0 / fastest
	data.max_frame_ms = slowest
	var seen := 0
	var rank50 := ceili(frames * 0.50) if frames >= 2 else -1
	var rank95 := ceili(frames * 0.95) if frames >= 20 else -1
	var rank99 := ceili(frames * 0.99) if frames >= 100 else -1
	var rank999 := ceili(frames * 0.999) if frames >= 1000 else -1
	for i in range(_bin_for(fastest),_bin_for(slowest)+1):
		if counts[i] == 0: continue
		var value := sums[i] / counts[i]
		if seen < rank50 and seen + counts[i] >= rank50: data.p50 = value
		if seen < rank95 and seen + counts[i] >= rank95: data.p95 = value
		if seen < rank99 and seen + counts[i] >= rank99: data.p99 = value
		if seen < rank999 and seen + counts[i] >= rank999: data.p999 = value
		seen += counts[i]
		if seen == frames: break
	if frames >= 100: data.low_1 = _tail(ceili(frames * 0.01))
	if frames >= 1000: data.low_01 = _tail(ceili(frames * 0.001))
	return data

func _tail(count: int) -> float:
	var remaining := count
	var total_ms := 0.0
	for i in range(_bin_for(slowest), _bin_for(fastest)-1, -1):
		if counts[i] == 0: continue
		var take := mini(remaining, counts[i])
		total_ms += sums[i] * float(take) / counts[i]
		remaining -= take
		if remaining == 0: break
	return 1000.0 * count / total_ms

# The existing extrema bound populated histogram buckets exactly. No additional per-frame bookkeeping.
func _bin_for(ms: float) -> int:
	return int(ms * 4.0) if ms < 250.0 else mini(BINS - 1, FINE + int((ms - 250.0) / 10.0))
