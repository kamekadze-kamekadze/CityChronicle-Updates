extends SceneTree

const Estate = preload("res://estate.gd")
const Preview = preload("res://mortgage_view_046.gd")

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Mortgage-UI-046" or FileAccess.file_exists("user://quarter.json"):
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
	var cash: int = int(game.me.cash)
	var seq: int = int(game.me.seq)
	var panel = Estate.new()
	panel.launch(game, 30)
	panel.open_mortgage()
	var ui: Preview
	for child in panel.get_children():
		if child is Preview: ui = child
	if not is_instance_valid(ui) or not ui.visible or not ui.summary.text.contains("Переплата") or ui.chart.points.size() != 13:
		print("FAIL mortgage window did not render factual estimate")
		quit(1)
		return
	if not ui.summary.text.contains("недостаточно средств"):
		print("FAIL initial insufficient balance should be shown")
		quit(1)
		return
	ui.term.value = 6
	if ui.chart.points.size() != 7 or int(ui.chart.points.back()) != 0 or not game.queue.is_empty() or cash != int(game.me.cash) or seq != int(game.me.seq):
		print("FAIL recalculation must only update the read-only graph")
		quit(1)
		return
	print("PASS read-only mortgage UI 0.4.6")
	quit()
