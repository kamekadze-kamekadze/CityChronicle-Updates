extends SceneTree
var measurements: Array = []
var g
var phone

func _initialize():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func capture(name: String, draw: Callable, count := 20):
	var start := Time.get_ticks_usec()
	draw.call()
	var sync := Time.get_ticks_usec() - start
	await process_frame
	await RenderingServer.frame_post_draw
	var first := Time.get_ticks_usec() - start
	var times: Array[float] = []
	var calls := 0
	var before := Time.get_ticks_usec()
	for i in range(count):
		await process_frame
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - before) / 1000.0)
		before = now
		calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	root.get_texture().get_image().save_png("user://" + name + ".png")
	var total := 0.0
	for value in times: total += value
	times.sort()
	measurements.append({"stage":name,"samples":count,"fps":1000.0 * count / total,"mean_ms":total / count,"p95_ms":times[ceili(0.95 * count) - 1],"draw_calls":float(calls) / count,"sync_ms":sync / 1000.0,"first_ms":first / 1000.0,"static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC))})

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	g = current_scene
	g.tutorial = false
	g.open_world(false)
	g.open_mobile()
	phone = g.mobile
	await capture("work", func(): phone.hub(7))
	await capture("bank", func(): phone.bank())
	if phone.has_method("career_screen"):
		await capture("career", func(): phone.career_screen("barista"))
		await capture("products", func(): phone.bank_products())
		await capture("business", func(): phone.business_screen())
	print("PROFILES " + JSON.stringify(measurements))
	quit()
