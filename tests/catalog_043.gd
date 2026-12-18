extends SceneTree

const Estate = preload("res://estate.gd")
var failures = 0

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Catalog-043" or FileAccess.file_exists("user://quarter.json"):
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
	flat.catalog(0)
	check(is_instance_valid(flat.get("catalog_search")), "catalog search is visible")
	if failures:
		quit(1)
		return
	var preview = flat.icon_for("lamp")
	flat.catalog_search.text = "ХОЛОДИЛЬНИК"
	flat.catalog_search.text_submitted.emit(flat.catalog_search.text)
	var offers := []
	for card in flat.bottom.get_children():
		if card.has_meta("catalog_item"): offers.append(card.get_meta("catalog_item"))
	check(offers == ["fridge"], "search spans all categories and ignores case")
	flat.catalog_search.text = ""
	flat.catalog_search.text_submitted.emit("")
	check(flat.icon_for("lamp") == preview, "catalog retains reusable preview")
	flat.catalog_sort.item_selected.emit(1)
	var prev_price := 0
	for card in flat.bottom.get_children():
		if not card.has_meta("catalog_item"): continue
		var price: int = card.get_meta("catalog_price")
		check(price >= prev_price, "sort by starting price")
		prev_price = price
	flat.variants("lamp", 0)
	check(not flat.catalog_search.is_visible_in_tree(), "variants retain normal controls")
	var dialog = Estate.new()
	dialog.launch(game, 1, false)
	check(is_instance_valid(dialog.get("property_filter")), "property has status filters")
	dialog.property_filter.item_selected.emit(1)
	for card in dialog.property_list.get_children():
		if card.has_meta("property_unit"):
			check(dialog.property_available(card.get_meta("property_unit")), "filter limits to available rentals")
	dialog.hide()
	await process_frame
	print("PASS catalog 0.4.3" if failures == 0 else "FAIL catalog 0.4.3")
	quit(0 if failures == 0 else 1)
