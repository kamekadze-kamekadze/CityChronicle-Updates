extends SceneTree
const Bench = preload("res://benchmark/bench_run_481.gd")
var folder := ""
func _initialize():
	folder = OS.get_environment("CC481_CAPTURE")
	if DisplayServer.get_name() == "headless" or not folder.is_absolute_path() or FileAccess.file_exists("user://quarter.json"):
		quit(2); return
	run.call_deferred()
func shot(lab, name: String, target: String, tier: int, time: int, n: int = 16) -> bool:
	lab._set_preset(tier)
	if not lab.set_target(target):
		print("FAIL target ",target); return false
	lab._time(time)
	lab._animate(0.0,0.0)
	for _i in range(5): await process_frame
	var times := PackedFloat64Array()
	var before := Time.get_ticks_usec()
	for _i in range(n):
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now-before)/1000)
		before = now
	var im := root.get_texture().get_image()
	if im == null or im.save_png(folder.path_join(name+".png")) != OK:
		print("FAIL capture ",name); return false
	var record := Bench.statistics(times)
	record.merge(Bench.render_counters(root))
	record.merge({"name":name,"scene":target,"renderer":lab.renderer,"gpu":lab.diag.gpu,"quality":lab.quality.duplicate(),"time":time,"heading":str(lab.camera.global_transform)})
	var f := FileAccess.open(folder.path_join(name+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(record))
	print("PASS ",name, " ",lab.renderer," ",record.mean_ms," ms")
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
	var all: Array = [
		["street","street",4,2],["house_day","house",4,2],["house_night","house",4,5],
		["cafe","cafe",4,2],["cafe_inner","cafe_inner",4,2],
		["bus","bus",4,2],["bus_inner","bus_inner",4,2],
		["taxi","taxi",4,2],["taxi_inner","taxi_inner",4,2],
		["actor","actor",4,2],["face","face",4,2],
		["apartment","apartment",4,2],["living","living",4,5],["kitchen","kitchen",4,2],
		["bedroom","bedroom",4,2],["bathroom","bathroom",4,2],
		["street_high","street",3,2],["street_extreme","street",5,2],
	]
	if OS.get_environment("CC481_COMPARE")=="1":
		all=[["street_high","street",3,2],["cafe_inner","cafe_inner",3,2]]
	for c in all:
		if not await shot(lab,c[0],c[1],c[2],c[3],8 if OS.get_environment("CC481_SHORT")=="1" else 16):
			quit(1); return
	quit()
