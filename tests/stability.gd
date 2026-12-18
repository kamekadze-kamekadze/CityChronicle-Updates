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
	var file = FileAccess.open(Host.PATH, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	check(Host.new().start(key, false) != "", "empty world")
	check(FileAccess.get_file_as_string(Host.PATH) == "{}", "original")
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
	print("PASS" if failures == 0 else "FAILURES %d" % failures)
	quit(int(failures > 0))
