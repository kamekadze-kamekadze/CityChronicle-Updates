extends SceneTree
## Exercise actual game-frame dispatch, not test-driven AnimationPlayer.advance().
## Software/headless sample verifies skin bindings and pose updates, not Android FPS.
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var faults := 0
var game

func _initialize(): run.call_deferred()
func check(ok: bool, label: String):
	if not ok:
		faults += 1
		print("FAIL ", label)

func animator(actor: Node3D):
	return actor.get_node_or_null("CharacterVisual") if is_instance_valid(actor) else null

func skeleton_of(visual) -> Skeleton3D:
	if visual == null or not visual.has_modern_model(): return null
	var rigs: Array[Node] = visual.model.find_children("*", "Skeleton3D", true, false)
	return rigs[0] as Skeleton3D if not rigs.is_empty() else null

func mesh_follows(skeleton: Skeleton3D, visual) -> bool:
	if skeleton == null: return false
	for m in visual.model.find_children("*", "MeshInstance3D", true, false):
		var mesh := m as MeshInstance3D
		if mesh.skin and mesh.skin.get_bind_count() > 0 and mesh.get_node_or_null(mesh.skeleton) == skeleton:
			return true
	return false

func pick_street(anchor: Vector3, preferred: Array[Vector2]) -> Vector2i:
	for target in preferred:
		var cell: Vector2i = game.roads.nearest(target)
		if anchor.distance_to(game.roads.point(cell)) > 4.5 and not game.roads.route(anchor, cell).is_empty():
			return cell
	return Vector2i(32, 8)

func cycle(actor_of: Callable, finish: Vector3, is_moving: Callable, label: String, switch_graphics := false):
	var first_arm := Vector3.INF
	var first_foot := Vector3.INF
	var arm_swing := 0.0
	var foot_step := 0.0
	var shin_swing := 0.0
	var first_shin := Quaternion.IDENTITY
	var samples := 0
	var changed_phase_frames := 0
	var previous_cursor := -1.0
	var started := false
	var stopping := false
	var idle_returned := false
	var binding_ok := false
	var saw_run := false
	var switched := false
	var preserved := false
	for n in range(550):
		await process_frame
		var actor := actor_of.call() as Node3D
		var visual = animator(actor)
		var skeleton := skeleton_of(visual)
		if skeleton == null: continue
		if visual.clip == "stop" and started: stopping = true
		if visual.clip == "idle" and started and not is_moving.call():
			idle_returned = true
			break
		if visual.clip not in ["walk", "run"]: continue
		started = true
		saw_run = saw_run or visual.clip == "run"
		var foot_id := skeleton.find_bone("foot.L")
		var hand_id := skeleton.find_bone("hand.R")
		var shin_id := skeleton.find_bone("shin.L")
		if mini(foot_id, mini(hand_id, shin_id)) < 0: break
		var foot := skeleton.get_bone_global_pose(foot_id).origin
		var hand := skeleton.get_bone_global_pose(hand_id).origin
		var shin := skeleton.get_bone_pose_rotation(shin_id)
		var phase: float = visual.animation.current_animation_position
		var clip_length: float = visual.animation.current_animation_length
		if samples == 0:
			first_foot = foot
			first_arm = hand
			first_shin = shin
			binding_ok = mesh_follows(skeleton, visual)
		else:
			foot_step = maxf(foot_step, first_foot.distance_to(foot))
			arm_swing = maxf(arm_swing, first_arm.distance_to(hand))
			shin_swing = maxf(shin_swing, first_shin.angle_to(shin))
			if absf(phase - previous_cursor) > 0.002: changed_phase_frames += 1
		previous_cursor = phase
		samples += 1
		if switch_graphics and not switched and samples > 7 and phase > clip_length * 0.38 and phase < clip_length * 0.64:
			var before := phase / clip_length
			var player_id: int = visual.animation.get_instance_id()
			var path_before: Vector3 = actor.position
			game.graphics_settings.choose("low")
			visual.refresh_now()
			switched = true
			check(actor.position == path_before, label + " preset change does not move player")
			for j in range(2): await process_frame
			var next_visual = animator(actor_of.call())
			var next_length: float = next_visual.animation.current_animation_length if next_visual.animation else 0.0
			var after: float = next_visual.animation.current_animation_position / next_length if next_length > 0.0 else 0.0
			preserved = next_visual.has_modern_model() and next_visual.animation.get_instance_id() != player_id and after >= before - 0.12 and after < before + 0.35
			binding_ok = binding_ok and mesh_follows(skeleton_of(next_visual), next_visual)
			print("LOCOMOTION_SWAP ", label, " ", before, " -> ", after)
	var last_actor := actor_of.call() as Node3D
	print("LOCOMOTION ", label, " samples=", samples, " phase_updates=", changed_phase_frames, " foot_m=", foot_step,
		" hand_m=", arm_swing, " shin_rad=", shin_swing, " stop=", stopping, " idle=", idle_returned, " run=", saw_run)
	check(started and samples >= 12 and changed_phase_frames >= 9, label + " renders sequential advancing gait")
	check(binding_ok, label + " visible mesh is skinned to sampled skeleton")
	check(foot_step > 0.08 and arm_swing > 0.04 and shin_swing > 0.08, label + " foot, shin and hand move through distinct transforms")
	check(stopping and idle_returned and not is_moving.call(), label + " settles walk through stop to idle")
	check(last_actor != null and last_actor.position.distance_to(finish) < 0.09, label + " reaches original path destination")
	if switch_graphics: check(switched and preserved, label + " retains gait phase across switched model")
	return saw_run

func check_phone(actor_of: Callable, label: String):
	for n in range(25): await process_frame
	var initial = animator(actor_of.call())
	var rig := skeleton_of(initial)
	if rig == null:
		check(false, label + " has skeleton before phone")
		return
	var hand := rig.find_bone("hand.L")
	if hand < 0:
		check(false, label + " phone hand exists")
		return
	var hand_before := rig.get_bone_global_pose(hand).origin
	game.open_mobile()
	for n in range(22): await process_frame
	var actor := actor_of.call() as Node3D
	var visual = animator(actor)
	var phone_rig := skeleton_of(visual)
	check(is_instance_valid(game.mobile) and game.mobile.visible and actor.get_meta("character_action", "") == "phone", label + " applies phone pose only while open")
	check(phone_rig != null and visual.active_pose == "domestic" and phone_rig.get_bone_global_pose(hand).origin.distance_to(hand_before) > 0.08,
		label + " phone gesture moves visible hand")
	if is_instance_valid(game.mobile):
		game.mobile.hide()
	for n in range(30): await process_frame
	actor = actor_of.call() as Node3D
	visual = animator(actor)
	check(actor.get_meta("character_action", "") != "phone" and visual.active_pose.is_empty() and visual.clip == "idle", label + " returns to idle after phone closes")

func gait_fixture(goal: Vector2i) -> String:
	return "go:%d:%d" % [goal.x, goal.y]

func run():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Locomotion-0442" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.tutorial = false
	game.capital.select(2)
	game.open_world(false)
	for n in range(25): await process_frame
	if game.me.is_empty():
		quit(3)
		return
	game.graphics_settings.choose("high")
	var id := int(game.me.id)
	var host = game.host_server
	var key: String = host.owner
	var style: Array = game.me.style.duplicate(true)
	var actor_of := func(): return game.people.get(id)
	var street := actor_of.call() as Node3D
	var vertical_walk := false
	for n in range(8):
		street.position.y += 0.045
		await process_frame
		vertical_walk = vertical_walk or animator(street).clip in ["walk", "run"]
	check(not vertical_walk, "stationary actor height adjustments do not start walking")
	street.position.y = game.roads.floor_y(street.position.z, street.position.x)
	var first := pick_street(street.position, [Vector2(9, 3), Vector2(-10, 3), Vector2(0, 10)])
	game.command(gait_fixture(first))
	await cycle(actor_of, game.roads.point(first), func(): return game.moving() or not game.queue.is_empty(), "street", true)
	var second := pick_street(street.position, [Vector2(-9, 3), Vector2(10, 3), Vector2(0, 10)])
	game.sprint = true
	game.command(gait_fixture(second))
	var ran: bool = await cycle(actor_of, game.roads.point(second), func(): return game.moving() or not game.queue.is_empty(), "sprint")
	check(ran, "actual sprint selects calibrated run rather than walk")
	game.sprint = false
	await check_phone(actor_of, "street")
	var join: Dictionary = host.request({"key": GUEST, "name": "Тест гость", "start": game.latest.prices.start[0], "look": 2}, true)
	if join.has("error"):
		check(false, "host accepts a distinct player")
	else:
		var guest_id := int(join.me.id)
		game.show_world(host.request({"key": key}))
		var guest_of := func(): return game.people.get(guest_id)
		var guest := guest_of.call() as Node3D
		var guest_cell := pick_street(guest.position, [Vector2(5, 8), Vector2(12, 2), Vector2(-10, 4)])
		var guest_reply: Dictionary = host.request({"key": GUEST, "seq": int(join.me.seq) + 1, "action": gait_fixture(guest_cell)}, true)
		check(not guest_reply.has("error"), "host processes guest route")
		game.show_world(host.request({"key": key}))
		await cycle(guest_of, game.roads.point(guest_cell), func(): return not guest.get_meta("path", []).is_empty(), "guest avatar via real host snapshots")
	game.show_world(host.request({"key": key, "seq": int(game.me.seq) + 1, "action": "test_cash_30"}))
	game.show_world(host.request({"key": key, "seq": int(game.me.seq) + 1, "action": "estate:rent:7"}))
	for n in range(10): await process_frame
	if not is_instance_valid(game.home_view):
		check(false, "apartment is live")
	else:
		var flat = game.home_view.flat
		var local_start := Vector2(flat.actor.position.x, flat.actor.position.z)
		var destination: Vector2 = local_start
		for cell in flat.nav.region.size.x * flat.nav.region.size.y:
			var pos: Vector2i = flat.nav.region.position + Vector2i(cell % flat.nav.region.size.x, cell / flat.nav.region.size.x)
			var candidate := Vector2(pos) / 4.0
			if candidate.distance_to(local_start) < 3.7: continue
			if flat.route(candidate):
				destination = candidate
				break
		check(destination != local_start, "apartment click resolves walk path")
		if destination != local_start:
			await cycle(func(): return flat.actor, Vector3(destination.x, 0.1, destination.y), func(): return not flat.path.is_empty(), "apartment")
		await check_phone(func(): return flat.actor, "apartment")
	check(game.me.style == style and int(game.me.id) == id, "animations do not rewrite saved appearance or player id")
	print("PASS locomotion 0.4.4.2" if faults == 0 else "FAILURES %d" % faults)
	quit(0 if faults == 0 else 1)
