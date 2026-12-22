extends SceneTree
const Histogram = preload("res://perf/frame_histogram.gd")
func _initialize() -> void:
	var sets: Array[PackedFloat64Array] = []
	var regular := PackedFloat64Array()
	var spikes := PackedFloat64Array()
	var extreme := PackedFloat64Array()
	for n in 10000:
		var v := 15.0 + float(n % 50) * 0.1
		regular.append(v)
		spikes.append(31.0 + float(n % 160) * 0.133 if n % 13 == 0 else v)
		extreme.append(2800.0 if n % 997 == 0 else v)
	sets = [regular,spikes,extreme]
	var totals := []
	for values in sets:
		var histogram = Histogram.new()
		for point in values: histogram.push(point)
		var ref = histogram.summary()
		print("SUMMARY ", JSON.stringify(ref))
		var runs := []
		for i in 3:
			var start := Time.get_ticks_usec()
			for j in 5000:
				if histogram.summary() != ref:
					push_error("non-deterministic summary")
					quit(1)
					return
			runs.append(Time.get_ticks_usec()-start)
		totals.append(runs)
	print("TIMES_USEC ", JSON.stringify(totals))
	quit(0)
