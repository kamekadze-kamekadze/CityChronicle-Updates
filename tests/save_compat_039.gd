extends SceneTree
const Host = preload("res://host.gd")
const KEY = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

func _initialize():
	var args = OS.get_cmdline_user_args()
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Upgrade-039" or args.size() != 2:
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
	var command = {"key": KEY, "seq": 1, "action": "test_cash_30"}
	if phase == "seed":
		h.request(profile)
		h.request(command)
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
	var p = h.world.players[KEY]
	if p.name != profile.name or p.look != 1 or p.cash != 1001000 or p.seq != 1:
		quit(9)
		return
	print("PASS save fixture " + build + " " + phase)
	quit()
