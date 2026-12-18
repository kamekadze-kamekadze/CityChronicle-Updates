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
	var migration_tmp = ProjectSettings.globalize_path(Host.LEGACY_PATH + ".tmp")
	check(DirAccess.make_dir_absolute(migration_tmp) == OK, "inject interrupted original checkpoint")
	check(not Host.new().start(KEY, false).is_empty(), "failed migration does not start")
	check(FileAccess.get_file_as_bytes(Host.PATH) == original, "failed migration leaves exact legacy bytes untouched")
	check(DirAccess.remove_absolute(migration_tmp) == OK, "clear isolated migration fault")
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
	put_bytes(Host.PATH, second)
	var restorer = Host.new()
	check(restorer.restore_backup(first_world, KEY).is_empty(), "restore from earlier revision")
	var old_epoch = first_world._save.epoch
	var cash = restorer.world.players[KEY].cash
	var seq = restorer.world.players[KEY].seq + 1
	var stale = {"key": KEY, "seq": seq, "action": "test_cash_30", "world_epoch": old_epoch}
	restorer.owner = KEY
	check(restorer.request(stale).has("error") and restorer.world.players[KEY].cash == cash, "stale command never applied")
	var restored_meta = restorer.world._save
	check(restored_meta.epoch != old_epoch and restored_meta.revision > parsed._save.revision, "restore changes epoch and increments revision")
	var good = FileAccess.get_file_as_bytes(Host.PATH)
	var good_world = Host.parse_save(good)
	var primary = ProjectSettings.globalize_path(Host.PATH)
	var tmp = primary + ".tmp"
	check(DirAccess.make_dir_absolute(tmp) == OK, "inject unavailable temporary path")
	restorer.world.players[KEY].cash += 123
	check(not restorer.save() and FileAccess.get_file_as_bytes(primary) == good, "temporary write failure leaves primary untouched")
	check(DirAccess.remove_absolute(tmp) == OK, "clear isolated fault")
	restorer.online[KEY] = Time.get_ticks_msec() + 5000
	check(not restorer.restore_backup(good_world, KEY).is_empty(), "players must leave before rollback")
	restorer.online.clear()
	var resumed = Host.new()
	check(resumed.start(KEY, false).is_empty(), "reopen unchanged state after simulated interruption")
	check(resumed.world.players[KEY].cash == cash, "uncommitted cash not restored")
	for invalid in ["", "{", '{"version":1,"seconds":0,"players":{"ghost":[]}}']:
		put_bytes(Host.PATH, invalid.to_utf8_buffer())
		check(not Host.new().start(KEY, false).is_empty(), "reject invalid main")
		check(Host.new().restore_backup(good_world, KEY).is_empty(), "restore valid copy over invalid main")
		check(Host.new().start(KEY, false).is_empty(), "open recovered main")
	var newer = Host.new()
	check(newer.start(KEY, false).is_empty(), "open to prepare a newer existing fallback")
	newer.world.players[KEY].cash = 777
	check(newer.save(), "write recoverable newer progression")
	var newer_bytes = FileAccess.get_file_as_bytes(Host.PATH)
	newer.world.players[KEY].cash = 888
	check(newer.save() and FileAccess.get_file_as_bytes(Host.LAST_PATH) == newer_bytes, "fallback holds newer snapshot")
	put_bytes(Host.PATH, "{new".to_utf8_buffer())
	check(Host.new().restore_backup(good_world, KEY).is_empty(), "choose earlier copy while newest is damaged")
	var after = Host.new()
	check(after.start(KEY, false).is_empty() and after.save(), "continue after recovery")
	check(FileAccess.get_file_as_bytes(Host.BEFORE_PATH) == newer_bytes, "undo retains newest readable progress after subsequent save")
	check(DirAccess.remove_absolute(primary) == OK, "simulate missing primary")
	check(not Host.new().start(KEY, false).is_empty(), "missing primary with copies cannot start new world")
	check(Host.new().restore_backup(good_world, KEY).is_empty(), "restore with missing primary")
	var malformed = v1.duplicate(true)
	malformed.players[KEY].cash = "500 ₽"
	check(Host.parse_save(JSON.stringify(malformed).to_utf8_buffer()) == null, "corrupt money type")
	malformed.players[KEY].cash = 500
	malformed.players[KEY].household = {"other": [], "children": []}
	check(Host.parse_save(JSON.stringify(malformed).to_utf8_buffer()) == null, "corrupt family type")
	malformed.players[KEY].erase("household")
	malformed.estate = {"1": {"owner": 99}}
	check(Host.parse_save(JSON.stringify(malformed).to_utf8_buffer()) == null, "property references unknown player")
	for slot in range(Host.BACKUP_COUNT + 3): put_bytes(Host.backup_path(slot), "{".to_utf8_buffer())
	put_bytes(Host.PATH, "{".to_utf8_buffer())
	check(not Host.new().start(KEY, false).is_empty(), "all copies corrupt, no fresh world")
	check(FileAccess.get_file_as_string(Host.PATH) == "{", "all corrupt originals unchanged")
	print("save_recovery_040 ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
