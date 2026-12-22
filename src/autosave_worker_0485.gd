extends RefCounted
## Worker entry uses only detached plain data and the host's single-writer files.
const Save = preload("res://world_save.gd")

static func run(data: Dictionary, meta: Dictionary, previous: PackedByteArray, reserved: PackedByteArray, target: String, last: String) -> Dictionary:
	var start := Time.get_ticks_usec()
	var result := {"ok":false, "uncertain":false, "error":"", "timings_us":{}}
	var t: int = Time.get_ticks_usec()
	if not verify(target, previous):
		result.error = "Файл мира изменился или недоступен. Откройте мир заново."
		return result
	result.timings_us.save_validation = Time.get_ticks_usec() - t
	var bytes: PackedByteArray = Save.encode(data, meta, result.timings_us)
	if bytes.is_empty() or bytes.size() > Save.MAX_BYTES:
		result.error = "Состояние мира не прошло проверку"
		return result
	t = Time.get_ticks_usec()
	if reserved.is_empty() or not verify(last, reserved):
		var earlier: Dictionary = Save.read(last)
		if earlier.status == "future":
			result.error = "Резервная копия из новой версии защищена"
			return result
		reserved = earlier.get("bytes", PackedByteArray())
	if reserved != previous:
		if replace(last, previous, {}) != 1:
			result.error = "Не удалось сохранить предыдущую копию"
			return result
		reserved = previous
	result.reserved = reserved
	result.timings_us.save_backup = Time.get_ticks_usec() - t
	# Validate again before replacement in case another process changed the primary.
	if not verify(target, previous):
		result.error = "Файл мира изменился во время записи резервной копии."
		return result
	var status := replace(target, bytes, result.timings_us)
	result.uncertain = status == 2
	result.ok = status == 1
	result.error = "" if result.ok else "Не удалось подтвердить запись. Откройте мир заново." if result.uncertain else "Ошибка записи. Последняя исправная копия сохранена."
	result.timings_us.save_total = Time.get_ticks_usec() - start
	if result.ok:
		result.meta = meta
		result.bytes = bytes
	return result

static func verify(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() == bytes.size() and file.get_buffer(bytes.size()) == bytes

## 0: unchanged, 1: replaced and verified, 2: replaced but integrity uncertain.
static func replace(path: String, bytes: PackedByteArray, timings: Dictionary) -> int:
	var tmp := path + ".tmp"
	var t := Time.get_ticks_usec()
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null: return 0
	file.store_buffer(bytes)
	timings.save_write = Time.get_ticks_usec() - t
	t = Time.get_ticks_usec()
	file.flush()
	var success := file.get_error() == OK
	file.close()
	timings.save_flush = Time.get_ticks_usec() - t
	if not success or not verify(tmp, bytes): return 0
	t = Time.get_ticks_usec()
	if DirAccess.rename_absolute(tmp, path) != OK: return 0
	timings.save_atomic_replace = Time.get_ticks_usec() - t
	return 1 if verify(path, bytes) else 2
