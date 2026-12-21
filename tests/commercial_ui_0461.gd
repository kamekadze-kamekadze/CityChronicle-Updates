extends SceneTree
const Estate = preload("res://estate.gd")
const CommercialScreen = preload("res://commercial_view_0461.gd")

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Commercial-UI-0461" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text.begins_with(caption): return node
	for child in node.get_children():
		var found := find_button(child, caption)
		if found != null: return found
	return null

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var player: Dictionary = game.host_server.world.players.values()[0]
	player.cash = 10000
	game.show_world(game.host_server.request(game.pending))
	var estate = Estate.new()
	estate.launch(game, 30)
	var entry := find_button(estate, "Коммерция")
	if entry == null or entry.get_parent() is HBoxContainer:
		print("FAIL commercial entry hidden in horizontally overflowing mobile navigation")
		quit(1)
		return
	entry.pressed.emit()
	await process_frame
	var view
	for n in game.ui.get_children():
		if n.get_script() == CommercialScreen: view = n
	if view == null or view.list.get_child_count() != 6:
		print("FAIL commercial route or market catalog")
		quit(1)
		return
	var cafe_card = view.list.get_child(1)
	if cafe_card.get_meta("commercial_unit") != 41 or find_button(cafe_card, "Купить") == null or find_button(cafe_card, "Арендовать") == null or find_button(cafe_card, "Осмотреть") == null:
		print("FAIL offers have no direct buy, rent and inspect controls")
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
	view.select_offer(41, "rent", "Прежнее объявление", -1)
	if not view.confirmed.is_empty() or "Объявление изменилось" not in view.feedback or not game.queue.is_empty():
		print("FAIL stale market card could confirm new terms")
		quit(1)
		return
	view.show_list()
	find_button(view.list.get_child(0), "Арендовать").pressed.emit()
	if view.confirmed != "commercial:rent:41:0" or not game.queue.is_empty():
		print("FAIL confirmation sent too early or did not capture revision")
		quit(1)
		return
	var preview_id: int = view.room_preview.get_instance_id()
	if find_button(view.detail, "Подтвердить").get_index() > view.room_preview.get_index():
		print("FAIL quick offer confirmation below the preview on compact Android screens")
		quit(1)
		return
	find_button(view.detail, "Подтвердить").pressed.emit()
	for i in 240:
		await process_frame
		if view.pending < 0: break
	if view.pending >= 0 or game.me.cash != 8810 or game.latest.estate.get("41", {}).get("commercial_lease", {}).get("tenant") != game.me.id:
		print("FAIL UI rental did not complete through the actual host")
		quit(1)
		return
	var coffee := find_button(view.detail, "Открыть кофейную точку")
	if coffee == null or coffee.disabled:
		print("FAIL no commercial coffee opening flow")
		quit(1)
		return
	coffee.pressed.emit()
	if view.confirmed != "business:open" or not game.queue.is_empty() or game.me.cash != 8810:
		print("FAIL opening coffee did not defer payment until confirmation")
		quit(1)
		return
	find_button(view.detail, "Подтвердить").pressed.emit()
	for i in 240:
		await process_frame
		if view.pending < 0: break
	if view.pending >= 0 or game.me.cash != 4810 or find_button(view.detail, "Управлять кофейной точкой") == null:
		print("FAIL confirmed coffee licence did not open real management flow")
		quit(1)
		return
	if view.room_preview.get_instance_id() != preview_id:
		print("FAIL ordinary commercial acknowledgements recreated the 3D viewport")
		quit(1)
		return
	find_button(view.detail, "Управлять кофейной точкой").pressed.emit()
	await process_frame
	var remote_summary := false
	for label in game.mobile.body.find_children("*", "Label", true, false):
		if label.text.begins_with("Выручка"): remote_summary = true
	if not remote_summary or find_button(game.mobile.body, "К кафе «Липа»") == null or find_button(game.mobile.body, "Продать партию") != null:
		print("FAIL coffee management outside café hides status or permits local-only operation")
		quit(1)
		return
	game.mobile.hide()
	view = CommercialScreen.new()
	view.launch(game)
	view.select_unit(41)
	await process_frame
	preview_id = view.room_preview.get_instance_id()
	find_button(view.detail, "Закрыть кофейную точку").pressed.emit()
	find_button(view.detail, "Подтвердить").pressed.emit()
	for i in 240:
		await process_frame
		if view.pending < 0: break
	if view.pending >= 0 or not game.me.business_045.get("closed", false) or game.me.cash != 4810:
		print("FAIL coffee close did not preserve the wallet and licence")
		quit(1)
		return
	if view.room_preview.get_instance_id() != preview_id:
		print("FAIL ordinary commercial acknowledgements recreated the 3D viewport")
		quit(1)
		return
	print("PASS commercial mobile entry, offer filters, real rent/open/close, retained preview 0.4.6.2")
	quit(0)
