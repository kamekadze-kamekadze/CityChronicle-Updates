extends SceneTree
const Histogram=preload("res://perf/frame_histogram.gd")
class LegacyHistogram extends Histogram:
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

func _initialize():
	seed(496)
	var old:=LegacyHistogram.new()
	var candidate:=Histogram.new()
	if old.summary()!=candidate.summary():quit(2);return
	for i in 10000:
		var v:=randf_range(.25,80.) if i%97 else randf_range(100.,4000.)
		old.push(v);candidate.push(v)
		if old.summary()!=candidate.summary():printerr("FAIL exact histogram parity ",i,old.summary(),candidate.summary());quit(3);return
	var results:Array=[]
	for pattern in 3:
		old=LegacyHistogram.new();candidate=Histogram.new()
		for i in 10000:
			var v:=15.0+float(i%50)*.1
			if pattern==1 and i%13==0:v=31.+float(i%160)*.133
			if pattern==2 and i%997==0:v=2800.
			old.push(v);candidate.push(v)
		var a:Array=[];var b:Array=[]
		for rep in 5:
			for side in ([0,1] if rep%2==0 else [1,0]):
				var h=old if side==0 else candidate
				var t:=Time.get_ticks_usec()
				for n in 1000:h.summary()
				(a if side==0 else b).append(Time.get_ticks_usec()-t)
		results.append({"pattern":pattern,"old_us":a,"candidate_us":b,"summary":old.summary()})
	print("HISTOGRAM_REVERSE_0496 ",JSON.stringify(results))
	quit()
