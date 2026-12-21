extends SceneTree
const Bench = preload("res://benchmark/bench_run_481.gd")
const CATALOG := ["house","cafe_inner","bus","taxi_side","face","apartment"]
const DETAILS := ["face_eyes","hair_front","hair_side","hair_back","hair_top","actor_hand","actor",
	"taxi_front","taxi_rear","taxi_top","taxi_wheel","taxi_driver","taxi_passenger","bus_inner",
	"bed_detail","living_detail","bedroom","living","kitchen","bathroom","apartment_eye","street"]
var output := ""
var filter := PackedStringArray()
var captured := 0
func _initialize():
	output = OS.get_environment("CC483_CAPTURE")
	filter = OS.get_environment("CC483_CASES").split(",",false)
	if DisplayServer.get_name() == "headless" or not output.is_absolute_path() or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func capture(lab, label: String, target_name: String, tier: int, daytime: int, model: int):
	if not filter.is_empty() and label not in filter: return true
	if not lab.set_target(target_name) or not lab.select_generation(model): return false
	lab._set_preset(tier)
	lab._time(daytime)
	lab._animate(0.48,0.0)
	var tr: Transform3D = lab.camera.transform
	var fov: float = lab.camera.fov
	var resolution: Vector2 = root.get_visible_rect().size
	var sample := PackedFloat64Array()
	for i in range(12):
		var stamp := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if i >= 4: sample.append(float(Time.get_ticks_usec()-stamp)/1000.0)
	var picture := root.get_texture().get_image()
	if picture == null or picture.save_png(output.path_join(label + ".png")) != OK: return false
	var payload := Bench.statistics(sample)
	payload.merge(Bench.render_counters(root))
	payload.merge({"version":lab.model_version(),"scene":target_name, "camera":str(tr),
		"fov":fov,"renderer":lab.renderer, "preset":tier, "time":daytime, "resolution":str(resolution),
		"quality":lab.quality.duplicate(), "asset_load_ms":lab.elapsed_load_ms.duplicate(),
		"measurement":"software fixed render; short sample"})
	if Bench.save_report(output.path_join(label + ".json"),payload) != OK: return false
	print("PASS ", label, " ", lab.renderer, " ", payload.mean_ms, " ms")
	captured += 1
	return true

func run():
	DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://benchmark/benchmark_481.tscn")
	await process_frame
	await process_frame
	var lab = current_scene
	lab.set_process(false)
	lab.ui.hide()
	lab.animation = false
	for target_name in CATALOG:
		for model in [481,482,483]:
			if not await capture(lab,"%s_%d" % [target_name,model],target_name,2,2,model): fail(target_name); return
	for key in DETAILS:
		if not await capture(lab,key,key,2,2,483): fail(key); return
	for i in range(6):
		if not await capture(lab,"eyes_preset_%d" % i,"face_eyes",i,2,483): fail("eyes"); return
	for key in ["living","street","taxi_side","cafe_inner"]:
		if not await capture(lab,"night_"+key,key,2,5,483): fail(key); return
	print("PASS captures ", captured)
	quit(0 if captured > 0 else 1)

func fail(case: String):
	print("FAIL capture ",case)
	quit(1)
