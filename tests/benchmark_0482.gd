extends SceneTree
func _initialize(): run.call_deferred()
func require(value: bool, detail: String) -> bool:
	if not value: print("FAIL ",detail)
	return value
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("482") or FileAccess.file_exists("user://quarter.json"):
		quit(2); return
	if not ResourceLoader.exists("res://benchmark/inspection_482.gd"):
		print("FAIL comparison cameras not implemented"); quit(1); return
	change_scene_to_file("res://benchmark/benchmark_481.tscn")
	await process_frame
	await process_frame
	var lab = current_scene
	if not require(lab.preset == 2 and lab.set_target("taxi_driver"),"safe initial profile and new camera"): quit(1); return
	var camera: Transform3D = lab.camera.transform
	var cafe_visible: bool = lab.assets.cafe.visible
	if not require(lab._use_legacy(true) and is_instance_valid(lab.old_model) and lab.camera.transform.is_equal_approx(camera) and lab.assets.cafe.visible == cafe_visible,"comparison loads same-pose 481 asset"): quit(1); return
	if not require(lab._use_legacy(false) and not is_instance_valid(lab.old_model) and lab.camera.transform.is_equal_approx(camera),"switch back releases model without moving camera"): quit(1); return
	lab._start_limit()
	if not require(lab.is_benchmark_running() and lab.is_limits,"explicit stepped GPU test"): quit(1); return
	lab.stop_benchmark()
	if not require(not lab.is_limits and lab.preset==2 and not FileAccess.file_exists("user://quarter.json"),"cancel safely and preserve world's save"): quit(1); return
	print("PASS A/B exact camera, old resources freed, safe GPU limits and world isolation")
	quit()
