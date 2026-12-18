extends SceneTree

const Prices = preload("res://price_config.gd")
const PATH = "user://prices-040-test.json"

func write(value):
	var f = FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(value)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Prices-040" or FileAccess.file_exists(PATH):
		quit(2)
		return
	var released = JSON.parse_string(FileAccess.get_file_as_string("res://prices.json"))
	var failures = 0
	var variants = ["{", "[]", "{}", JSON.stringify({"start": [500]})]
	for field in ["deposit", "withdraw", "pay", "food"]:
		var broken = released.duplicate(true)
		broken[field] = -1
		variants.append(JSON.stringify(broken))
	var broken = released.duplicate(true)
	broken.estate.center.pop_back()
	variants.append(JSON.stringify(broken))
	broken = released.duplicate(true)
	broken.estate.resale = 101
	variants.append(JSON.stringify(broken))
	broken = released.duplicate(true)
	broken.start = [0, 500, 500]
	variants.append(JSON.stringify(broken))
	broken = released.duplicate(true)
	broken.deposit = 0.5
	variants.append(JSON.stringify(broken))
	broken = released.duplicate(true)
	broken.erase("deposit")
	variants.append(JSON.stringify(broken))
	if Prices.load_prices(PATH) != released: failures += 1
	for body in variants:
		write(body)
		if Prices.load_prices(PATH) != released: failures += 1
	var custom = released.duplicate(true)
	custom.deposit = 110
	custom.checkup = 25
	write(JSON.stringify(custom))
	if Prices.load_prices(PATH) != JSON.parse_string(JSON.stringify(custom)): failures += 1
	write("{}")
	var local = Prices.load_prices(PATH)
	if local.has("estate"): local.estate.center[0] = 1
	if Prices.load_prices(PATH) != released: failures += 1
	if Prices.load_prices() != released: failures += 1
	var host = preload("res://host.gd").new()
	host.prices = Prices.load_prices(PATH)
	var key = "a".repeat(48)
	if not host.start(key, false).is_empty(): failures += 1
	var joined = host.request({"key": key, "start": 500.0, "look": 0.0})
	if joined.get("me", {}).get("cash") != 500: failures += 1
	var deposit = host.request({"key": key, "seq": 1, "action": "mobile:deposit"})
	if deposit.get("me", {}).get("cash") != 400 or deposit.get("me", {}).get("savings") != 100: failures += 1
	print("PASS prices 0.4.0" if failures == 0 else "FAIL prices 0.4.0 %d" % failures)
	quit(int(failures > 0))
