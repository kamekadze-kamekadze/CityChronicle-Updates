extends RefCounted
## Transport for an already closed, validated report. MediaStore byte I/O is
## synchronous and must run on the export worker, never on the game/UI thread.
## No file permissions: only a new app-owned Downloads document and read grants.

const Gate = preload("res://perf/android_bridge_gate.gd")

const ROOT := "user://performance/exports"
const MIME := "text/html"
const RELATIVE_PATH := "Download/CityChronicle/Reports/"
const PUBLIC_URI := "content://media/external_primary/downloads/"
const CHUNK_BYTES := 128 * 1024
const MAX_BYTES := 32 * 1024 * 1024

static func _bridge() -> Object:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return null
	return Engine.get_singleton("JavaClassWrapper")

static func _valid_internal(path: String) -> bool:
	# Check the originals too: reject .. rather than accepting a normalized input.
	var base := path.get_base_dir()
	var absolute_root := ProjectSettings.globalize_path(ROOT).simplify_path()
	if base != ROOT and (base != absolute_root or path.simplify_path() != path):
		return false
	var name := path.get_file()
	return name.begins_with("CityChronicle-") and name.get_extension() == "html" and not name.contains("\\")

static func _valid_uri(uri: String) -> bool:
	return uri.begins_with(PUBLIC_URI) and uri.trim_prefix(PUBLIC_URI).is_valid_int() and not uri.trim_prefix(PUBLIC_URI).begins_with("-") and not uri.trim_prefix(PUBLIC_URI).begins_with("+")

static func _failure(error: Error, message: String) -> Dictionary:
	return {"ok": false, "error": error, "message": message, "uri": "", "name": "", "location": "", "bytes": 0}

static func save(path: String) -> Dictionary:
	Gate.mutex.lock()
	var result := _save_locked(path)
	Gate.mutex.unlock()
	return result

static func _save_locked(path: String) -> Dictionary:
	if not _valid_internal(path):
		return _failure(ERR_INVALID_PARAMETER, "Недопустимое имя HTML-отчёта.")
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null:
		return _failure(FileAccess.get_open_error(), "Не удалось прочитать сформированный отчёт.")
	var size := source.get_length()
	if size <= 0 or size > MAX_BYTES:
		return _failure(ERR_INVALID_DATA, "Размер HTML-отчёта выходит за допустимые пределы.")
	var java = _bridge()
	if java == null:
		return _failure(ERR_UNAVAILABLE, "Сохранение в «Загрузки» доступно на Android.")
	var versions = java.wrap("android.os.Build$VERSION")
	if versions == null or int(versions.SDK_INT) < 29:
		return _failure(ERR_UNAVAILABLE, "На Android 9 и старше выбери «Поделиться» и приложение для сохранения файла. Отчёт пока не сохранён в «Загрузки».")
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	var downloads = java.wrap("android.provider.MediaStore$Downloads")
	var values_class = java.wrap("android.content.ContentValues")
	if activity == null or downloads == null or values_class == null:
		return _failure(ERR_UNAVAILABLE, "Хранилище «Загрузки» недоступно.")
	var resolver = activity.getContentResolver()
	var values = values_class.ContentValues()
	var collection = downloads.getContentUri("external_primary")
	if resolver == null or values == null or collection == null:
		return _failure(ERR_UNAVAILABLE, "Хранилище «Загрузки» недоступно.")
	values.put("_display_name", path.get_file())
	values.put("mime_type", MIME)
	values.put("relative_path", RELATIVE_PATH)
	values.put("is_pending", "1")
	var uri = resolver.insert(collection, values)
	if uri == null or java.get_exception() != null:
		return _failure(ERR_CANT_CREATE, "Android не смог создать файл в «Загрузках». Проверь свободное место.")
	# An unpublished row is rolled back on every detected failure.
	var copied := _copy_to_uri(java, resolver, uri, source, size)
	if copied != OK:
		resolver.delete(uri, "", PackedStringArray())
		return _failure(copied, "Запись отчёта не завершена. Проверь свободное место на устройстве.")
	var published = values_class.ContentValues()
	published.put("is_pending", "0")
	if int(resolver.update(uri, published, "", PackedStringArray())) != 1 or java.get_exception() != null:
		resolver.delete(uri, "", PackedStringArray())
		return _failure(ERR_CANT_CREATE, "Android не опубликовал отчёт в «Загрузках».")
	# Query the actual display name; MediaStore may append a suffix on collision.
	var actual := _read_item(java, resolver, uri, size)
	if actual.is_empty():
		resolver.delete(uri, "", PackedStringArray())
		return _failure(ERR_FILE_CANT_READ, "Не удалось подтвердить имя, расположение и размер отчёта.")
	var public_uri: String = uri.toString()
	return {"ok": true, "error": OK, "message": "Отчёт сохранён.", "uri": public_uri, "name": actual.name, "location": actual.location, "bytes": size}

static func _copy_to_uri(java: Object, resolver: Object, uri: Object, source: FileAccess, size: int) -> Error:
	var stream = resolver.openOutputStream(uri, "w")
	if stream == null or java.get_exception() != null:
		return ERR_FILE_CANT_WRITE
	var remaining := size
	var status := OK
	var source_hash := HashingContext.new()
	source_hash.start(HashingContext.HASH_SHA256)
	while remaining > 0:
		var expected := mini(CHUNK_BYTES, remaining)
		var block := source.get_buffer(expected)
		if block.size() != expected:
			status = ERR_FILE_CANT_READ
			break
		source_hash.update(block)
		stream.write(block)
		if java.get_exception() != null:
			status = ERR_FILE_CANT_WRITE
			break
		remaining -= expected
	if status == OK:
		stream.flush()
		if java.get_exception() != null:
			status = ERR_FILE_CANT_WRITE
	stream.close()
	if java.get_exception() != null:
		status = ERR_FILE_CANT_WRITE
	if status != OK:
		return status
	return _verify_readback(java, resolver, uri, size, source_hash.finish())

static func _verify_readback(java: Object, resolver: Object, uri: Object, size: int, expected_hash: PackedByteArray) -> Error:
	var stream_class = java.wrap("java.security.DigestInputStream")
	var digest_class = java.wrap("java.security.MessageDigest")
	if stream_class == null or digest_class == null:
		return ERR_UNAVAILABLE
	var digest = digest_class.getInstance("SHA-256")
	if digest == null or java.get_exception() != null:
		return ERR_UNAVAILABLE
	var stream = resolver.openInputStream(uri)
	if stream == null or java.get_exception() != null:
		return ERR_FILE_CANT_READ
	var verification = stream_class.DigestInputStream(stream, digest)
	if verification == null or java.get_exception() != null:
		stream.close()
		return ERR_FILE_CANT_READ
	# The digest updates in Java; JNI needn't copy the read buffer back to Godot.
	var buffer := PackedByteArray()
	buffer.resize(CHUNK_BYTES)
	var read_size := 0
	while read_size <= size:
		var count := int(verification.read(buffer, 0, CHUNK_BYTES))
		if java.get_exception() != null or count == 0:
			read_size = -1
			break
		if count < 0: # EOF
			break
		read_size += count
	verification.close()
	if java.get_exception() != null or read_size != size:
		return ERR_FILE_CANT_READ
	var actual_hash = digest.digest()
	return OK if actual_hash is PackedByteArray and actual_hash == expected_hash and java.get_exception() == null else ERR_FILE_CORRUPT

static func _read_item(java: Object, resolver: Object, uri: Object, expected_size: int) -> Dictionary:
	var cursor = resolver.query(uri, PackedStringArray(["_display_name", "relative_path", "_size"]), null, null)
	if cursor == null or java.get_exception() != null:
		return {}
	var data := {}
	if cursor.moveToFirst():
		var name := str(cursor.getString(0))
		var folder := str(cursor.getString(1))
		var size := int(cursor.getLong(2))
		if size == expected_size and name.ends_with(".html") and not folder.is_empty():
			var pretty := "Загрузки/" + folder.trim_prefix("Download/") if folder.begins_with("Download/") else folder
			data = {"name": name, "location": pretty}
	cursor.close()
	return data

static func open(path: String, uri: String = "") -> Error:
	return _send_intent(path, uri, false)

static func share(path: String, uri: String = "") -> Error:
	return _send_intent(path, uri, true)

static func _send_intent(path: String, saved_uri: String, sending: bool) -> Error:
	if not Gate.mutex.try_lock():
		return ERR_BUSY
	var result := _send_intent_locked(path, saved_uri, sending)
	Gate.mutex.unlock()
	return result

static func _send_intent_locked(path: String, saved_uri: String, sending: bool) -> Error:
	if not _valid_internal(path) or (not saved_uri.is_empty() and not _valid_uri(saved_uri)):
		return ERR_INVALID_PARAMETER
	var has_internal := FileAccess.file_exists(path)
	if not has_internal and saved_uri.is_empty():
		return ERR_FILE_NOT_FOUND
	var java = _bridge()
	if java == null:
		return ERR_UNAVAILABLE
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	if activity == null:
		return ERR_UNAVAILABLE
	var intents = java.wrap("android.content.Intent")
	var clips = java.wrap("android.content.ClipData")
	var uris = java.wrap("android.net.Uri")
	if intents == null or uris == null or clips == null:
		return ERR_UNAVAILABLE
	var uri = null
	if not saved_uri.is_empty():
		uri = uris.parse(saved_uri)
		var resolver = activity.getContentResolver()
		var descriptor = resolver.openFileDescriptor(uri, "r") if resolver != null and uri != null else null
		if descriptor != null:
			descriptor.close()
		else:
			uri = null
	if uri == null:
		if not has_internal:
			return ERR_FILE_NOT_FOUND
		var files = java.wrap("java.io.File")
		var providers = java.wrap("androidx.core.content.FileProvider")
		if files == null or providers == null:
			return ERR_UNAVAILABLE
		var file = files.File(ProjectSettings.globalize_path(path))
		uri = providers.getUriForFile(activity, activity.getPackageName() + ".fileprovider", file)
		if uri == null or java.get_exception() != null:
			return ERR_UNAVAILABLE
	var intent = intents.Intent()
	if intent == null:
		return ERR_CANT_CREATE
	var label := "Поделиться отчётом" if sending else "Открыть отчёт"
	if sending:
		intent.setAction("android.intent.action.SEND")
		intent.setType(MIME)
		intent.putExtra("android.intent.extra.STREAM", uri)
	else:
		intent.setAction("android.intent.action.VIEW")
		intent.setDataAndType(uri, MIME)
	intent.setClipData(clips.newRawUri("Отчёт CityChronicle", uri))
	intent.addFlags(1) # FLAG_GRANT_READ_URI_PERMISSION; never grant write.
	var chooser = intents.createChooser(intent, label)
	if chooser == null:
		return ERR_UNAVAILABLE
	# This sends an intent to Android; it does not mutate a View in this process.
	activity.startActivity(chooser)
	return OK if java.get_exception() == null else ERR_CANT_OPEN
