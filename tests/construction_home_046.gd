extends SceneTree

const Lots = preload("res://lots.gd")
var faults := 0

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-House-046" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		faults += 1
		if faults <= 10: print("FAIL ", label)

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var owner: String = host.owner
	var commit := func(action: String) -> Dictionary:
		return host.request({"key": owner, "seq": int(host.world.players[owner].seq) + 1, "action": action})
	commit.call("test_cash_30")
	var buy: Dictionary = commit.call("estate:land:30")
	var rev: int = int(buy.estate["30"].get("construction_revision", 0))
	var build: Dictionary = commit.call("estate:plot_checked:30:%d:%s" % [rev, Lots.rect(15, 10)])
	check(build.estate["30"].get("tiles", "").count("1") == 150, "checked purchase produces the selected connected area")
	var entered: Dictionary = commit.call("estate:visit:30")
	check(entered.me.place == "home" and entered.me.room == 30, "owner enters built house: " + entered.me.msg)
	game.show_world(entered)
	for item in [["bed~1",350,0],["shower~1",875,-200],["wc~1",425,-200],["stove~1",1050,0],["fridge~1",925,275],["chair~1",220,-190],["pc~1",1220,-160]]:
		var reply: Dictionary = commit.call("flat:30:0:finebuy:%s:%d:%d:0" % item)
		check(reply.me.get("layouts", {}).get("30", {}).has(item[0]), "catalog and nav allow " + item[0] + ": " + reply.me.msg)
	if faults > 0: quit(faults); return
	game.show_world(host.request({"key": owner}))
	for i in range(120):
		await process_frame
		if is_instance_valid(game.home_view) and is_instance_valid(game.home_view.flat): break
	var apartment = game.home_view
	if not is_instance_valid(apartment) or not is_instance_valid(apartment.flat):
		print("FAIL home view not open: ", game.me.place, " room=", game.me.room, " moving=", game.moving(), " queue=", game.queue.size())
		quit(3)
		return
	var flat = apartment.flat
	var original := [flat.view.get_instance_id(), flat.camera.get_instance_id(), flat.stage.get_instance_id(), flat.actor.get_instance_id()]
	var presets := ["low", "medium", "high", "custom"]
	var actions := [["bed~1","rest"],["shower~1","wash"],["wc~1","toilet"],["stove~1","cook"],["fridge~1","snack"],["chair~1","chair"],["pc~1","pc"],["","mop"]]
	var completed := 0
	for i in range(100):
		if i % 25 == 0:
			game.graphics_settings.choose(presets[i / 25])
			game.apply_graphics()
		var row: Array = actions[i % actions.size()]
		if row[0] == "": apartment.mop()
		else: apartment.use_item(row[0], row[1])
		check(flat.doing == row[1], "starts action: " + row[1])
		for frame in range(420):
			flat._process(0.04)
			if flat.doing.is_empty(): break
		if apartment.sequence < 0 or game.queue.is_empty():
			check(false, "expected a dispatched furniture interaction: " + row[1])
			break
		var command: String = game.queue.pop_front()
		var expected := "flat:30:0:mop:floor" if row[0] == "" else "flat:30:0:interact:%s.%s" % row
		check(command == expected, "UI sends the exact authorized operation")
		var reply: Dictionary = commit.call(command)
		check(not reply.has("rejected_seq") and not reply.has("error") and int(reply.me.seq) == apartment.sequence and reply.me.msg not in ["Действие недоступно", "Нет предмета", "Недостаточно денег", "Холодильник полон", "Поломка • нужен ремонт"], "host completes " + str(row) + ": " + reply.me.msg)
		game.show_world(reply)
		apartment._process(0.0)
		check(apartment.sequence == -1 and flat.doing.is_empty(), "task and ACK settle")
		check([flat.view.get_instance_id(), flat.camera.get_instance_id(), flat.stage.get_instance_id(), flat.actor.get_instance_id()] == original, "built house retains live render nodes")
		completed += 1
		if i == 9 or i == 99:
			print("HOUSE MEMORY actions=", i + 1, " static_bytes=", OS.get_static_memory_usage(), " resources=", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		if i % 10 == 9: await process_frame
	check(completed == 100, "100 completed actions")
	if faults == 0: print("PASS construction home 0.4.6 (100 furnished-house operations)")
	quit(faults)
