extends SceneTree

const Host = preload("res://host.gd")
const Family = preload("res://household.gd")
const City = preload("res://city.gd")
var failures = 0

class Client:
	var queue = ["previous"]
	var me = {"seq": 3}
	func moving(): return false
	func command(cmd): queue.append(cmd)

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-038":
		quit(2)
		return
	var key = "a".repeat(48)
	var host = Host.new()
	host.owner = key
	host.world.estate = {}
	var q = {"key": key, "start": 500.0, "look": 0.0}
	var p = host.request(q).me
	check(p.cash == 500, "owner")
	q.seq = 1
	q.action = "test_cash_30"
	host.request(q)
	host.request(q)
	check(p.cash == 1000500 and p.seq == 1, "replay")
	var loaded = Host.new()
	check(loaded.start(key, false) == "" and loaded.world.players[key].cash == p.cash, "load")
	loaded.world.erase("boutique")
	check(not Host.valid_world(loaded.world), "incomplete boutique")
	loaded.world.erase("fashion")
	loaded.world.erase("fashion_day")
	loaded.world.erase("estate")
	loaded.world.players[key].erase("style")
	check(loaded.save() and Host.new().start(key, false) == "", "legacy v1")
	check(not host.save("user://missing-parent/test.json"), "write failure")
	var good_before_corruption = FileAccess.get_file_as_bytes(Host.PATH)
	var file = FileAccess.open(Host.PATH, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	check(Host.new().start(key, false) != "", "empty world")
	check(FileAccess.get_file_as_string(Host.PATH) == "{}", "original")
	check(not host.save(), "autosave cannot replace corrupt primary")
	check(host.write_world_file(Host.PATH, good_before_corruption), "reset isolated fixture after corruption")
	check(host.start(key, false).is_empty(), "reopen fixture after external test write")
	p = host.world.players[key]
	host.world.estate["1"] = {"owner": 2, "listed": true}
	Host.Housing.trade(p, "estate:rent:1", host.world, host.prices)
	check(p.cash == 1000500 and p.room == 0, "missing landlord")
	p.place = "clinic"
	City.apply(p, "checkup", host.prices)
	check(p.cash == 1000500, "free checkup")
	City.apply(p, "checkup", {"checkup": 25})
	check(p.cash == 1000475, "priced checkup")
	p.place = "home"
	p.room = 1
	p.household = {"stage": 3, "other": {"name": "Б", "style": [0], "look": 1}, "memory": [], "last": {}, "children": [], "due_birth": 1}
	Family.act(p, "family:surname:А:Б", 500)
	check(p.name.ends_with(" А:Б"), "surname")
	Family.act(p, "family:birth:В:Г", 500)
	check(p.household.children.size() == 1 and p.household.children[0].name == "В:Г", "birth")
	p.friends = {"1": {"phone": true, "bond": 10, "love": 0}}
	host.community.act(host, p, "community:write:1:а:б", 500)
	check("а:б" in str(p.friends["1"].get("memory")), "write")
	for op in ["post", "chat"]:
		host.community.act(host, p, "community:" + op + ":12:34", 500)
		check(host.world[op][0][1] == "12:34", op)
	host.community.progress(p, 1, 500)
	p.household.other.merge({"cash": 42, "since": 500})
	p.household.merge({"id": "2", "due": 0, "fund": 13})
	host.world.estate["1"] = {"owner": p.id, "listed": false}
	host.world.seconds = 110000
	var money = p.cash
	host.apply_action(p, "family:successor:0")
	check(p.cash == money + 55 and p.name == "В:Г" and p.room == 1, "inheritance")
	var restored = Host.new()
	check(host.save() and restored.start(key, false) == "", "resave")
	check(restored.world.estate["1"].owner == restored.world.players[key].id and restored.world.players[key].cash == money + 55, "property")
	var original = [1, 2, 3, 3, 2, 2, 3, 255]
	check(Host.Life.safe_style(original) == original, "valid style")
	check(Host.Life.safe_style([null, -1, 4, "x", 7, 3, 4, 256]) == [0, 0, 0, 0, 0, 0, 0, 0], "invalid style")
	var portrait = preload("res://portrait.gd").new()
	portrait.configure({"style": [0], "look": -8}, ["abcdef"])
	check(portrait.shirt == Color("abcdef"), "portrait")
	portrait.free()
	for apartment in [true, false]:
		var view = preload("res://apartment.gd").new() if apartment else preload("res://estate.gd").new()
		view.g = Client.new()
		var field = "pending" if apartment else "pending_action"
		view.set(field, "flat:1:0:do:rest")
		view.call("finish_task" if apartment else "submit_task")
		check(view.get(field) != "", "pending " + field)
		view.g.queue.clear()
		view.flush_task()
		view.flush_task()
		check(view.g.queue == ["flat:1:0:do:rest"] and view.get(field) == "", "once " + field)
		for child in ([view.top, view.bottom, view.note, view.surface, view.deck] if apartment else [view.body]):
			child.free()
		view.free()
	run_stage_two.call_deferred()

func lan_exchange(client, payload, allow_timeout = false):
	var err = client.request("http://127.0.0.1:8787", [], HTTPClient.METHOD_POST, JSON.stringify(payload))
	check(err == OK, "LAN HTTP request")
	var reply = await client.request_completed
	if allow_timeout and reply[0] == HTTPRequest.RESULT_TIMEOUT: return {}
	check(reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200, "LAN HTTP response %d/%d" % [reply[0], reply[1]])
	if reply[1] != 200: return {}
	var result = JSON.parse_string(reply[3].get_string_from_utf8())
	return result if result is Dictionary else {}

func run_stage_two():
	var key = "a".repeat(48)
	var host = Host.new()
	host.owner = key
	host.world.estate = {}
	host.request({"key": key, "start": 500.0, "look": 0.0})
	var backup = host.world.duplicate(true)
	check(Host.new().restore_backup(backup, "b".repeat(48)) != "", "foreign backup")
	for corrupt in ["", "{", "null", "[]", "{}", '{"version":0,"seconds":0,"players":{}}']:
		var f = FileAccess.open(Host.PATH, FileAccess.WRITE)
		f.store_string(corrupt)
		f.close()
		check(Host.new().start(key, false) != "", "reject invalid " + corrupt)
		var restore_error = Host.new().restore_backup(backup, key)
		check(restore_error == "", "restore over " + corrupt + " " + restore_error)
		check(Host.new().start(key, false) == "", "load restored")
		var archived = false
		var recovery_folder = ProjectSettings.globalize_path("user://")
		for name in DirAccess.get_files_at(recovery_folder):
			if name.begins_with("quarter-recovery-") and FileAccess.get_file_as_bytes(recovery_folder.path_join(name)) == corrupt.to_utf8_buffer():
				archived = true
		check(archived, "original bytes archived " + corrupt)
	var before = Host.new()
	check(before.start(key, false) == "", "read healthy world")
	before.world.players[key].seq = 9
	check(before.save(), "save sequence")
	check(Host.new().restore_backup(backup, key) == "", "restore healthy world")
	var rollback = Host.new()
	check(rollback.start(key, false) == "" and rollback.world.players[key].seq == 9, "rollback sequence watermark")
	var missing_key = "c".repeat(48)
	check(rollback.request({"key": missing_key, "seq": 1, "start": 500.0, "look": 0.0}).has("error") and not rollback.world.players.has(missing_key), "no player creation on retry")
	check(Host.valid_world(JSON.parse_string(FileAccess.get_file_as_string("user://before.json"))), "undo slot")
	var lan_error = host.start(key, true)
	check(lan_error.is_empty(), "LAN host " + lan_error)
	if lan_error.is_empty():
		var pump = func(): host.tick(0)
		process_frame.connect(pump)
		var http = HTTPRequest.new()
		root.add_child(http)
		http.timeout = 6
		await process_frame
		var q = {"key": "b".repeat(48), "invite": host.code, "start": 1000, "look": 0, "name": "Ирина"}
		var joined = await lan_exchange(http, q, true)
		if joined.is_empty():
			print("LAN initial connection timed out. Retrying.")
			joined = await lan_exchange(http, q)
		check(joined.get("me", {}).get("name") == "Ирина", "LAN client with UTF-8")
		q.world_epoch = joined.get("world_epoch", "")
		q.seq = 1
		q.action = "estate:rent:1"
		host.world.estate["1"] = {"owner": 1, "listed": true}
		var price = Host.Housing.fee(1, host.prices)
		var paid = await lan_exchange(http, q)
		http.queue_free()
		http = HTTPRequest.new()
		root.add_child(http)
		http.timeout = 4
		var repeated = await lan_exchange(http, q)
		check(paid.get("me", {}).get("cash") == 1000 - price, "tenant charged once")
		check(repeated.get("me", {}).get("cash") == 1000 - price, "retry after reconnect")
		check(host.world.players[key].cash == 500 + price, "offline landlord credited once")
		var reload = Host.new()
		check(reload.start(key, false) == "", "reload paid transaction")
		check(reload.request(q).get("me", {}).get("cash") == 1000 - price, "persisted seq")
		http.queue_free()
		process_frame.disconnect(pump)
		host.listener.stop()
	check_ui()
	check_leasing()
	print("PASS" if failures == 0 else "FAILURES %d" % failures)
	quit(int(failures > 0))

class HudGame:
	var me = {"id": 1}
	var menu: Control

func check_ui():
	var menu = Control.new()
	menu.hide()
	var actions = Control.new()
	actions.hide()
	var dialog = preload("res://street_dialog.gd").new()
	dialog.game = HudGame.new()
	dialog.game.menu = menu
	dialog.hud_visibility[actions] = true
	dialog.restore_hud()
	check(actions.visible, "restore HUD")
	actions.hide()
	menu.show()
	dialog.hud_visibility[actions] = true
	dialog.restore_hud()
	check(not actions.visible, "HUD stays hidden in menu")
	dialog.body.free()
	dialog.free()
	actions.free()
	menu.free()

	var phone = preload("res://phone_shell.gd").new()
	for child in [phone.shade, phone.desk, phone.dim, phone.search, phone.grid]:
		phone.add_child(child)
	phone.size = Vector2(304, 602)
	root.add_child(phone)
	var touch = InputEventScreenTouch.new()
	touch.index = 1
	touch.position = Vector2(100, 200)
	touch.pressed = true
	phone._input(touch)
	var other = InputEventScreenTouch.new()
	other.index = 2
	other.position = Vector2(100, 80)
	phone._input(other)
	check(phone.shade.visible, "second finger ignored")
	touch.position = other.position
	touch.pressed = false
	phone._input(touch)
	check(not phone.shade.visible, "touch swipe dismisses shade")
	phone.queue_free()

func check_leasing():
	var market = Host.Housing.Market
	var owner = {"id": 1, "cash": 0}
	var home = {"owner": 1, "listed": false}
	var world = {"players": {"owner": owner}, "estate": {"1": home}, "seconds": 0}
	market.lease({"id": 2}, home, "npc", 75, market.minute(world))
	check(not home.has("lease"), "nonowner cannot lease")
	market.lease(owner, home, "npc", 75, market.minute(world))
	world.seconds = 100000
	market.settle(world)
	market.settle(world)
	check(owner.cash == market.TERM * 75 and home.income == owner.cash, "lease paid once with catch-up")
