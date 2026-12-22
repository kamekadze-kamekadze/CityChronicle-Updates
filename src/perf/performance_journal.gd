extends RefCounted
## Local telemetry only. Caller hands off an immutable snapshot; disk work and
## JSON encoding run in one worker. A busy worker retains only the latest write.

const Exporter = preload("res://perf/performance_export.gd")
const ROOT := "user://performance/sessions"
const MAX_SESSIONS := 20
const MAX_BYTES := 25 * 1024 * 1024
const META_SUFFIX := ".meta.json"
const MAX_META_BYTES := 8192

var _dir := ""
var _max_sessions := MAX_SESSIONS
var _max_bytes := MAX_BYTES
var _thread: Thread
var _pending := {}
var last_error: Error = OK

func setup(path: String = ROOT, session_limit: int = MAX_SESSIONS, byte_limit: int = MAX_BYTES) -> Error:
	if _thread != null:
		finish()
	_dir = ProjectSettings.globalize_path(path)
	_max_sessions = clampi(session_limit, 1, MAX_SESSIONS)
	_max_bytes = clampi(byte_limit, 1024, MAX_BYTES)
	var err := DirAccess.make_dir_recursive_absolute(_dir)
	if err != OK:
		_dir = ""
		return err
	# At startup an interrupted atomic write leaves the previous complete file in place.
	for file in DirAccess.get_files_at(_dir):
		if file.ends_with(".tmp") and _owned_file(file.trim_suffix(".tmp")):
			DirAccess.remove_absolute(_dir.path_join(file))
	# Repair the small index after interruption between two atomic replacements.
	# Only a missing/stale index triggers parsing of one JSON session.
	for file in _session_files(_dir):
		var id := file.trim_suffix(".json")
		var absolute := _dir.path_join(file)
		var index := _dir.path_join(id + META_SUFFIX)
		if _read_meta(index).get("session_id") != id or FileAccess.get_modified_time(index) < FileAccess.get_modified_time(absolute):
			var data := _read_dictionary(absolute, _max_bytes)
			if data.get("session_id") == id:
				_write_atomically(index, JSON.stringify(_metadata(data)))
	_rotate(_dir, _max_sessions, _max_bytes)
	return OK

func ready_store(path: String = ROOT) -> Error:
	return setup(path)

func queue_snapshot(report: Dictionary) -> void:
	if _dir.is_empty() or not _valid_id(str(report.get("session_id", ""))):
		return
	pump()
	_pending = report
	if _thread == null:
		_start_pending()

func checkpoint(report: Dictionary) -> void:
	queue_snapshot(report)

func pump() -> void:
	if _thread != null and not _thread.is_alive():
		last_error = _thread.wait_to_finish()
		_thread = null
	if _thread == null and not _pending.is_empty():
		_start_pending()

func finish(report: Dictionary = {}) -> void:
	if not report.is_empty():
		queue_snapshot(report)
	if _thread != null:
		last_error = _thread.wait_to_finish()
		_thread = null
	if not _pending.is_empty():
		_start_pending()
		if _thread != null:
			last_error = _thread.wait_to_finish()
			_thread = null

func history() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _dir.is_empty():
		return result
	for file in _session_files(_dir):
		var id := file.trim_suffix(".json")
		var meta := _read_meta(_dir.path_join(id + META_SUFFIX))
		if meta.get("session_id") == id:
			result.append(meta)
	result.sort_custom(_newest_first)
	return result

func session_path(session_id: String) -> String:
	return _dir.path_join(session_id + ".json") if not _dir.is_empty() and _valid_id(session_id) else ""

func load_session(session_id: String) -> Dictionary:
	if _dir.is_empty() or not _valid_id(session_id):
		return {}
	var data := _read_dictionary(_dir.path_join(session_id + ".json"), _max_bytes)
	return data if data.get("session_id") == session_id else {}

func clear() -> Error:
	finish()
	if _dir.is_empty():
		return ERR_UNCONFIGURED
	var err := OK
	for name in DirAccess.get_files_at(_dir):
		if not _owned_file(name.trim_suffix(".tmp")):
			continue
		var removed := DirAccess.remove_absolute(_dir.path_join(name))
		if removed != OK:
			err = removed
	return err

func clear_history() -> Error:
	return clear()

func _start_pending() -> void:
	if _pending.is_empty():
		return
	var snapshot := _pending
	_pending = {}
	_thread = Thread.new()
	var error := _thread.start(_write_snapshot.bind(snapshot, _dir, _max_sessions, _max_bytes), Thread.PRIORITY_LOW)
	if error != OK:
		last_error = error
		_thread = null

static func _write_snapshot(raw: Dictionary, dir: String, session_limit: int, byte_limit: int) -> Error:
	var data := Exporter.safe_report(raw)
	var id: String = data.get("session_id", "")
	if not _valid_id(id):
		return ERR_INVALID_DATA
	var report_text := JSON.stringify(data)
	var index_text := JSON.stringify(_metadata(data))
	if report_text.to_utf8_buffer().size() + index_text.to_utf8_buffer().size() > byte_limit:
		return ERR_OUT_OF_MEMORY
	var err := _write_atomically(dir.path_join(id + ".json"), report_text)
	if err != OK:
		return err
	err = _write_atomically(dir.path_join(id + META_SUFFIX), index_text)
	_rotate(dir, session_limit, byte_limit)
	return err

static func _write_atomically(path: String, contents: String) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(contents)
	file.flush()
	var err := file.get_error()
	file.close()
	if err == OK:
		err = DirAccess.rename_absolute(temp, path)
	if err != OK:
		DirAccess.remove_absolute(temp)
	return err

static func _rotate(dir: String, session_limit: int, byte_limit: int) -> void:
	var rows: Array[Dictionary] = []
	for file in _session_files(dir):
		var id := file.trim_suffix(".json")
		var meta := _read_meta(dir.path_join(id + META_SUFFIX))
		rows.append({
			"session_id": id, "started_at": meta.get("started_at", ""),
			"bytes": _bytes(dir.path_join(file)) + _bytes(dir.path_join(id + META_SUFFIX)),
		})
	rows.sort_custom(_newest_first)
	var bytes := 0
	for i in rows.size():
		var row := rows[i]
		bytes += int(row.bytes)
		if i >= session_limit or bytes > byte_limit:
			DirAccess.remove_absolute(dir.path_join(str(row.session_id) + ".json"))
			DirAccess.remove_absolute(dir.path_join(str(row.session_id) + META_SUFFIX))
	# Stale metadata after an interrupted rotation is also part of the limit.
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(META_SUFFIX) and _owned_file(file):
			var id := file.trim_suffix(META_SUFFIX)
			if not FileAccess.file_exists(dir.path_join(id + ".json")):
				DirAccess.remove_absolute(dir.path_join(file))

static func _newest_first(a: Dictionary, b: Dictionary) -> bool:
	var date_a := str(a.get("started_at", ""))
	var date_b := str(b.get("started_at", ""))
	if date_a == date_b:
		return str(a.session_id) > str(b.session_id)
	return date_a > date_b

static func _metadata(report: Dictionary) -> Dictionary:
	var data := {"session_id": report.session_id, "started_at": report.get("started_at", ""),
		"version": report.get("version", ""), "finalized":report.get("finalized"), "duration_seconds": report.get("duration_seconds", 0),
		"stutters": report.get("event_count", report.get("events", []).size()), "summary": {}}
	var summary: Variant = report.get("summary", {})
	if summary is Dictionary:
		for k in ["fps", "mean_fps", "low_1", "p95", "p99", "pss_peak_bytes", "gpu_peak_bytes", "profile", "stutters"]:
			if summary.has(k):
				data.summary[k] = summary[k]
	return data

static func _session_files(dir: String) -> PackedStringArray:
	var selected := PackedStringArray()
	for name in DirAccess.get_files_at(dir):
		if name.ends_with(".json") and not name.ends_with(META_SUFFIX) and _owned_file(name):
			selected.append(name)
	return selected

static func _owned_file(name: String) -> bool:
	if name.ends_with(META_SUFFIX):
		return _valid_id(name.trim_suffix(META_SUFFIX))
	return name.ends_with(".json") and _valid_id(name.trim_suffix(".json"))

static func _valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > 96:
		return false
	for i in id.length():
		var c := id.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 45 or c == 95):
			return false
	return true

static func _read_meta(path: String) -> Dictionary:
	return _read_dictionary(path, MAX_META_BYTES)

static func _read_dictionary(path: String, bytes_limit: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > bytes_limit:
		return {}
	var result = JSON.parse_string(file.get_as_text())
	return result if result is Dictionary else {}

static func _bytes(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file != null else 0
