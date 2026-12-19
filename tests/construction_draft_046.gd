extends SceneTree

const Estate = preload("res://estate.gd")
var failures := 0

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Draft-046" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var player_key = game.pending.key
	game.host_server.world.players[player_key].cash = 50000
	game.show_world(game.host_server.request({"key": player_key, "seq": game.me.seq + 1, "action": "estate:land:30"}))
	var panel = Estate.new()
	panel.launch(game, 30)
	panel.plot()
	var initial: String = panel.bits
	var index: int = Estate.Lots.index(7, 5)
	var toggle: Button = panel.squares[index]
	var cash: int = int(game.me.cash)
	toggle.pressed.emit()
	var changed: String = panel.bits
	check(changed != initial and game.queue.is_empty() and int(game.me.cash) == cash, "draft stays local")
	var undo: Button = panel.body.find_child("DraftUndo", true, false)
	var redo: Button = panel.body.find_child("DraftRedo", true, false)
	check(undo != null and redo != null, "draft controls available")
	if undo != null and redo != null:
		undo.pressed.emit()
		check(panel.bits == initial, "undo restores last mask")
		redo.pressed.emit()
		check(panel.bits == changed, "redo restores edited mask")
		undo.pressed.emit()
		panel.squares[Estate.Lots.index(0, 0)].pressed.emit()
		check(redo.disabled, "new edit clears redo")
		check(not panel.warning.text.is_empty() and panel.lot_buy.disabled, "disconnected tiles cannot be confirmed")
		panel.refresh()
		panel.plot()
		check(panel.bits == initial and game.queue.is_empty() and game.me.cash == cash, "closing draft discards changes without a command")
	panel.awaiting = int(game.me.seq) + 1
	game.latest.rejected_seq = panel.awaiting
	panel._process(0.0)
	check(panel.awaiting == -1 and not panel.feedback.is_empty(), "failed disk save clears purchase wait and shows feedback")
	if failures == 0: print("PASS construction draft 0.4.6")
	quit(failures)
