extends SceneTree

const Host = preload("res://host.gd")
const KEY = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-UI-040" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	run.call_deferred()

func run():
	var host = Host.new()
	if not host.start(KEY, false).is_empty():
		quit(3)
		return
	host.request({"key": KEY, "name": "Тестовый мир", "look": 0, "start": 500})
	if not host.save(Host.backup_path(0)):
		quit(4)
		return
	var profile = ConfigFile.new()
	profile.set_value("local", "owner", KEY)
	profile.save("user://local.cfg")
	var game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.screen("backups")
	await process_frame
	var select
	var restore
	for item in game.pages.backups.get_children():
		if item is OptionButton: select = item
		if item is Button and item.text == "Восстановить": restore = item
	if select == null or select.item_count < 1 or restore == null or restore.disabled:
		print("FAIL recovery choices")
		quit(5)
		return
	restore.pressed.emit()
	await process_frame
	var dialog
	for item in game.ui.get_children():
		if item is ConfirmationDialog and item.ok_button_text == "Восстановить": dialog = item
	if dialog == null or not dialog.dialog_text.contains("Прогресс"):
		print("FAIL restore confirmation")
		quit(6)
		return
	dialog.confirmed.emit()
	var reopen = Host.new()
	var ok = reopen.start(KEY, false).is_empty() and reopen.world.players[KEY].cash == 500 and game.page == "main"
	print("PASS save UI 0.4.0" if ok else "FAIL save UI 0.4.0")
	quit(int(not ok))
