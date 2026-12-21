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
	var world: Dictionary = game.host_server.world.duplicate(true)
	var original_save := FileAccess.get_file_as_bytes("user://quarter.json") if FileAccess.file_exists("user://quarter.json") else PackedByteArray()
	var panel = Estate.new()
	panel.launch(game, 30)
	panel.open_mortgage()
	var ui: Preview
	for child in panel.get_children():
		if child is Preview: ui = child
	if not is_instance_valid(ui) or not ui.visible or not ui.summary.text.contains("Переплата") or ui.chart.points.size() != 37 or int(ui.term.value) != 36 or int(ui.down.value) != 3300:
		print("FAIL mortgage window did not render factual estimate")
		quit(1)
		return
	if not ui.summary.text.contains("недостаточно средств") or not ui.notice.text.contains("1,6%") or not ui.notice.text.contains("не выдаётся") or ui.ok_button_text != "Закрыть":
		print("FAIL initial insufficient balance should be shown")
		quit(1)
		return
	ui.term.value = 6
	if ui.chart.points.size() != 7 or int(ui.chart.points.back()) != 0 or not game.queue.is_empty() or cash != int(game.me.cash) or seq != int(game.me.seq):
		print("FAIL recalculation must only update the read-only graph")
		quit(1)
		return
	ui.get_ok_button().pressed.emit()
	var save_after := FileAccess.get_file_as_bytes("user://quarter.json") if FileAccess.file_exists("user://quarter.json") else PackedByteArray()
	if not game.queue.is_empty() or world != game.host_server.world or original_save != save_after:
		print("FAIL the close button must not change host state, local save, or command queue")
		quit(1)
		return
	await process_frame
	if is_instance_valid(ui) and ui.visible:
		print("FAIL close button did not dismiss calculator")
		quit(1)
		return
	print("PASS mortgage 0.4.6.1 UI defaults and no host or save changes")
	quit()
