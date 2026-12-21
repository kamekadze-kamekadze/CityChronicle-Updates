extends SceneTree
const Bench = preload("res://benchmark/bench_run_481.gd")
var folder := ""
func _initialize():
	folder = OS.get_environment("CC482_CAPTURE")
	if DisplayServer.get_name() == "headless" or not folder.is_absolute_path() or FileAccess.file_exists("user://quarter.json"):
		quit(2); return
	run.call_deferred()
func shot(lab, label: String, target_name: String, tier: int, daylight: int, legacy: bool, n: int) -> bool:
	lab._use_legacy(false)
	lab._set_preset(tier)
	if not lab.set_target(target_name):
		print("FAIL target ", target_name)
		return false
	lab._time(daylight)
	var pose: Transform3D = lab.camera.transform
	if legacy and not lab._use_legacy(true):
		print("FAIL legacy ", target_name)
		return false
	if not lab.camera.transform.is_equal_approx(pose):
		print("FAIL camera changed under comparison")
		return false
	lab._animate(0.0,0.0)
	for _i in range(4): await process_frame
	var frame_ms := PackedFloat64Array()
	var step := Time.get_ticks_usec()
	for _i in range(n):
		await process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append(float(now-step)/1000.0)
		step = now
	var im := root.get_texture().get_image()
	if im == null or im.save_png(folder.path_join(label+".png")) != OK:
		print("FAIL image ", label)
		return false
	var data := Bench.statistics(frame_ms)
	data.merge(Bench.render_counters(root))
	data.merge({"label":label,"renderer":lab.renderer,"variant":"0.4.8.1" if legacy else "0.4.8.2",
		"scene":target_name,"camera":str(pose),"quality":lab.quality.duplicate(),"time":daylight,
		"display":str(root.get_visible_rect().size),"asset_load_ms":lab.elapsed_load_ms.duplicate()})
	var file := FileAccess.open(folder.path_join(label+".json"),FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(data))
	print("PASS ",label," ",lab.renderer," ",data.mean_ms," ms")
	return true
func run():
	DirAccess.make_dir_recursive_absolute(folder)
	change_scene_to_file("res://benchmark/benchmark_481.tscn")
	await process_frame
	await process_frame
	var lab = current_scene
	lab.set_process(false)
	lab.ui.visible = false
	lab.animation = false
	var paired := ["house","cafe","bus","taxi","face","apartment"]
	var detail := [
		["taxi_night","taxi",4,5],["taxi_side","taxi_side",4,2],["taxi_light","taxi_light",4,5],
		["taxi_wheel","taxi_wheel",4,2],["taxi_driver","taxi_driver",4,2],["taxi_passenger","taxi_passenger",4,2],
		["face_angle","face_angle",4,2],["full","actor",4,2],["face_hair","face_hair",4,2],
		["room_eye","apartment_eye",4,2],["room_living","living",4,2],
		["room_kitchen","kitchen",4,2],["room_bedroom","bedroom",4,2],["room_bath","bathroom",4,2],["room_night","living",4,5],
		["street_high","street",3,2],["street_ultra","street",4,2],["street_extreme","street",5,2],
	]
	if OS.get_environment("CC482_LITE")=="1":
		paired = []
		detail = [["street_high","street",3,2],["taxi_night","taxi",4,5],["apartment","apartment",4,2]]
	var only := OS.get_environment("CC482_ONLY").split(",",false)
	if not only.is_empty():
		paired = paired.filter(func(key): return key in only)
		detail = detail.filter(func(item): return item[0] in only)
	var count := 8 if OS.get_environment("CC482_SHORT")=="1" else 16
	for label in paired:
		for legacy in [false,true]:
			if not await shot(lab,label+("_old" if legacy else "_new"),label,4,2,legacy,count):
				quit(1); return
	for d in detail:
		if not await shot(lab,d[0],d[1],d[2],d[3],false,count):
			quit(1); return
	quit()
