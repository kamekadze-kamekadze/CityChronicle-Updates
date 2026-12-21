extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("481") or FileAccess.file_exists("user://quarter.json"):
		quit(2); return
	if not ResourceLoader.exists("res://benchmark/benchmark_481.tscn"):
		print("FAIL isolated benchmark scene absent"); quit(1); return
	var route = load("res://benchmark/bench_run_481.gd")
	var tests = [1, 5, 15, 30]
	if route.DURATIONS != tests or route.MAX_SAMPLES < 2000:
		print("FAIL benchmark configuration"); quit(1); return
	var sample: Dictionary = route.statistics(PackedFloat64Array([10.0, 10.0, 10.0, 20.0, 40.0]))
	if sample.p95_ms != 40.0 or sample.mean_ms != 18.0 or sample.has("one_pct_low"):
		print("FAIL correct sample statistics and 1% sample guard"); quit(1); return
	change_scene_to_file("res://benchmark/benchmark_481.tscn")
	await process_frame
	await process_frame
	var lab = current_scene
	if lab == null or lab.preset != 2 or lab.scene_name != "street":
		print("FAIL safe default"); quit(1); return
	if not lab.set_target("apartment") or not lab.assets.has("apartment"):
		print("FAIL apartment geometry not reachable"); quit(1); return
	lab.start_benchmark(true, 1)
	if not lab.is_benchmark_running(): print("FAIL start"); quit(1); return
	lab.stop_benchmark()
	if lab.is_benchmark_running() or FileAccess.file_exists("user://quarter.json"):
		print("FAIL cancel or save isolation"); quit(1); return
	print("PASS isolated benchmark settings, assets, statistics, and cancellation")
	quit()
