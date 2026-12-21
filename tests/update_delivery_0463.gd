extends SceneTree

const Updater = preload("res://updates.gd")
const PROFILE := "CityChronicle-QA-Update-0463"

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists(Updater.APK):
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [3, 4] or Updater.CODE != 64 or Updater.VERSION != "0.4.6.2":
		print("FAIL this suite needs the published 0.4.6.2 updater and source, fallback, checksum")
		quit(2)
		return
	var updates := Updater.new()
	root.add_child(updates)
	var proxy_url := OS.get_environment("CITYCHRONICLE_TEST_HTTPS_PROXY")
	if not proxy_url.is_empty():
		var address := proxy_url.trim_prefix("http://").trim_prefix("https://")
		updates.transfer.set_https_proxy(address.get_slice(":",0), int(address.get_slice(":",1)))
	updates.source = args[0]
	updates.fallback = args[1]
	if args.size() == 4 and args[3] == "check-live-fallback":
		var meta: Dictionary = await updates.read_version(updates.fallback + "&t=" + str(Time.get_ticks_usec()))
		var ok: bool = int(meta.get("code", 0)) == 65 and meta.get("version") == "0.4.6.3" and meta.get("sha256") == args[2]
		print("PASS live fallback delivered signed 0.4.6.3 manifest" if ok else "FAIL live fallback signature or version")
		quit(0 if ok else 1)
		return
	updates.action.pressed.emit()
	for _frame in range(300):
		if not updates.busy: break
		await create_timer(0.5).timeout
	if updates.action.text != "Установить обновление" or updates.action.disabled or not updates.valid_file() or 			int(updates.meta.get("code", 0)) != 65 or updates.meta.get("version") != "0.4.6.3" or 			FileAccess.get_sha256(Updater.APK) != args[2]:
		print("FAIL actual updater: ", updates.report.text, " / ", updates.action.text)
		quit(1)
		return
	print("PASS published 0.4.6.2 updater downloaded and validated 0.4.6.3 (65)")
	quit()
