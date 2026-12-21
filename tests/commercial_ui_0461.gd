extends SceneTree
const Estate = preload("res://estate.gd")
const CommercialScreen = preload("res://commercial_view_0461.gd")

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Commercial-UI-0461" or FileAccess.file_exists("user://quarter.json"):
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
	estate.open_commercial()
	await process_frame
	var view
	for n in game.ui.get_children():
		if n.get_script() == CommercialScreen: view = n
	if view == null or view.list.get_child_count() != 6:
		print("FAIL commercial route or market catalog")
		quit(1)
		return
	view.title_search = "липа"
	view.max_price = 9800
	view.min_area = 18
	view.rebuild()
	if view.list.get_child_count() != 1 or view.list.get_child(0).get_meta("commercial_unit") != 41:
		print("FAIL title, cost and area filters")
		quit(1)
		return
	view.request("rent", "Аренда", -1)
	if view.confirmed != "commercial:rent:41:0" or not game.queue.is_empty():
		print("FAIL confirmation sent too early or did not capture revision")
		quit(1)
		return
	print("PASS commercial mobile entry, listings and confirmation 0.4.6.1")
	quit(0)
