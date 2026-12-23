extends RefCounted
## Strict Android installer handoff for the already hash-verified private APK.
## No silent installs, broad storage grants, or changes to system security.
const Gate = preload("res://perf/android_bridge_gate.gd")
const PACKAGE := "org.citychronicle.firstday"
const MIME := "application/vnd.android.package-archive"
const APK_NAME := "CityChronicle-update.apk"
const INSTALL := "android.intent.action.INSTALL_PACKAGE"
const VIEW := "android.intent.action.VIEW"
const SETTINGS := "android.settings.MANAGE_UNKNOWN_APP_SOURCES"
const READ_GRANT := 1

static func _failure(code: Error, message: String) -> Dictionary:
	return {"error":code, "message":message, "permission_required":false}

static func _exception(java: Object) -> bool:
	return java.get_exception() != null

## Bridge construction is separated from scheduling for deterministic tests.
## All callers hold Gate.mutex while using JavaClassWrapper.
static func prepare(java: Object, activity: Object, absolute_path: String, expected_size: int) -> Dictionary:
	if java == null or activity == null or expected_size <= 0 or absolute_path.get_file() != APK_NAME:
		return _failure(ERR_INVALID_PARAMETER,"Недействительный путь обновления.")
	var package = activity.getPackageName()
	if _exception(java) or package != PACKAGE:
		return _failure(ERR_UNAVAILABLE,"Не удалось определить пакет CityChronicle.")
	var versions = java.wrap("android.os.Build$VERSION")
	var intents = java.wrap("android.content.Intent")
	var uris = java.wrap("android.net.Uri")
	if versions == null or intents == null or uris == null or _exception(java):
		return _failure(ERR_UNAVAILABLE,"Системный установщик Android недоступен.")
	# Android 8+ authorizes each installation source separately. Never attempt
	# to grant the permission ourselves: open the app's system settings instead.
	if int(versions.SDK_INT) >= 26:
		var pm = activity.getPackageManager()
		var pm_exception = java.get_exception()
		print("INSTALL_QA PM type=",typeof(pm)," object=",pm," exception=",pm_exception)
		if pm_exception != null: print("INSTALL_QA PM exception detail=",pm_exception.toString())
		if pm == null or pm_exception != null:
			return _failure(ERR_UNAVAILABLE,"Не удалось проверить право установки.")
		print("INSTALL_QA PM canRequestPackageInstalls present=",pm.has_java_method("canRequestPackageInstalls"))
		var allowed = pm.canRequestPackageInstalls()
		var allow_exception = java.get_exception()
		print("INSTALL_QA PERMISSION type=",typeof(allowed)," value=",allowed," exception=",allow_exception)
		if allow_exception != null: print("INSTALL_QA PERMISSION exception detail=",allow_exception.toString())
		if allow_exception != null or not allowed is bool:
			return _failure(ERR_UNAVAILABLE,"Не удалось проверить право установки.")
		if not allowed:
			var settings = intents.Intent()
			var package_uri = uris.parse("package:" + PACKAGE)
			if settings == null or package_uri == null or _exception(java):
				return _failure(ERR_UNAVAILABLE,"Не удалось открыть разрешение установки.")
			settings.setAction(SETTINGS)
			if _exception(java): return _failure(ERR_UNAVAILABLE,"Не удалось открыть разрешение установки.")
			settings.setData(package_uri)
			if _exception(java): return _failure(ERR_UNAVAILABLE,"Не удалось открыть разрешение установки.")
			return {"error":OK,"message":"Разрешите установку CityChronicle и вернитесь в игру.","permission_required":true,"intent":settings,"fallback":null}
	var files = java.wrap("java.io.File")
	var providers = java.wrap("androidx.core.content.FileProvider")
	var clips = java.wrap("android.content.ClipData")
	if files == null or providers == null or clips == null or _exception(java):
		return _failure(ERR_UNAVAILABLE,"Android не предоставил доступ к файлу обновления.")
	var file = files.File(absolute_path)
	if file == null or _exception(java):
		return _failure(ERR_FILE_NOT_FOUND,"Не удалось открыть загруженный APK.")
	var actual_size = file.length()
	if _exception(java) or int(actual_size) != expected_size:
		return _failure(ERR_FILE_CORRUPT,"Размер загруженного APK изменился.")
	var uri = providers.getUriForFile(activity, PACKAGE + ".fileprovider", file)
	if uri == null or _exception(java):
		return _failure(ERR_CANT_OPEN,"Android не смог передать APK установщику.")
	var scheme = uri.getScheme()
	if _exception(java) or scheme != "content":
		return _failure(ERR_CANT_OPEN,"Недопустимый адрес APK.")
	var authority = uri.getAuthority()
	if _exception(java) or authority != PACKAGE + ".fileprovider":
		return _failure(ERR_CANT_OPEN,"Недопустимый источник APK.")
	# Check that FileProvider actually serves the verified file before launch.
	var resolver = activity.getContentResolver()
	if resolver == null or _exception(java):
		return _failure(ERR_CANT_OPEN,"Android не смог проверить доступ к APK.")
	var descriptor = resolver.openFileDescriptor(uri,"r")
	if descriptor == null or _exception(java):
		return _failure(ERR_CANT_OPEN,"APK недоступен системному установщику.")
	var observed_size = descriptor.getStatSize()
	var stat_failed := _exception(java)
	descriptor.close()
	if _exception(java) or stat_failed or (int(observed_size) >= 0 and int(observed_size) != expected_size):
		return _failure(ERR_FILE_CORRUPT,"Не удалось подтвердить размер APK.")
	var clip = clips.newRawUri("Обновление CityChronicle", uri)
	if clip == null or _exception(java):
		return _failure(ERR_CANT_OPEN,"Не удалось выдать временный доступ на чтение APK.")
	# Use an explicit installation action, with ACTION_VIEW + APK MIME as
	# an internal compatibility alternative if startActivity throws.
	var install = _make_intent(java,intents,uri,clip,INSTALL)
	var view = _make_intent(java,intents,uri,clip,VIEW)
	if install == null and view == null:
		return _failure(ERR_CANT_OPEN,"Не удалось подготовить системный установщик.")
	return {"error":OK,"message":"Открываем системный установщик…","permission_required":false,"intent":install if install != null else view,"fallback":view if install != null else null}

static func _make_intent(java: Object,intents: Object,uri: Object,clip: Object,action: String) -> Object:
	var result = intents.Intent()
	if result == null or _exception(java): return null
	result.setAction(action)
	if _exception(java): return null
	if action == VIEW:
		result.setDataAndType(uri,MIME)
	else:
		result.setData(uri)
	if _exception(java): return null
	result.setClipData(clip)
	if _exception(java): return null
	result.addFlags(READ_GRANT)
	if _exception(java): return null
	return result

static func launch(path: String, size: int, completed: Callable) -> Dictionary:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return _failure(ERR_UNAVAILABLE,"Установка доступна только на Android.")
	if not Gate.mutex.try_lock():
		return _failure(ERR_BUSY,"Хранилище Android занято. Повторите установку.")
	var runtime = Engine.get_singleton("AndroidRuntime")
	var java = Engine.get_singleton("JavaClassWrapper")
	var activity = runtime.getActivity()
	var result := prepare(java,activity,ProjectSettings.globalize_path(path),size)
	if result.error == OK:
		var permission_required: bool = result.permission_required
		var callback := func(status: Error):
			if completed.is_valid(): completed.call(status,permission_required)
		var queued := Gate.queue_intent_result_locked(runtime,activity,result.intent,result.fallback,callback,java)
		result.erase("intent")
		result.erase("fallback")
		if queued != OK:
			result = _failure(queued,"Не удалось запустить системный установщик Android.")
	Gate.mutex.unlock()
	return result
