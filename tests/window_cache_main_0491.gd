extends SceneTree
const Arch = preload("res://benchmark/architecture_483.gd")
func _initialize():
	run.call_deferred()
func values(ms:Array) -> Array:
	return ms.map(func(m):return [m.albedo_color,m.emission_enabled,m.emission,m.emission_energy_multiplier])
func run():
	if FileAccess.file_exists("user://quarter.json"):quit(2);return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game=current_scene
	while not game.boot_ready:await process_frame
	game.set_process(false)
	var street=game.original_street_049
	var sources:Array=[street.house,street.cafe]+street.residential+street.landscape_art.buildings+street.skyline_templates
	if street.window_materials.is_empty():printerr("FAIL cache empty");quit(3);return
	for tier in ["minimum","low","medium","high","ultra","extreme"]:
		game.graphics_settings.choose(tier)
		for n in [0.,.05,.06,.4,.8,1.]:
			for stage in sources:Arch.tint_windows(stage,n)
			var expected:=values(street.window_materials)
			street.cached_window_night=INF
			for m in street.window_materials:m.albedo_color=Color.RED
			street.update_window_cache(n)
			if values(street.window_materials)!=expected:
				printerr("FAIL parity ",tier," ",n);quit(4);return
	var results:Array=[]
	for pass_num in 3:
		var start:=Time.get_ticks_usec()
		for i in 1200:
			var v:=float(i%6)/5.
			for stage in sources: Arch.tint_windows(stage,v)
		var old:=Time.get_ticks_usec()-start
		start=Time.get_ticks_usec()
		for i in 1200:street.update_window_cache(float(i%6)/5.)
		results.append({"old_us":old,"new_us":Time.get_ticks_usec()-start})
	print("WINDOW_MAIN_PARITY profiles=6 refs=",street.window_materials.size()," sources=",sources.size()," iterations=1200 samples=",JSON.stringify(results))
	quit()
