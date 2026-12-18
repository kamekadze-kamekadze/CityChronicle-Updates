extends SceneTree
## Isolated actual main/host/flat scene, plus a controlled co-location snapshot.
## The snapshot does not claim the property market admits two independent leases.
const Lots = preload("res://lots.gd")
const GUEST_KEY = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var faults := 0
var game
var host
var owner_key: String

func _initialize(): call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		faults += 1
		print("FAIL ", label)

func request(action: String) -> Dictionary:
	var seq := int(host.world.players[owner_key].seq) + 1
	var reply: Dictionary = host.request({"key": owner_key, "seq": seq, "action": action})
	check(not reply.has("error") and reply.get("me", {}).get("seq", -1) == seq, "host executes " + action)
	return reply

func ready_view(room: int) -> Node:
	for frame in range(10):
		await process_frame
		if is_instance_valid(game.home_view) and game.home_view.n == room and is_instance_valid(game.home_view.flat):
			return game.home_view
	check(false, "inside view opened for room %d" % room)
	return null

func modern(actor: Node3D, label: String) -> Node3D:
	if not is_instance_valid(actor):
		check(false, label + " actor exists")
		return null
	var visual := actor.get_node_or_null("CharacterVisual") as Node3D
	if visual != null:
		visual.refresh_now()
	check(visual != null and visual.has_modern_model(), label + " modern rig rendered")
	return visual

func wait_exit(old: Node):
	for frame in range(4): await process_frame
	check(not is_instance_valid(old) and not is_instance_valid(game.home_view), "exiting frees old interior")

func check_furniture_anchors(flat):
	# Use bounds from the furniture geometry, not copies of anchor constants.
	for data in [["sofa", "chair"], ["sofa@2", "chair"], ["pouf", "chair"], ["chair@3", "chair"], ["wc", "toilet"], ["wc@2", "toilet"],
			["shower", "wash"], ["shower@2", "wash"], ["bed", "rest"], ["bed@2", "rest"]]:
		var item: String = data[0]
		if not flat.models.has(item): flat.furniture(item, [16.0, 12.0, 1])
		var group := flat.models[item] as Node3D
		flat.path.clear()
		flat.doing = data[1]
		flat.target = item
		flat.timer = 0
		flat._process(0.2)
		var body := modern(flat.actor, "fixture " + item)
		if body:
			body.set_pose_now()
			var skel := body.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var anchor := group.to_local(flat.actor.global_position)
			var pelvis := group.to_local(skel.to_global(skel.get_bone_global_pose(skel.find_bone("pelvis")).origin))
			var sample := pelvis if item.begins_with("bed") else anchor
			var top := 0.0
			var bottom := INF
			var local := group.global_transform.affine_inverse()
			for mesh in group.find_children("*", "MeshInstance3D", true, false):
				var bounds: AABB = (local * mesh.global_transform) * mesh.mesh.get_aabb()
				bottom = minf(bottom, bounds.end.y)
				if sample.x >= bounds.position.x and sample.x <= bounds.end.x and sample.z >= bounds.position.z and sample.z <= bounds.end.z:
					top = maxf(top, bounds.end.y)
			if item.begins_with("bed"):
				check(top > 0.5 and pelvis.y - top > 0.03 and pelvis.y - top < 0.26 and flat.actor.rotation.x < -1.4, "prone waist follows " + item + " bedding")
			elif item.begins_with("shower"):
				check(absf(anchor.y - bottom) < 0.01, "shower feet sit on actual tray for " + item)
			else:
				check(top > 0.4 and pelvis.y - top > 0.045 and pelvis.y - top < 0.16, "pelvis clears actual cushion/rim for " + item)
		flat.reset_task_pose()
		flat.doing = ""
		flat.timer = 0

func exercise_flat(view: Node):
	var flat = view.flat
	flat.set_process(false)
	var moved := false
	for cell in flat.nav.region.size.x * flat.nav.region.size.y:
		var pos: Vector2i = flat.nav.region.position + Vector2i(cell % flat.nav.region.size.x, cell / flat.nav.region.size.x)
		if flat.nav.is_point_solid(pos): continue
		if (Vector2(pos) / 4.0).distance_to(Vector2(flat.actor.position.x, flat.actor.position.z)) < 0.75: continue
		if not flat.route(Vector2(pos) / 4.0): continue
		var at: Vector3 = flat.actor.position
		for frame in range(4): flat._process(0.1)
		moved = flat.actor.position.distance_to(at) > 0.15
		break
	check(moved, "room walk follows established path")
	flat.path.clear()
	for selection in [["rest", "bed"], ["chair", "sofa"], ["chair", "chair"], ["wash", "shower"]]:
		if not flat.models.has(selection[1]): continue
		var old_position: Vector3 = flat.actor.position
		flat.doing = selection[0]
		flat.target = selection[1]
		flat.timer = 0
		flat._process(0.25)
		check(flat.actor.position.distance_to(old_position) > 0.01 or flat.actor.rotation.x != 0.0, "prop alignment " + selection[0])
		modern(flat.actor, "during " + selection[0])
		var expected: String = {"rest": "sleep", "chair": "sit", "wash": "domestic"}[selection[0]]
		check(flat.actor.get_meta("character_pose", "") == expected, "pose selects " + expected)
		flat._process(1.5)
		check(flat.doing == "" and flat.actor.get_meta("character_pose", "") == "", "pose clears on completion")
		if flat.has_method("reset_task_pose"):
			check(flat.actor.position.is_equal_approx(old_position), "recovers position after " + selection[0])
		flat.actor.position = old_position
		flat.actor.rotation = Vector3.ZERO
	flat.target = ""
	flat.doing = "mop"
	flat._process(0.25)
	check(is_instance_valid(flat.mop_handle), "cleanup retains mop prop")
	modern(flat.actor, "during cleanup")
	check(flat.actor.has_meta("character_right_target") and flat.actor.has_meta("character_left_target"), "cleanup publishes two prop grips")
	flat._process(1.5)
	check(not is_instance_valid(flat.mop_handle) and not flat.actor.has_meta("character_right_target"), "cleanup releases prop and hand target")
	flat.return_spot = null
	check_furniture_anchors(flat)
	flat.set_process(true)

func run():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Interior-0441" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.nickname.text = "Антон Тестовый"
	game.tutorial = false
	game.capital.select(2)
	game.open_world(false)
	await process_frame
	if not game.running or game.me.is_empty():
		quit(3)
		return
	host = game.host_server
	owner_key = host.owner
	var avatar_id := int(game.me.id)
	game.graphics_settings.choose("high")
	var street = modern(game.people[avatar_id], "street")
	game.show_world(request("test_cash_30"))
	game.show_world(request("estate:rent:7"))
	var view = await ready_view(7)
	if view == null:
		quit(4)
		return
	var indoor = modern(view.flat.actor, "old-building renter")
	if street != null and indoor != null:
		check(indoor.look == street.look, "street and home appearance match")
	exercise_flat(view)
	# Keep a real host-authoritative clothing command in this path.
	game.show_world(request("style:1:2:3:1:2"))
	for frame in range(5): await process_frame
	var updated = modern(view.flat.actor, "dressed home actor")
	var street_actor: Node3D = game.people[avatar_id]
	var street_visual = street_actor.get_node_or_null("CharacterVisual")
	if updated != null and street_visual != null:
		check(updated.look == street_visual.look, "clothing remains identical indoors and outdoors")
	check(int(game.me.id) == avatar_id and int(game.me.look) == 2, "appearance update does not change player id")
	var cash := int(game.me.cash)
	var garment = request("wear:02")
	game.show_world(garment)
	for frame in range(4): await process_frame
	var dressed = modern(view.flat.actor, "equipped garment in apartment")
	if dressed != null:
		check(dressed.look.top_shape == 2 and dressed.look.style == game.Life.safe_style(garment.me.style), "visible garment matches existing saved outfit")
	check(int(game.me.cash) == cash - 420 and "wear02" in game.me.closet, "existing garment purchase charges the correct amount")
	# These are presentation fixtures on a copy, not live owner saved data.
	var guest: Dictionary = host.request({"key": GUEST_KEY, "name": "Сетевой гость", "start": game.latest.prices.start[0], "look": 1}, true)
	check(not guest.has("error") and not guest.get("me", {}).is_empty(), "host recognizes independent guest")
	if not guest.has("error"):
		var guest_id := int(guest.me.id)
		var snapshot: Dictionary = host.request({"key": owner_key}).duplicate(true)
		for player in snapshot.players:
			if int(player.id) == guest_id:
				player.room = 7
				player.place = "home"
		snapshot.me.household = {"id": "1", "partner_active": false, "activity": "Спит", "other": {"name": "Елена", "age": 27, "look": 1, "style": [1, 2, 0, 0]},
			"children": [{"name": "Саша", "born": -3 * 1440, "look": 2, "style": [0, 0, 0, 0]}]}
		snapshot.me.meeting = {"id": "2", "place": "home", "title": "Дружеская встреча", "until": int(snapshot.minutes) + 20}
		game.show_world(snapshot)
		for frame in range(5): await process_frame
		check(view.family_models.size() == 2, "one partner and one child")
		for family_actor in view.family_models: modern(family_actor, "family member")
		modern(view.guest, "resident visitor")
		var visible_remote = view.get("remote_players")
		check(visible_remote is Dictionary and visible_remote.has(guest_id), "remote co-occupant has one room actor")
		if visible_remote is Dictionary and visible_remote.has(guest_id):
			modern(visible_remote[guest_id], "remote visitor")
		var later := snapshot.duplicate(true)
		for player in later.players:
			if int(player.id) == guest_id:
				player.room = 8
		game.show_world(later)
		for frame in range(4): await process_frame
		visible_remote = view.get("remote_players")
		check(visible_remote is Dictionary and not visible_remote.has(guest_id), "remote actor removed on transition to another room")
	# Back at the real host data, then exercise the ordinary building routes.
	game.show_world(request("leave_flat"))
	await wait_exit(view)
	check(game.me.place == "porch" and int(game.me.room) == 7, "walking out retains lease in same building")
	game.show_world(request("enter_flat"))
	view = await ready_view(7)
	if view == null:
		quit(5)
		return
	modern(view.flat.actor, "re-entered apartment")
	game.show_world(request("estate:leave:7"))
	await wait_exit(view)
	game.show_world(request("estate:land:30"))
	game.show_world(request("estate:plot:30:" + Lots.rect(5, 5)))
	game.show_world(request("estate:visit:30"))
	view = await ready_view(30)
	if view == null:
		quit(6)
		return
	check(view.flat.plan.has("tiles") and int(game.me.id) == avatar_id, "private house uses saved floor plan and identity")
	modern(view.flat.actor, "private house")
	for preset in ["low", "medium", "high"]:
		game.graphics_settings.choose(preset)
		await process_frame
		modern(view.flat.actor, preset + " interior")
	game.show_world(request("estate:leave:30"))
	await wait_exit(view)
	game.show_world(request("estate:visit:30"))
	view = await ready_view(30)
	if view != null: modern(view.flat.actor, "re-entered private house")
	print("PASS interior characters 0.4.4.1" if faults == 0 else "FAILURES %d" % faults)
	quit(0 if faults == 0 else 1)
