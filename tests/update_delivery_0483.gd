extends SceneTree

const Updater = preload("res://updates.gd")
const PROFILE := "CityChronicle-QA-Update-0483"

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists(Updater.APK):
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [3, 4] or Updater.CODE != 73 or Updater.VERSION != "0.4.8.2":
		print("FAIL this suite needs the published 0.4.8.2 updater and source, fallback, checksum")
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
		var ok: bool = int(meta.get("code", 0)) == 74 and meta.get("version") == "0.4.8.3" and meta.get("sha256") == args[2]
		print("PASS live fallback delivered signed 0.4.8.3 manifest" if ok else "FAIL live fallback signature or version")
		quit(0 if ok else 1)
		return
	updates.action.pressed.emit()
	for _frame in range(1100):
		if not updates.busy: break
		await create_timer(0.5).timeout
	if args.size() == 4 and args[3] == "reject-tampered":
		var rejected: bool = not updates.busy and updates.meta.is_empty() and not FileAccess.file_exists(Updater.APK)
		print("PASS original updater rejected altered manifest" if rejected else "FAIL tampered manifest was accepted")
		quit(0 if rejected else 1)
		return
	var validated: bool = (
		updates.action.text == "Установить обновление" and not updates.action.disabled
		and int(updates.meta.get("code", 0)) == 74 and updates.meta.get("version") == "0.4.8.3"
		and updates.valid_file() and FileAccess.get_sha256(Updater.APK) == args[2]
	)
	if not validated:
		print("FAIL actual updater: ", updates.report.text, " / ", updates.action.text)
		quit(1)
		return
	print("PASS published 0.4.8.2 updater downloaded and validated 0.4.8.3 (74)")
	quit()
