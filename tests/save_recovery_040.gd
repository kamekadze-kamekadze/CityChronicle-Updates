extends SceneTree

const Host = preload("res://host.gd")
const KEY = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
var failures := 0

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func put_bytes(path, bytes):
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func _initialize():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-040"):
		quit(2)
		return
	var v1 = {"players": {KEY: {"id": 1, "name": "Алиса", "place": "square", "shift": false, "cash": 500, "room": 0, "seq": 2}}, "seconds": 11.625, "version": 1, "unknown": {"keep": "да"}}
	var original = JSON.stringify(v1, "  ").to_utf8_buffer()
	put_bytes(Host.PATH, original)
	var host = Host.new()
	var started = host.start(KEY, false)
	check(started.is_empty(), "load v1 " + started + " " + host.save_error)
	check(FileAccess.get_file_as_bytes("user://quarter-v1.json") == original, "exact v1 checkpoint")
	var first = FileAccess.get_file_as_bytes(Host.PATH)
	var first_world = Host.parse_save(first)
	check(first_world != null and first_world.get("version") == 2 and first_world.get("unknown") == v1.unknown, "v2 and unknown data preserved")
	var current = float(host.world.get("seconds", 0))
	host.world.seconds = current + 0.123456789012345
	var saved = host.save()
	check(saved, "second primary write " + host.save_error)
	check(FileAccess.get_file_as_bytes("user://quarter-last-good.json") == first, "last good snapshot")
	var second = FileAccess.get_file_as_bytes(Host.PATH)
	var parsed = Host.parse_save(second)
	check(parsed != null and parsed.get("seconds") == host.world.seconds, "numeric exact round trip")
	check(Host.new().start(KEY, false).is_empty() and FileAccess.get_file_as_bytes(Host.PATH) == second, "idempotent restart")
	put_bytes(Host.PATH, second.get_string_from_utf8().replace("Алиса", "Другая").to_utf8_buffer())
	check(not Host.new().start(KEY, false).is_empty(), "valid JSON altered without matching checksum")
	var future = v1.duplicate(true)
	future.version = 3
	var future_bytes = JSON.stringify(future).to_utf8_buffer()
	put_bytes(Host.PATH, future_bytes)
	check(not Host.new().start(KEY, false).is_empty(), "reject future schema")
	check(not host.restore_backup(v1, KEY).is_empty(), "refuse restore over future schema")
	check(FileAccess.get_file_as_bytes(Host.PATH) == future_bytes, "future bytes protected")
	print("save_recovery_040 ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
