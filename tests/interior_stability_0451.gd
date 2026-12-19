extends SceneTree
var faults := 0
var game
var host
var owner: String
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Interior-Stability-0451" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()
func check(ok: bool, label: String):
	if not ok:
		faults += 1
		if faults <= 8: print("FAIL ", label)
func commit(action: String) -> Dictionary:
	return host.request({"key":owner,"seq":int(host.world.players[owner].seq) + 1,"action":action})
func ids(apartment) -> Array:
	return [apartment.flat.get_instance_id(), apartment.flat.view.get_instance_id(), apartment.flat.camera.get_instance_id(), apartment.flat.stage.get_instance_id(), apartment.flat.actor.get_instance_id()]
func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.tutorial = false
	game.open_world(false)
	host = game.host_server
	owner = host.owner
	commit("test_cash_30")
	game.show_world(commit("estate:rent:1"))
	for i in range(6):
		await process_frame
		if is_instance_valid(game.home_view) and is_instance_valid(game.home_view.flat): break
	var apartment = game.home_view
	if not is_instance_valid(apartment) or not is_instance_valid(apartment.flat): quit(3); return
	var expected := ids(apartment)
	var flat = apartment.flat
	var presets = ["low","medium","high","custom"]
	var completed := 0
	var moves := 0
	var actions := ["rest", "wash", "toilet", "make", "tidy", "cook", "snack", "soup"]
	for i in range(100):
		if i % 25 == 0:
			game.graphics_settings.choose(presets[i / 25])
			game.apply_graphics()
		if i == 0:
			await process_frame
			await process_frame
		var verb: String = actions[i % actions.size()]
		var start: Vector3 = flat.actor.position
		apartment.perform(0, verb, "")
		check(flat.doing == verb, "path and task accepted: " + verb)
		for frame in range(270):
			flat._process(0.04)
			if flat.actor.position.distance_to(start) > 0.1: moves += 1
			if flat.doing.is_empty(): break
		if apartment.sequence < 0 or game.queue.is_empty():
			check(false, "completion dispatched to game queue: " + verb)
			break
		var action: String = game.queue.pop_front()
		check(action == "flat:1:0:do:" + verb, "recognized authoritative apartment operation")
		var seq: int = apartment.sequence
		var reply := commit(action)
		check(not reply.has("error") and not reply.has("rejected_seq") and int(reply.me.seq) == seq, "host committed task")
		game.show_world(reply)
		apartment._process(0.0)
		check(apartment.sequence == -1 and flat.doing.is_empty() and flat.actor.get_meta("character_pose","") == "", "ACK and pose cleanup")
		check(ids(apartment) == expected, "ordinary task replaced live nodes: " + verb)
		completed += 1
		if i == 9:
			print("MEMORY warm10 ", OS.get_static_memory_usage(), " resources ", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		if i % 10 == 9: await process_frame
	check(completed == 100 and moves > 100, "100 complete actions with real route and pose ticks")
	print("MEMORY after100 ", OS.get_static_memory_usage(), " resources ", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var camera := flat.camera.get_instance_id() as int
	var changed: Dictionary = host.world.players[owner]
	changed.light = not changed.get("light", false)
	game.show_world(host.request({"key":owner}))
	apartment._process(0.0)
	check(ids(apartment) == expected and flat.last_lighting[0] == changed.light, "lights updated locally, stable room and hero")
	changed.style = [1, 1, 1, 1, 1, 1, 1, 1]
	changed.career_045 = {"job":"barista","active":{"step":0,"day":0,"started":480,"last":479}}
	game.show_world(host.request({"key":owner}))
	apartment._process(0.0)
	check(ids(apartment).slice(0, 4) == expected.slice(0, 4) and ids(apartment)[4] != expected[4], "appearance replaced only hero")
	check(flat.actor.get_node("CharacterVisual").look.get("uniform") == "barista", "uniform room rig")
	for ang in [-PI,-PI/2,0.0,PI/2,PI]:
		for high in [false,true]:
			flat.reveal(high,ang)
			check(flat.rear.visible != flat.cut_rear.visible and flat.west.visible != flat.cut_west.visible and flat.east.visible != flat.cut_east.visible, "no simultaneous overlapping wall variants")
	flat.reveal(false,0.47)
	apartment.perform(0,"wash","")
	var pre_seq := int(host.world.players[owner].seq)
	check(apartment.cancel_local_task() and flat.doing == "" and apartment.pending == "" and int(host.world.players[owner].seq) == pre_seq, "cancel unsubmitted action")
	apartment.perform(0,"rest","")
	check(not flat.doing.is_empty(), "rapid restart after cancellation")
	check(host.save(), "save while local animation pending")
	var restored = load("res://host.gd").new()
	check(restored.start(owner,false).is_empty() and restored.world.players[owner].room == 1 and int(restored.world.players[owner].seq) == pre_seq, "host restart does not commit pending visual task")
	apartment.cancel_local_task()
	game.show_world(commit("home_light"))
	apartment._process(0.0)
	check(flat.camera.get_instance_id() == camera and flat.actor.get_node("CharacterVisual").look.get("uniform") == "barista", "lighting variant retains viewport and uniform")
	game.show_world(commit("estate:leave:1"))
	await process_frame
	await process_frame
	check(not is_instance_valid(apartment), "exit frees the apartment")
	if faults == 0: print("PASS interior stability 0.4.5.1 (100 household operations)")
	quit(0 if faults == 0 else 1)
