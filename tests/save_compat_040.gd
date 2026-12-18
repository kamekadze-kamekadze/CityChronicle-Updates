extends SceneTree
const Host = preload("res://host.gd")
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const KEY = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

func _initialize():
	var args = OS.get_cmdline_user_args()
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Upgrade-040" or args.size() != 2:
		quit(2)
		return
	var phase = args[0]
	var build = args[1]
	var h = Host.new()
	if phase == "seed" and FileAccess.file_exists(Host.PATH):
		quit(3)
		return
	if not h.start(KEY, false).is_empty():
		quit(4)
		return
	var profile = {"key": KEY, "start": 1000.0, "look": 1.0, "name": "Квартал " + build}
	var guest = {"key": GUEST, "start": 500.0, "look": 2.0, "name": "Гость " + build}
	var command = {"key": KEY, "seq": 1, "action": "test_cash_30"}
	if phase == "seed":
		h.request(profile)
		h.request(command)
		h.request(guest)
		h.request({"key": GUEST, "seq": 1, "action": "normal"})
		h.world.estate["1"] = {"owner": h.world.players[GUEST].id, "listed": true}
		if not h.save():
			quit(5)
			return
		var config = ConfigFile.new()
		config.set_value("local", "owner", KEY)
		if config.save("user://local.cfg") != OK:
			quit(6)
			return
	elif phase == "check":
		var config = ConfigFile.new()
		if config.load("user://local.cfg") != OK or config.get_value("local", "owner", "") != KEY or not h.world.players.has(KEY):
			quit(7)
			return
		h.request(profile)
		h.request(command)
	else:
		quit(8)
		return
	if h.world.players.size() != 2 or not h.world.players.has(GUEST):
		quit(10)
		return
	var saved_guest = h.world.players[GUEST]
	if saved_guest.name != guest.name or saved_guest.look != 2 or saved_guest.cash != 500 or saved_guest.seq != 1 or h.world.estate.get("1", {}).get("owner") != saved_guest.id:
		quit(11)
		return
	var p = h.world.players[KEY]
	if p.name != profile.name or p.look != 1 or p.cash != 1001000 or p.seq != 1:
		quit(9)
		return
	print("PASS save fixture " + build + " " + phase)
	quit()
