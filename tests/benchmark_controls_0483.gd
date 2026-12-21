extends SceneTree
var failures := 0
func _initialize():
	run.call_deferred()

func check(value: bool, description: String):
	if not value:
		failures += 1
		print("FAIL ", description)

func run():
	change_scene_to_file("res://benchmark/benchmark_481.tscn")
	await process_frame
	await process_frame
	var lab = current_scene
	check(lab.has_method("select_generation"), "three-generation selector exists")
	check(lab.get("photo_controls") is Control, "photo has separate controls")
	check(lab.set_target("face_eyes"), "fixed eye close-up exists")
	if failures:
		quit(1)
		return
	lab.set_target("taxi_driver")
	var transform_before: Transform3D = lab.camera.transform
	var fov: float = lab.camera.fov
	for generation in [481,482,483]:
		check(lab.select_generation(generation), "version selection " + str(generation))
		check(lab.camera.transform.is_equal_approx(transform_before), "same camera across versions")
		check(lab.camera.fov == fov, "same FOV across versions")
		check(lab.model_version() == "0.4.8." + str(generation % 10), "exact version label")
	check(not is_instance_valid(lab.old_model), "legacy instance released")
	lab._photo()
	check(lab.photo_mode and lab.photo_controls.visible and not lab.bar.visible, "photo mode frees view")
	lab._photo_fov(7.0)
	check(lab.camera.fov > fov, "photo FOV adjusts")
	lab._photo()
	check(not lab.photo_mode and lab.bar.visible and not lab.photo_controls.visible and lab.camera.fov == fov, "photo exit restores controls and FOV")
	if not failures: print("PASS 483 same-pose comparison, fixed close-ups, photo operations and UI restoration")
	lab.queue_free()
	await process_frame
	quit(1 if failures else 0)
