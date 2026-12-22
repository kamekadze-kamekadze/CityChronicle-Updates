extends SceneTree

func _initialize() -> void:
	var s = load("res://render_scale_048.gd").new()
	if not s.has_method("observe_metrics"):
		print("FAIL adaptive controller lacks measured bottleneck classification"); quit(1); return
	s.configure(1.0,60,0.6)
	for i in 140: s.observe_metrics(0.035, 8.0, 31.0, null, false)
	if s.scale != 1.0: print("FAIL CPU-bound workload reduced resolution");quit(2);return
	for i in 140: s.observe_metrics(0.027, 24.0, 5.0, null, false)
	if s.scale >= 1.0: print("FAIL sustained GPU-bound workload did not reduce resolution");quit(3);return
	var reduced:float=s.scale
	for i in 800: s.observe_metrics(1.0/60, 8.0, 3.0, 3, true)
	if s.scale != reduced: print("FAIL thermal/memory pressure caused upshift");quit(4);return
	for i in 800: s.observe_metrics(1.0/60, 8.0, 3.0, 0, false)
	if s.scale <= reduced or s.scale>1.0: print("FAIL controlled recovery");quit(5);return
	print("PASS adaptive GPU/CPU classification, thermal/memory guard and hysteresis")
	quit()
