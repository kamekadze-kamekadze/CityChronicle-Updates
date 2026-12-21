extends SceneTree

const Updater = preload("res://updates.gd")
const PROFILE := "CityChronicle-QA-Update-0462"

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists(Updater.APK):
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [3, 4] or Updater.CODE != 63 or Updater.VERSION != "0.4.6.1":
		print("FAIL this suite needs the published 0.4.6.1 updater and source, fallback, checksum")
		quit(2)
		return
	var updates := Updater.new()
	root.add_child(updates)
	updates.source = args[0]
	updates.fallback = args[1]
	if args.size() == 4 and args[3] == "check-live-fallback":
		var meta: Dictionary = await updates.read_version(updates.fallback + "&t=" + str(Time.get_ticks_usec()))
		var ok: bool = int(meta.get("code", 0)) == 64 and meta.get("version") == "0.4.6.2" and meta.get("sha256") == args[2]
		print("PASS live fallback delivered signed 0.4.6.2 manifest" if ok else "FAIL live fallback signature or version")
		quit(0 if ok else 1)
		return
	updates.action.pressed.emit()
	for _frame in range(300):
		if not updates.busy: break
		await create_timer(0.5).timeout
	if updates.action.text != "Установить обновление" or updates.action.disabled or not updates.valid_file() or 			int(updates.meta.get("code", 0)) != 64 or updates.meta.get("version") != "0.4.6.2" or 			FileAccess.get_sha256(Updater.APK) != args[2]:
		print("FAIL actual updater: ", updates.report.text, " / ", updates.action.text)
		quit(1)
		return
	print("PASS published 0.4.6.1 updater downloaded and validated 0.4.6.2 (64)")
	quit()
