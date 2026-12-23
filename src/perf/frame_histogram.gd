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

# Traverse from worst frames to median once, resolving percentile ranks
# and both low-FPS tails with the same original bucket arithmetic.
func summary() -> Dictionary:
	var data := {"samples":frames, "mean_fps": null, "min_fps":null, "max_fps":null, "low_1":null, "low_01":null, "p50":null,"p95":null,"p99":null,"p999":null,"max_frame_ms":null}
	if frames == 0:return data
	data.mean_fps=1000.0*frames/total
	data.min_fps=1000.0/slowest
	data.max_fps=1000.0/fastest
	data.max_frame_ms=slowest
	if frames<2:return data
	var rank50:=ceili(frames*.50)
	var rank95:=ceili(frames*.95) if frames>=20 else -1
	var rank99:=ceili(frames*.99) if frames>=100 else -1
	var rank999:=ceili(frames*.999) if frames>=1000 else -1
	var tail1:=ceili(frames*.01) if frames>=100 else 0
	var tail01:=ceili(frames*.001) if frames>=1000 else 0
	var left1:=tail1
	var left01:=tail01
	var sum1:=0.0
	var sum01:=0.0
	var above:=frames
	for i in range(_bin_for(slowest),_bin_for(fastest)-1,-1):
		var count:=counts[i]
		if count==0:continue
		var below:=above-count
		var value:=sums[i]/count
		if below<rank999 and above>=rank999:data.p999=value
		if below<rank99 and above>=rank99:data.p99=value
		if below<rank95 and above>=rank95:data.p95=value
		if left1>0:
			var take:=mini(left1,count)
			sum1+=sums[i]*float(take)/count
			left1-=take
		if left01>0:
			var take:=mini(left01,count)
			sum01+=sums[i]*float(take)/count
			left01-=take
		if below<rank50 and above>=rank50:
			data.p50=value
			break
		above=below
	if tail1>0:data.low_1=1000.0*tail1/sum1
	if tail01>0:data.low_01=1000.0*tail01/sum01
	return data

# The existing extrema bound populated histogram buckets exactly. No additional per-frame bookkeeping.
func _bin_for(ms: float) -> int:
	return int(ms * 4.0) if ms < 250.0 else mini(BINS - 1, FINE + int((ms - 250.0) / 10.0))
