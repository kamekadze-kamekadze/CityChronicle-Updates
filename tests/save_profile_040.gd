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
