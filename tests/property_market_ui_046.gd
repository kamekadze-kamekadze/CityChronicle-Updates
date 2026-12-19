extends SceneTree
const Estate = preload("res://estate.gd")

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Property-Market-UI-046" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var estate = Estate.new()
	estate.launch(game, 30)
	estate.sale_kind = 3
	estate.sale_address = 9
	estate.sale_budget = 8000
	estate.filter_properties(3)
	var cards: Array = estate.property_list.get_children()
	if cards.size() != 1 or cards[0].get_meta("property_unit") != 30:
		print("FAIL purchase filters do not select the actual plot")
		quit(1)
		return
	estate.sale_budget = 7999
	estate.refresh()
	if estate.property_list.get_child_count() != 0:
		print("FAIL budget filter includes an unaffordable listing")
		quit(1)
		return
	var cottage = preload("res://cottages.gd")
	var lots = preload("res://lots.gd")
	var house = cottage.create(game, game, 0, {"tiles":lots.rect(5, 6), "facade_openings":{"h,7,0":"window"}, "extras":{"roof":true}})
	var shell = house.get_node_or_null("FootprintShell")
	if shell == null or shell.get_meta("windows", 0) != 1 or shell.get_child_count() < 5 or shell.get_child_count() > 8:
		print("FAIL house shell batches or dedicated window not created")
		quit(1)
		return
	print("PASS property market filters and facade batching 0.4.6")
	quit()
