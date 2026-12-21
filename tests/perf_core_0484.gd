extends SceneTree
func _initialize() -> void:
	var h = load("res://perf/frame_histogram.gd") if ResourceLoader.exists("res://perf/frame_histogram.gd") else null
	var d = load("res://perf/stutter_detector.gd") if ResourceLoader.exists("res://perf/stutter_detector.gd") else null
	if h == null or d == null:
		push_error("Global frame statistics / detector not implemented")
		quit(1)
		return
	var stats = h.new()
	for i in range(90): stats.push(16.0)
	if stats.summary().p99 != null: return bad("p99 floor")
	for i in range(10): stats.push(50.0)
	var a: Dictionary = stats.summary()
	if absf(a.mean_fps - 1000.0/19.4) > 0.001 or a.p95 != 50.0 or a.p99 != 50.0 or a.low_1 != 20.0 or a.p999 != null: return bad("100-frame tail")
	for i in range(900): stats.push(16.0)
	if stats.summary().p999 != 50.0 or stats.summary().low_01 != 20.0: return bad("1000-frame tail")
	var detector = d.new()
	if detector.observe(16.0, 0.016, 60, 60) != 0: return bad("smooth")
	if detector.observe(31, 0.05, 60, 60) != 1: return bad("event begins")
	if detector.observe(55, 0.08, 60, 20) != 2: return bad("spike joins")
	if detector.observe(16, 0.42, 60, 60) != 3: return bad("event closes")
	if detector.observe(27.0, 0.5, 60, 60) != 1 or detector.severity != 1: return bad("severity reset per event")
	detector.reset()
	if detector.observe(33.34, 1.0, 24, 24) != 0: return bad("normal cadence at 24 cap")
	detector.reset()
	for i in range(40):
		detector.observe(22, i * 0.022, 60, 28)
	if not detector.active: return bad("sustained low")
	print("PASS 0484 statistics and detector")
	quit(0)
func bad(message: String) -> void:
	push_error(message)
	quit(1)
