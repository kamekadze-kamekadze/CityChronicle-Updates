extends SceneTree

var failures = 0

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Catalog-044" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func check(ok, text):
	if not ok:
		failures += 1
		print("FAIL ", text)

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.capital.select(2)
	game.open_world(false)
	if not game.running: quit(3); return
	var host = game.host_server
	var key = host.owner
	game.show_world(host.request({"key": key, "seq": 1, "action": "test_cash_30"}))
	game.show_world(host.request({"key": key, "seq": 2, "action": "estate:rent:1"}))
	await process_frame
	var flat = game.home_view
	if not is_instance_valid(flat): quit(4); return
	var before: int = flat.previews.size()
	var start := Time.get_ticks_usec()
	flat.catalog(0)
	print("CATALOG_OPEN_SYNC_MS ", (Time.get_ticks_usec() - start) / 1000.0)
	check(flat.previews.size() == before, "cold opening creates no 3D previews synchronously")
	var expected: Array[Button] = []
	for card in flat.bottom.get_children():
		if card.has_meta("catalog_item"): expected.append(card)
	check(expected.size() > 1, "cold opening synchronously creates product cards")
	if expected.size() > 1:
		check(expected[0].get_theme_stylebox("normal") == expected[1].get_theme_stylebox("normal"), "product cards reuse normal style")
		check(expected[0].get_theme_stylebox("hover") == expected[1].get_theme_stylebox("hover"), "product cards reuse hover style")
	var count: int = flat.previews.size()
	for frame in range(expected.size() + 4):
		await process_frame
		check(flat.previews.size() <= count + 1, "at most one new icon generated per frame")
		count = flat.previews.size()
	for card in expected:
		check(card.icon is ViewportTexture, "staged icon eventually reaches active card")
	flat.catalog_search.text = "ХОЛОДИЛЬНИК"
	flat.catalog_search.text_submitted.emit(flat.catalog_search.text)
	check(not flat.previews.has("fridge"), "cold search does not generate a viewport synchronously")
	flat.variants("lamp", 0)
	for frame in range(4): await process_frame
	check(not flat.previews.has("fridge"), "navigation cancels work for retired search cards")
	flat.catalog(0)
	for card in flat.bottom.get_children():
		if card.has_meta("catalog_item"):
			check(card.icon is ViewportTexture, "warm reopening immediately reuses cached previews")
	print("PASS catalog 0.4.4" if failures == 0 else "FAIL catalog 0.4.4")
	quit(0 if failures == 0 else 1)
