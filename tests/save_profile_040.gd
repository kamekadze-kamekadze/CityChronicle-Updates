extends SceneTree

const Host = preload("res://host.gd")
const COUNTS = [100, 500, 1000]

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Profile-040" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	for count in COUNTS:
		if not measure(count):
			quit(3)
			return
	if not dense_world():
		quit(4)
		return
	print("PASS save profile 0.4.0")
	quit()

func measure(count):
	var tag = "user://profile-%d.json" % count
	var host = Host.new()
	for i in range(count):
		var key = "%048d" % i
		host.world.players[key] = {
			"id": i + 1, "name": "Синтетический житель %d" % i, "place": "square",
			"shift": false, "cash": 1000, "room": 0, "seq": i,
			"inventory": {"books": 12, "food": 10}, "history": ["Обычное событие ".repeat(20)]}
	var samples = []
	for i in range(5):
		var start = Time.get_ticks_usec()
		if not host.save(tag): return false
		samples.append((Time.get_ticks_usec() - start) / 1000.0)
	samples.sort()
	var bytes = FileAccess.get_file_as_bytes(tag)
	var start = Time.get_ticks_usec()
	var world = Host.parse_save(bytes)
	if not Host.valid_world(world) or world.players.size() != count: return false
	var load_ms = (Time.get_ticks_usec() - start) / 1000.0
	print("SAVE_PROFILE ", JSON.stringify({"players": count, "bytes": bytes.size(),
		"save_ms_median": samples[2], "save_ms_max": samples[4], "parse_validate_ms": load_ms}))
	return true

class TimedHost extends Host:
	var file_usec := 0
	func write_world_file(path, bytes):
		var started = Time.get_ticks_usec()
		var ok = super.write_world_file(path, bytes)
		file_usec += Time.get_ticks_usec() - started
		return ok

func dense_world():
	const COUNT = 1000
	var host = TimedHost.new()
	var key = "%048d" % 0
	for i in range(COUNT):
		var history = []
		for j in range(10):
			history.append([480 + j, "write", "Письмо в тестовом мире %d %d" % [i, j]])
		host.world.players["%048d" % i] = {
			"id": i + 1, "name": "Житель %d" % i, "place": "square", "shift": false, "room": 0, "seq": i, "cash": 10000, "savings": 500,
			"friends": {"0": {"memory": history, "bond": 55, "phone": true}},
			"furniture": {"art": true, "plant": true}, "layouts": {"1": {"art": [1, 2, 0], "plant": [2.75, 3.125, 1]}},
			"household": {"other": {"name": "Партнёр", "cash": 400}, "children": [{"name": "Ребёнок", "born": 0}], "fund": 100, "due": 0}}
	host.world.estate = {}
	for i in range(33):
		host.world.estate[str(i + 1)] = {"owner": i + 1}
	host.world.fashion = []
	host.world.boutique = []
	for i in range(Host.Residents.COUNT):
		host.world.fashion.append(i % 8)
		host.world.boutique.append([1200, 900])
	var legacy = JSON.stringify(host.world).to_utf8_buffer()
	var serialization_start = Time.get_ticks_usec()
	var single = Host.Save.encode(host.world, Host.Save.metadata(host.world, {}, 1800000000))
	var encode_us = Time.get_ticks_usec() - serialization_start
	if single.is_empty() or not host.write_world_file(Host.PATH, legacy): return false
	var started = Time.get_ticks_usec()
	if not host.start(key, false).is_empty(): return false
	var migration_us = Time.get_ticks_usec() - started
	var copy = host.world.duplicate(true)
	var samples = []
	var io = []
	for i in range(5):
		host.world.seconds += 1
		host.file_usec = 0
		started = Time.get_ticks_usec()
		if not host.save(): return false
		samples.append(Time.get_ticks_usec() - started)
		io.append(host.file_usec)
	started = Time.get_ticks_usec()
	var reloaded = Host.new()
	if not reloaded.start(key, false).is_empty() or reloaded.world.players.size() != COUNT: return false
	var load_us = Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	if not reloaded.restore_backup(copy, key).is_empty(): return false
	var restore_us = Time.get_ticks_usec() - started
	samples.sort()
	io.sort()
	print("SAVE_PROFILE_DENSE ", JSON.stringify({"players": COUNT, "npc": host.world.fashion.size(), "estate": host.world.estate.size(), "bytes": single.size(),
		"encode_ms": encode_us / 1000.0, "primary_median_ms": samples[2] / 1000.0, "primary_max_ms": samples[4] / 1000.0,
		"write_verify_median_ms": io[2] / 1000.0, "load_ms": load_us / 1000.0, "migration_ms": migration_us / 1000.0,
		"restore_ms": restore_us / 1000.0, "engine_static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC)}))
	return reloaded.world.players[key].household.children[0].name == "Ребёнок" and reloaded.world.players[key].layouts["1"].plant[0] == 2.75
