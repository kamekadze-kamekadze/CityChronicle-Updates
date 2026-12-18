extends SceneTree
var game

func _initialize():
	run.call_deferred()

func snap(label):
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png("user://" + label + ".png") != OK:
		push_error("Screenshot failed: " + label)

func animators(actor):
	var count = 0
	for player in actor.find_children("*", "AnimationPlayer", true, false):
		if player.is_playing(): count += 1
	return count

func measure(label, actor):
	var times: Array[float] = []
	var draws = 0.0
	var start = Time.get_ticks_usec()
	var last = start
	var memory = OS.get_static_memory_usage()
	var peak = 0
	var actor_peak = 0
	while Time.get_ticks_usec() - start < 4000000:
		await RenderingServer.frame_post_draw
		var now = Time.get_ticks_usec()
		times.append((now-last)/1000.0)
		last = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		memory = maxi(memory, OS.get_static_memory_usage())
		peak = maxi(peak, animators(game))
		actor_peak = maxi(actor_peak, animators(actor))
	times.sort()
	var visual = actor.get_node_or_null("CharacterVisual")
	print("PROFILE ", JSON.stringify({"scene": label, "fps_wall": times.size() * 1000000.0 / (last-start),
		"frames": times.size(), "p95_ms": times[ceili(times.size()*0.95)-1],
		"draw_calls": draws/times.size(), "peak_godot_static_bytes": memory,
		"active_rig_animators": peak, "actor_active_rig_animators": actor_peak,
		"mesh_nodes": game.find_children("*", "MeshInstance3D", true, false).size(),
		"scene_nodes": get_node_count(), "modern": visual != null and visual.has_modern_model()}))

func action(flat, name):
	if not flat.perform(0, name):
		print("ACTION ", JSON.stringify({"name": name, "started": false}))
		return false
	var seen = false
	var peak = 0
	var deadline = Time.get_ticks_msec() + 18000
	while flat.doing != "" and Time.get_ticks_msec() < deadline:
		await RenderingServer.frame_post_draw
		peak = maxi(peak, animators(flat.actor))
		if not seen and flat.path.is_empty() and flat.timer > 0.1:
			seen = true
			await snap("action_" + name)
	var done = flat.doing == ""
	print("ACTION ", JSON.stringify({"name": name, "started": true, "pose_captured": seen, "completed": done, "actor_active_animators": peak}))
	return seen and done

func run():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-0441-Render" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.capital.select(2)
	game.nickname.text = "QA 0.4.4.1"
	game.tutorial = false
	game.open_world(false)
	if not game.running or game.me.is_empty():
		quit(3)
		return
	game.camera.size = 8.0
	for i in range(4): await RenderingServer.frame_post_draw
	await measure("street", game.people[game.me.id])
	await snap("street")
	var result = game.host_server.request({"key": game.host_server.owner, "seq": 1, "action": "estate:rent:1"})
	if result.get("me", {}).get("room", 0) != 1:
		quit(4)
		return
	game.show_world(result)
	for i in range(6): await RenderingServer.frame_post_draw
	if not is_instance_valid(game.home_view):
		quit(5)
		return
	var flat = game.home_view.flat
	await measure("apartment", flat.actor)
	await snap("apartment")
	var entry: Vector3 = flat.actor.position
	var rest = await action(flat, "rest")
	# Give each action the same pre-action starting position in both revisions.
	flat.actor.position = entry
	flat.actor.rotation = Vector3.ZERO
	var mop = await action(flat, "mop")
	quit(0 if rest and mop else 6)
