extends VBoxContainer

const AndroidInstaller = preload("res://perf/android_apk_installer.gd")

const BASE = "https://raw.githubusercontent.com/kamekadze-kamekadze/CityChronicle-Updates/main/"
const CODE = 84
const VERSION = "0.4.9.6"
const APK = "user://CityChronicle-update.apk"
const APK_PART = APK + ".part"
const RELEASE_BASE = "https://github.com/kamekadze-kamekadze/CityChronicle-Updates/releases/download/v"
const MAX_APK_BYTES = 2147483647
const MANIFEST = "update-v2.json"
const LEGACY_MANIFEST = "update.json"
var report = Label.new()
var action = Button.new()
var manual = Button.new()
var meta = {}
var busy = false
var transfer = HTTPRequest.new()
var source = BASE
var fallback = "https://api.github.com/repos/kamekadze-kamekadze/CityChronicle-Updates/contents/update-v2.json?ref=main"
var legacy_fallback = "https://api.github.com/repos/kamekadze-kamekadze/CityChronicle-Updates/contents/update.json?ref=main"
var verified_version = false
var install_attempt := 0
var install_pending := false

func _ready():
	add_child(transfer)
	add_child(report)
	add_child(action)
	add_child(manual)
	manual.text = "Скачать через браузер"
	manual.custom_minimum_size.y = 50
	manual.hide()
	manual.pressed.connect( func(): OS.shell_open(download_url()))
	action.custom_minimum_size.y = 52
	action.pressed.connect(pressed)
	report.text = "Версия " + VERSION
	action.text = "Проверить обновления"
	if OS.get_name() == "Android": check.call_deferred()

func pressed():
	if busy: return
	if meta.is_empty() or not valid_file(): check()
	else: _install_verified()

func valid_file():
	return valid_download(APK)

func valid_download(path: String) -> bool:
	if meta.is_empty() or not FileAccess.file_exists(path): return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return false
	var length := file.get_length()
	file.close()
	return length == int(meta.size) and FileAccess.get_sha256(path) == meta.sha256

func parse_release(body):
	var outer = JSON.parse_string(body.get_string_from_utf8())
	if not outer is Dictionary or not outer.get("message") is String or not outer.get("signature") is String: return {}
	var public_key = CryptoKey.new()
	if public_key.load_from_string(preload("res://update_key.gd").PEM, true) != OK: return {}
	if not Crypto.new().verify(HashingContext.HASH_SHA256, outer.message.sha256_buffer(), Marshalls.base64_to_raw(outer.signature), public_key): return {}
	var d = JSON.parse_string(outer.message)
	if not d is Dictionary or not d.has_all(["version", "code", "size", "sha256"]): return {}
	return validate_manifest(d)

func validate_manifest(d: Dictionary) -> Dictionary:
	if not d.has_all(["version", "code", "size", "sha256"]): return {}
	if not d.version is String or not d.sha256 is String: return {}
	if not (d.code is int or d.code is float) or not (d.size is int or d.size is float): return {}
	if d.code <= 0 or d.code != floor(d.code) or d.size != floor(d.size): return {}
	var route = d.get("delivery", "raw")
	if route not in ["raw", "github_release"]: return {}
	if d.size <= 0 or d.size > (MAX_APK_BYTES if route == "github_release" else 104857600): return {}
	var version_pattern := RegEx.new()
	version_pattern.compile("^[0-9]+(\\.[0-9]+){2,3}$")
	var hash_pattern := RegEx.new()
	hash_pattern.compile("^[a-f0-9]{64}$")
	if version_pattern.search(d.version) == null or hash_pattern.search(d.sha256) == null: return {}
	return d

func finish(note, caption = "Проверить обновления"):
	report.text = note
	action.text = caption
	action.disabled = false
	busy = false

func download_url():
	if meta.get("delivery", "raw") == "github_release":
		return RELEASE_BASE + str(meta.version) + "/CityChronicle.apk"
	return source + "CityChronicle.apk?sha256=" + str(meta.get("sha256", ""))

func read_version(url):
	var headers = PackedStringArray(["Cache-Control: no-cache", "Accept: application/vnd.github.raw+json"])
	if transfer.request(url, headers) != OK: return {}
	var response = await transfer.request_completed
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200: return {}
	var data = parse_release(response[3])
	if data.is_empty(): report.text = "Не удалось проверить подпись"
	return data

func check():
	if busy: return
	manual.hide()
	busy = true
	action.disabled = true
	verified_version = false
	report.text = "Установлена " + VERSION
	action.text = "Проверяю обновления…"
	transfer.timeout = 12
	transfer.body_size_limit = 8192
	transfer.download_file = ""
	var stamp = str(int(Time.get_unix_time_from_system())) + "-" + str(Time.get_ticks_msec())
	meta = await read_version(source + MANIFEST + "?t=" + stamp)
	if meta.is_empty() or meta.code <= CODE:
		action.text = "Проверяю второй источник…"
		var other = await read_version(fallback + "&t=" + stamp)
		verified_version = not other.is_empty() and other.code >= CODE
		if not other.is_empty() and (meta.is_empty() or other.code > meta.code): meta = other
	# Older installations always see the bridge in update.json; the new
	# channel may advance independently without stranding those users.
	if meta.is_empty():
		meta = await read_version(source + LEGACY_MANIFEST + "?t=" + stamp)
		if meta.is_empty() or meta.code <= CODE:
			var legacy = await read_version(legacy_fallback + "&t=" + stamp)
			verified_version = not legacy.is_empty() and legacy.code >= CODE
			if not legacy.is_empty() and (meta.is_empty() or legacy.code > meta.code): meta = legacy
	if meta.is_empty():
		finish(report.text if report.text.contains("подпись") else VERSION + " • Обновления недоступны")
		return
	if meta.code <= CODE:
		meta = {}
		finish(VERSION + (" • Последняя версия" if verified_version else " • Не удалось подтвердить версию"))
		return
	report.text = "Доступна версия " + meta.version
	if not valid_file():
		transfer.body_size_limit = int(meta.size)
		transfer.timeout = maxf(240.0, float(meta.size) / 131072.0)
		transfer.download_file = APK_PART
		var downloaded = false
		var alternate: String = download_url() + ("?t=" + stamp if meta.get("delivery", "raw") == "github_release" else "&t=" + stamp)
		for url in [download_url(), alternate]:
			if FileAccess.file_exists(APK_PART): DirAccess.remove_absolute(APK_PART)
			if transfer.request(url) != OK: continue
			var result = await transfer.request_completed
			if result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200 and valid_download(APK_PART):
				if DirAccess.rename_absolute(APK_PART, APK) == OK and valid_file():
					downloaded = true
					break
		if not downloaded:
			if FileAccess.file_exists(APK_PART): DirAccess.remove_absolute(APK_PART)
			manual.show()
			finish("Доступна " + meta.version + " • Ошибка загрузки APK", "Повторить загрузку")
			return
	manual.show()
	finish("Обновление " + meta.version + " загружено", "Установить обновление")

func _process(_dt):
	if busy and transfer.download_file == APK_PART and not meta.is_empty() and transfer.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		action.text = "Загрузка • %d %%" % int(100 * transfer.get_downloaded_bytes() / meta.size)

func install():
	if busy: return
	if not valid_file():
		finish("APK не прошёл проверку подписи манифеста, размера и SHA-256.","Проверить обновления")
		return
	_install_verified()

func _install_verified():
	if busy or meta.is_empty(): return
	# Both entry points validate the full signed-manifest hash and size.
	# An attempt is not success until the Android UI callback confirms dispatch.
	install_attempt += 1
	var attempt := install_attempt
	install_pending = true
	busy = true
	action.disabled = true
	action.text = "Открываю установщик…"
	report.text = "Проверяю системное разрешение и APK…"
	_try_install(attempt, 0)
	get_tree().create_timer(12.0,true,false,true).timeout.connect(func():
		if install_pending and install_attempt == attempt:
			install_pending = false
			install_attempt += 1
			finish("Android не подтвердил запуск установщика. Повторите установку.","Установить обновление")
	,CONNECT_ONE_SHOT)

func _try_install(attempt: int, retries: int) -> void:
	if not is_inside_tree() or not install_pending or attempt != install_attempt: return
	var result := AndroidInstaller.launch(APK,int(meta.size),_on_install_result.bind(attempt))
	if result.error == ERR_BUSY and retries < 30:
		report.text = "Жду освобождения Android-хранилища…"
		get_tree().create_timer(0.1,true,false,true).timeout.connect(_try_install.bind(attempt,retries+1),CONNECT_ONE_SHOT)
		return
	if result.error != OK:
		install_pending = false
		finish(result.message,"Установить обновление")
		return
	report.text = result.message

func _on_install_result(status: Error, permission_required: bool, attempt: int) -> void:
	if not is_inside_tree() or install_attempt != attempt or not install_pending: return
	install_pending = false
	if status != OK:
		finish("Android не открыл установщик (код %d). Повторите установку." % status,"Установить обновление")
	elif permission_required:
		finish("Разрешите установку CityChronicle, вернитесь и повторите установку.","Установить обновление")
	else:
		finish("Запрос установки передан Android. Подтвердите в системном окне.","Установить обновление")
