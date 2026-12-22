extends RefCounted
## One worker for immutable diagnostic snapshots, never the game tree.
const Exporter = preload("res://perf/performance_export.gd")
const ROOT := "user://performance/exports"
const MAX_BYTES := 32 * 1024 * 1024
const MAX_FILES := 12
var _dir := ""
var _thread: Thread
var _status: Dictionary = {}
var _history: Array[Dictionary] = []

func setup(path := ROOT) -> Error:
	_dir = ProjectSettings.globalize_path(path)
	var err := DirAccess.make_dir_recursive_absolute(_dir)
	if err != OK:
		_dir = ""
		return err
	# A terminated process may leave an incomplete report or an orphan before
	# the metadata commit. Do not expose it or touch any public Downloads files.
	for name in DirAccess.get_files_at(_dir):
		if not _owned(name): continue
		var candidate := _dir.path_join(name)
		if name.ends_with(".tmp") or ("-Performance-" in name and name.ends_with(".html") and not FileAccess.file_exists(candidate+".meta.json")):
			DirAccess.remove_absolute(candidate)
	_history = _read_history(_dir)
	return OK

func status() -> Dictionary:
	return _status.duplicate()

func history() -> Array:
	return _history.duplicate(true)

func request(data: Dictionary, source_file := "") -> bool:
	if _thread != null or _dir.is_empty() or (data.is_empty() and source_file.is_empty()): return false
	_status = {"busy":true,"message":"Формирование HTML-отчёта…","error":OK}
	_thread = Thread.new()
	var started := _thread.start(_generate.bind(data, source_file, _dir), Thread.PRIORITY_LOW)
	if started != OK:
		_thread = null
		_status = {"busy":false,"error":started,"message":"Не удалось запустить формирование отчёта."}
		return false
	return true

func save_public() -> bool:
	if _thread != null or not _available(_status): return false
	var previous := _status.duplicate()
	_status.busy = true
	_status.message = "Сохранение в Загрузки…"
	_thread = Thread.new()
	var started := _thread.start(_copy_public.bind(previous, _dir), Thread.PRIORITY_LOW)
	if started != OK:
		_thread = null
		_status = previous
		_status.error = started
		_status.message = "Не удалось запустить сохранение."
		return false
	return true

func _available(row: Dictionary) -> bool:
	var path := str(row.get("path","")).simplify_path()
	return path.get_base_dir() == _dir and path.get_file().begins_with("CityChronicle-") and path.ends_with(".html") and FileAccess.file_exists(path)

func open() -> bool:
	if _thread != null or not _available(_status): return false
	var storage = load("res://perf/android_report_storage.gd")
	if storage == null: return false
	var err: Error = storage.open(str(_status.path),str(_status.get("uri","")))
	_status.message = "Открытие HTML-отчёта." if err == OK else "Не удалось открыть. Сохраните файл и откройте через приложение «Файлы»."
	return err == OK

func share() -> bool:
	if _thread != null or not _available(_status): return false
	var storage = load("res://perf/android_report_storage.gd")
	if storage == null: return false
	var err: Error = storage.share(str(_status.path),str(_status.get("uri","")))
	_status.message = "Выберите приложение для отправки HTML." if err == OK else "Отправка недоступна. Сохраните HTML и прикрепите его через приложение «Файлы»."
	return err == OK

func select(path: String) -> bool:
	if _thread != null: return false
	for row in _history:
		if row.path == path and _available(row):
			_status = row.duplicate()
			_status.message = "Отчёт выбран."
			return true
	return false

func pump() -> void:
	if _thread == null or _thread.is_alive(): return
	_join()
	_history = _read_history(_dir)

func _join() -> void:
	var output: Variant = _thread.wait_to_finish()
	_thread = null
	if output is Dictionary:
		_status = output
	else:
		_status.busy = false
		_status.error = ERR_BUG
		_status.message = "Формирование или запись отчёта прерваны."

func finish() -> void:
	if _thread != null:
		_join()

func clear() -> Error:
	if _thread != null: return ERR_BUSY
	if _dir.is_empty(): return ERR_UNCONFIGURED
	var error := OK
	for name in DirAccess.get_files_at(_dir):
		if not _owned(name) and not (name.begins_with("CityChronicle-perf-") and name.get_extension() in ["json","csv","txt","zip"]): continue
		var err := DirAccess.remove_absolute(_dir.path_join(name))
		if err != OK: error = err
	_history = _read_history(_dir)
	_status = {}
	return error

static func _owned(name: String) -> bool:
	return name.begins_with("CityChronicle-") and (name.ends_with(".html") or name.ends_with(".html.meta.json") or name.ends_with(".html.tmp") or name.ends_with(".html.meta.json.tmp"))

static func _error(err: Error, message: String) -> Dictionary:
	return {"busy":false,"error":err,"message":message}

static func _generate(data: Dictionary, source_file: String, dir: String) -> Dictionary:
	var started := Time.get_ticks_usec()
	if not source_file.is_empty():
		var old := FileAccess.open(source_file,FileAccess.READ)
		if old == null or old.get_length() > 25*1024*1024: return _error(ERR_FILE_CANT_READ,"Сеанс недоступен. Выберите другой сеанс.")
		var parsed = JSON.parse_string(old.get_as_text())
		old.close()
		if not parsed is Dictionary: return _error(ERR_INVALID_DATA,"Не удалось прочитать сеанс.")
		data = parsed
	if not data.get("session_id") is String or str(data.session_id).is_empty() or not data.get("summary",{}) is Dictionary or not data.get("events",[]) is Array or not data.get("series",[]) is Array or not data.get("locations",[]) is Array:
		return _error(ERR_INVALID_DATA,"Диагностический сеанс повреждён.")
	var version := str(data.get("version","unknown"))
	# Filenames never incorporate arbitrary history strings.
	if not version.is_valid_float() and version.split(".").size() not in [3,4]: version = "unknown"
	for i in version.length():
		if not version[i] in "0123456789.": version = "unknown"; break
	var created := Time.get_datetime_string_from_system()
	var date := created.replace("T","_").replace(":","-")
	var name := "CityChronicle-%s-Performance-%s-%d.html" % [version,date,Time.get_ticks_usec()]
	var path := dir.path_join(name)
	if FileAccess.file_exists(path): return _error(ERR_ALREADY_EXISTS,"Файл с таким именем уже существует.")
	var tmp := path+".tmp"
	var error: Error = Exporter.write_html(data,tmp)
	if error != OK:
		DirAccess.remove_absolute(tmp)
		return _error(error,"Не удалось записать HTML. Проверьте свободное место.")
	var f := FileAccess.open(tmp,FileAccess.READ)
	if f == null:
		DirAccess.remove_absolute(tmp)
		return _error(ERR_FILE_CANT_READ,"Не удалось проверить отчёт.")
	var size := f.get_length()
	if size <= 0 or size > MAX_BYTES:
		f.close()
		DirAccess.remove_absolute(tmp)
		return _error(ERR_OUT_OF_MEMORY,"Отчёт превышает лимит внутреннего хранилища. Выберите более короткий сеанс.")
	var content := f.get_as_text()
	f.close()
	# A generated report must have a full JSON payload and matching identity.
	var payload: Dictionary = Exporter.extract_payload(content)
	if payload.is_empty() or payload.get("session_id") != data.get("session_id") or payload.get("events",[]).size() != data.get("events",[]).size() or payload.get("retired_event_summaries",[]).size() != data.get("retired_event_summaries",[]).size() or not content.strip_edges().ends_with("</html>"):
		DirAccess.remove_absolute(tmp)
		return _error(ERR_INVALID_DATA,"Проверка целостности HTML не пройдена.")
	error = DirAccess.rename_absolute(tmp,path)
	if error != OK:
		DirAccess.remove_absolute(tmp)
		return _error(error,"Не удалось завершить запись файла.")
	var row := {"busy":false,"error":OK,"path":path,"name":name,"bytes":size,"created_at":created,"duration_seconds":data.get("duration_seconds",0),"frames":data.get("summary",{}).get("samples",0),"events":data.get("event_count",data.get("events",[]).size()),"mean_fps":data.get("summary",{}).get("mean_fps"),"version":data.get("version"),"session_id":data.get("session_id"),"saved":false,"uri":"","location":"Внутри игры (ещё не сохранён в Загрузки)","generation_ms":float(Time.get_ticks_usec()-started)/1000.0,"message":"HTML сформирован и проверен. Нажмите «Сохранить на телефон»."}
	error = _save_meta(row)
	if error != OK:
		DirAccess.remove_absolute(path)
		return _error(error,"Не удалось сохранить индекс отчёта.")
	_rotate(dir,path)
	return row

static func _copy_public(row: Dictionary, _folder: String) -> Dictionary:
	var storage = load("res://perf/android_report_storage.gd")
	var result: Dictionary = storage.save(str(row.path)) if storage != null else {"ok":false,"error":ERR_UNAVAILABLE,"message":"Сохранение недоступно."}
	row.busy = false
	row.error = result.get("error",OK if result.get("ok",false) else FAILED)
	row.message = result.get("message","")
	if result.get("ok",false):
		row.saved = true
		for key in ["uri","name","location","bytes"]:
			if result.has(key): row[key] = result[key]
		var err := _save_meta(row)
		if err != OK: row.message += " Не удалось обновить внутренний индекс."
	return row

static func _save_meta(row: Dictionary) -> Error:
	var path := str(row.path)+".meta.json"
	var tmp := path+".tmp"
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify(row))
	file.flush()
	var err := file.get_error()
	file.close()
	if err == OK: err = DirAccess.rename_absolute(tmp,path)
	if err != OK: DirAccess.remove_absolute(tmp)
	return err

static func _read_history(dir: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for name in DirAccess.get_files_at(dir):
		if not name.ends_with(".html.meta.json") or not _owned(name): continue
		var file := FileAccess.open(dir.path_join(name),FileAccess.READ)
		if file == null or file.get_length() > 8192: continue
		var row = JSON.parse_string(file.get_as_text())
		file.close()
		if not row is Dictionary: continue
		var path := dir.path_join(name.trim_suffix(".meta.json"))
		if not FileAccess.file_exists(path): continue
		row.path = path
		row.busy = false
		row.available = true
		rows.append(row)
	rows.sort_custom(func(a,b): return str(a.created_at)>str(b.created_at) if a.created_at!=b.created_at else str(a.path)>str(b.path))
	return rows

static func _rotate(dir: String, newest: String) -> void:
	var rows := _read_history(dir)
	var bytes := 0
	var kept := 0
	for row in rows:
		bytes += int(row.get("bytes",0))
		kept += 1
		if row.path != newest and (kept > MAX_FILES or bytes > MAX_BYTES):
			DirAccess.remove_absolute(row.path)
			DirAccess.remove_absolute(str(row.path)+".meta.json")
