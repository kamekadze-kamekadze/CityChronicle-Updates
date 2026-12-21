extends SceneTree

const Lots = preload("res://lots.gd")
const Interior = preload("res://interior.gd")
const Host = preload("res://host.gd")
var faults := 0

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Physical-Home-0461" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		faults += 1
		print("FAIL ", label)

func floor_ui(apartment: Control, level: int) -> void:
	var button := apartment.top.find_child("FloorSwitch", true, false) as Button
	var indicator := apartment.top.find_child("CurrentFloor", true, false) as Label
	check(is_instance_valid(button) and button.text == ("1 этаж ↓" if level == 1 else "2 этаж ↑"),
		"button names and points to the destination from floor %d" % (level + 1))
	check(is_instance_valid(indicator) and indicator.text == "Текущий этаж: %d" % (level + 1),
		"current-floor indicator follows floor %d" % (level + 1))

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
	var mask: String = Lots.rect(10, 9)
	commit.call("estate:plot_checked:30:%d:%s" % [rev, mask])
	var entered: Dictionary = commit.call("estate:visit:30")
	check(entered.me.place == "home" and entered.me.room == 30, "owner enters: " + str(entered.me.msg))
	game.show_world(entered)
	var cells := PackedStringArray()
	# Straight lower run, then the final turn to the upper landing.
	for point in [Vector2i(7, 0), Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3), Vector2i(8, 3)]:
		cells.append(str(Lots.index(point.x, point.y)))
	for v in cells.slice(1, -1):
		var i := int(v)
		mask = mask.substr(0, i) + "0" + mask.substr(i + 1)
	var route := ",".join(cells)
	var current: Dictionary = host.request({"key": owner})
	rev = int(current.estate["30"].get("construction_revision", 0))
	var installed: Dictionary = commit.call("estate:upper_checked:30:%d:%s:%s" % [rev, mask, route])
	check(installed.estate["30"].get("stair") == route and installed.me.plans["130"].get("tiles") == mask, "real checked stair construction and upper slabs: " + str(installed.me.msg))
	if faults: quit(faults); return
	var lower: Dictionary = commit.call("flat:30:0:finebuy:chair~1:1050:400:0")
	check(lower.me.layouts["30"].has("chair~1"), "real ground furniture purchase: " + str(lower.me.msg))
	commit.call("supply:wall:2")
	var adjacent: Dictionary = commit.call("build:wall:v:7:1:0")
	check(adjacent.me.plans["30"].edges.has("v,7,1"), "safe partition parallel to flight: " + str(adjacent.me.msg))
	var remaining := int(adjacent.me.supplies.wall)
	var crossing: Dictionary = commit.call("build:wall:h:7:2:0")
	check(not crossing.me.plans["30"].edges.has("h,7,2") and crossing.me.supplies.wall == remaining, "wall across flight is rejected without spending panels")
	var funds := int(crossing.me.cash)
	var denied: Dictionary = commit.call("flat:30:1:finebuy:chair~2:1050:400:0")
	check(not denied.me.layouts["130"].has("chair~2") and denied.me.cash == funds, "host rejects wrong-floor placement without charging")
	game.show_world(host.request({"key": owner}))
	for i in range(120):
		await process_frame
		if is_instance_valid(game.home_view) and is_instance_valid(game.home_view.flat): break
	var apartment = game.home_view
	if not is_instance_valid(apartment) or not is_instance_valid(apartment.flat):
		print("FAIL apartment did not open: ", game.me.get("place"), " room=", game.me.get("room"), " moving=", game.moving(), " queue=", game.queue.size(), " running=", game.running, " last=", game.me.get("msg"))
		quit(3)
		return
	var flat = apartment.flat
	var shell: Node3D = game.cottages.roots[0].get_node_or_null("FootprintShell")
	check(is_instance_valid(shell) and shell.get_meta("levels", 0) == 2, "street displays the physical two-level shell")
	check(flat.physical_levels() and flat.floor_index == 0 and flat.floor_nav.size() == 2, "two distinct navigation grids")
	if faults > 0: quit(faults); return
	var original := [flat.view.get_instance_id(), flat.camera.get_instance_id(), flat.stage.get_instance_id(), flat.actor.get_instance_id()]
	floor_ui(apartment, flat.floor_index)
	apartment.climb_house()
	var stair_frames := 0
	var last_position: Vector3 = flat.actor.position
	for frame in range(350):
		flat._process(0.02)
		var pos: Vector3 = flat.actor.position
		check(pos.distance_to(last_position) <= 0.11, "continuous stairs movement without teleport")
		if pos.y > 0.15 and pos.y < Interior.FLOOR_HEIGHT - 0.01: stair_frames += 1
		last_position = pos
		if flat.climb_target < 0: break
	check(stair_frames > 20 and flat.floor_index == 1 and is_equal_approx(flat.actor.position.y, Interior.FLOOR_HEIGHT + 0.1), "player ascends to actual upper landing by continuous motion")
	if game.queue.is_empty(): print("FAIL stair completion did not queue authoritative level"); quit(4); return
	floor_ui(apartment, 1)
	var cmd: String = game.queue.pop_front()
	check(cmd == "flat:30:1:level:stairs", "host level changes only after physical movement completes")
	var upper: Dictionary = commit.call(cmd)
	game.show_world(upper)
	apartment._process(0.0)
	var undone: Dictionary = commit.call("build:undo")
	check(undone.me.msg == "История пуста" and undone.me.plans["30"].edges.has("v,7,1") and undone.me.layouts["30"].has("chair~1"), "upper undo cannot revert ground snapshots")
	var hole: Dictionary = commit.call("flat:30:1:finebuy:chair~2:750:250:0")
	check(not hole.me.layouts["130"].has("chair~2"), "cannot place furniture in stair well")
	var furnished: Dictionary = commit.call("flat:30:1:finebuy:chair~2:1050:400:0")
	check(furnished.me.layouts["130"].has("chair~2") and furnished.me.layouts["30"].has("chair~1"), "same x/z belongs to different floors: " + str(furnished.me.msg))
	game.show_world(furnished)
	apartment._process(0.0)
	check(flat.floor_index == 1 and flat.layout.has("chair~2") and not flat.layout.has("chair~1"), "upper furniture models distinct")
	check(is_equal_approx(flat.models["chair~2"].position.y, Interior.FLOOR_HEIGHT), "furniture uses physical upper height")
	apartment.use_item("chair~2", "chair")
	for frame in range(420):
		flat._process(0.03)
		if flat.doing.is_empty(): break
	if game.queue.is_empty(): print("FAIL upper furniture action not sent"); quit(5); return
	cmd = game.queue.pop_front()
	check(cmd == "flat:30:1:interact:chair~2.chair", "real furniture action tagged with upper floor")
	var acted: Dictionary = commit.call(cmd)
	game.show_world(acted)
	apartment._process(0.0)
	check(acted.me.get("wear", {}).get("chair~2", 0) == 2, "upper furniture action actually completes on host")
	check([flat.view.get_instance_id(), flat.camera.get_instance_id(), flat.stage.get_instance_id(), flat.actor.get_instance_id()] == original, "stairs, furniture and domestic action retain visual context")
	var reopened = Host.new()
	check(reopened.start(owner, false).is_empty(), "restart from real saved world")
	var reloaded: Dictionary = reopened.request({"key": owner})
	check(reloaded.me.layouts["130"].has("chair~2") and Interior.active_floor(reloaded.me) == 1, "reloaded save retains upper furniture and floor")
	game.show_world(reloaded)
	apartment.rebuild()
	check(flat.layout.has("chair~2") and is_equal_approx(flat.actor.position.y, Interior.FLOOR_HEIGHT + 0.1), "reopened apartment spawns safely upstairs")
	floor_ui(apartment, flat.floor_index)
	apartment.climb_house()
	var descending_frames := 0
	for frame in range(350):
		flat._process(0.02)
		if flat.actor.position.y > 0.15 and flat.actor.position.y < Interior.FLOOR_HEIGHT - 0.01: descending_frames += 1
		if flat.climb_target < 0: break
	check(descending_frames > 20 and flat.floor_index == 0 and is_equal_approx(flat.actor.position.y, 0.1), "descending uses the same safe route reversed")
	if game.queue.is_empty(): print("FAIL descent did not send floor transition"); quit(6); return
	cmd = game.queue.pop_front()
	floor_ui(apartment, 0)
	check(cmd == "flat:30:0:level:stairs", "floor state changes back to ground after descent")
	check(Interior.active_floor(commit.call(cmd).me) == 0, "host agrees on the ground floor")
	check(commit.call("leave_flat").me.place == "porch", "existing street entrance still works after descent")
	if faults == 0: print("PASS physical two-floor household, both landings, placement, action, restart and viewport stability")
	quit(faults)
