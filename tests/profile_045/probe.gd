extends SceneTree
const Host = preload("res://host.gd")
const K = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	if "--screens" in OS.get_cmdline_user_args(): visual.call_deferred()
	else: bench.call_deferred()

func bench():
	var h = Host.new()
	h.start(K, false)
	h.request({"key":K,"start":1000,"look":0})
	h.world.players[K].cash = 30000
	var sample: Array[float] = []
	for i in range(110):
		var t := Time.get_ticks_usec()
		var row = h.request({"key":K,"seq":i + 1,"action":"mobile:deposit" if i % 2 == 0 else "mobile:withdraw"})
		if row.has("error") or row.has("rejected_seq") or row.me.seq != i + 1:
			quit(3)
			return
		if i >= 10: sample.append((Time.get_ticks_usec() - t) / 1000.0)
	sample.sort()
	print("PROFILE " + JSON.stringify({"count":sample.size(),"median_ms":sample[50],"p95_ms":sample[94],"save_bytes":FileAccess.get_file_as_bytes(Host.PATH).size(),"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)}))
	quit()

func visual():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var g = current_scene
	g.tutorial = false
	g.open_world(false)
	g.open_mobile()
	var phone = g.mobile
	phone.career_screen("barista")
	for i in range(16): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://career.png")
	phone.bank_products()
	for i in range(16): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://bank.png")
	phone.business_screen()
	for i in range(16): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://cafe.png")
	print("CAPTURE 3")
	quit()
