extends Node
## A resource-only package pinned by a descriptor embedded in the signed APK.
## Loading must finish before main.tscn or its resource dependencies are requested.
const DESCRIPTOR := "res://graphics_pack_049.json"
const NAME := "CityChronicle-0.4.9-Graphics.pck"
const URL := "https://github.com/kamekadze-kamekadze/CityChronicle-Updates/releases/download/v0.4.9/" + NAME
const PATH := "user://" + NAME
const PART := PATH + ".part"
const LIMIT := 536870912

var transfer := HTTPRequest.new()
var label: Label
var running := false
var expected_size := 0
var verifier := Thread.new()
var last_error := ""

static func validate_descriptor(d: Dictionary) -> bool:
	if d.get("name") != NAME: return false
	var size = d.get("size")
	var sha = d.get("sha256")
	if not (size is int or size is float) or size <= 0 or size > LIMIT or size != floor(size): return false
	if not sha is String: return false
	var pattern := RegEx.new()
	pattern.compile("^[a-f0-9]{64}$")
	return pattern.search(sha) != null

static func valid_file(path: String, d: Dictionary) -> bool:
	if not validate_descriptor(d) or not FileAccess.file_exists(path): return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return false
	var length := f.get_length()
	f.close()
	return length == int(d.size) and FileAccess.get_sha256(path) == d.sha256

func _ready() -> void:
	add_child(transfer)

func _process(_delta: float) -> void:
	if running and expected_size > 0 and is_instance_valid(label):
		label.text = "Загрузка графики… %d%%\n%d / %d МБ" % [
			clampi(int(100.0 * transfer.get_downloaded_bytes() / expected_size), 0, 100),
			int(transfer.get_downloaded_bytes() / 1000000), int(expected_size / 1000000)]

func _exit_tree() -> void:
	if verifier.is_started():
		verifier.wait_to_finish()

func verify(path: String, d: Dictionary) -> bool:
	if verifier.start(func(): return valid_file(path, d)) != OK:
		return false
	while verifier.is_alive():
		await get_tree().process_frame
	return bool(verifier.wait_to_finish())

func pack_url() -> String:
	return URL

func ensure_ready(progress_label: Label) -> bool:
	label = progress_label
	last_error = ""
	if not OS.has_feature("city_graphics_049_split") and not FileAccess.file_exists(DESCRIPTOR):
		return true
	if not FileAccess.file_exists(DESCRIPTOR):
		last_error = "В сборке отсутствует описание графического пакета."
		return false
	var descriptor = JSON.parse_string(FileAccess.get_file_as_string(DESCRIPTOR))
	if not descriptor is Dictionary or not validate_descriptor(descriptor):
		last_error = "Некорректное описание графического пакета."
		return false
	label.text = "Проверка графических ресурсов…"
	var ready := false
	if FileAccess.file_exists(PATH):
		ready = await verify(PATH, descriptor)
	if not ready:
		if FileAccess.file_exists(PART): DirAccess.remove_absolute(PART)
		expected_size = int(descriptor.size)
		transfer.timeout = maxf(240.0, expected_size / 131072.0)
		transfer.body_size_limit = expected_size
		transfer.download_file = PART
		running = true
		if transfer.request(pack_url()) != OK:
			running = false
			last_error = "Не удалось начать загрузку. Проверь интернет."
			return false
		var result = await transfer.request_completed
		running = false
		label.text = "Проверка целостности графики…"
		if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200 or not await verify(PART, descriptor):
			if FileAccess.file_exists(PART): DirAccess.remove_absolute(PART)
			last_error = "Загрузка не завершилась или файл повреждён. Проверь интернет и свободное место."
			return false
		if DirAccess.rename_absolute(PART, PATH) != OK:
			last_error = "Не удалось сохранить графический пакет. Проверь свободное место."
			return false
	label.text = "Подготовка графики…"
	if not ProjectSettings.load_resource_pack(PATH, false):
		last_error = "Не удалось открыть графический пакет. Повтори загрузку."
		DirAccess.remove_absolute(PATH)
		return false
	return true
