extends SceneTree
## Smoke test through the actual solo entry point, command queue and marker.
var faults := 0

func _initialize(): call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		faults += 1
		print("FAIL ", label)

func run():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-044" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	await process_frame
	if not game.running or game.me.is_empty():
		quit(3)
		return
	game.graphics_settings.choose("high")
	var actor: Node3D = game.people[game.me.id]
	var spawn := actor.position
	var rig := actor.get_node("CharacterVisual")
	rig.refresh_now()
	check(rig.has_modern_model(), "world creates the rigged host")
	var cell: Vector2i = game.roads.nearest(Vector2(1.0, 2.0))
	var target: Vector3 = game.roads.point(cell)
	if spawn.distance_to(target) < 2:
		cell = game.roads.nearest(Vector2(4.0, 2.0))
		target = game.roads.point(cell)
	game.command("go:%d:%d" % [cell.x, cell.y])
	var saw_marker := false
	var saw_walk := false
	var changed_style := false
	for frame in range(210):
		await process_frame
		actor = game.people[game.me.id]
		rig = actor.get_node("CharacterVisual")
		saw_marker = saw_marker or game.marker.visible
		saw_walk = saw_walk or rig.clip == "walk"
		if not changed_style and saw_walk and actor.get_meta("path", []).size() > 0:
			var before := actor.position
			var path_count: int = actor.get_meta("path").size()
			var state: Dictionary = game.latest.duplicate(true)
			for player in state.players:
				if player.id != game.me.id: continue
				player.style = game.Life.safe_style(player.style)
				player.style[1] = (player.style[1] + 1) % 3
			game.show_world(state)
			var new_actor: Node3D = game.people[game.me.id]
			check(new_actor != actor and new_actor.position.is_equal_approx(before), "replacing visuals preserves in-flight position")
			check(new_actor.get_meta("path").size() == path_count and game.marker.visible, "style refresh preserves path and movement marker")
			changed_style = true
		if saw_walk and not game.moving() and game.queue.is_empty(): break
	check(saw_marker and saw_walk and changed_style, "walking animates and shows the real marker")
	check(actor.position.distance_to(target) < 0.05 and not game.marker.visible, "movement reaches original goal and clears marker")
	print("PASS character world motion/marker/visual refresh 0.4.4" if faults == 0 else "FAILURES %d" % faults)
	quit(0 if faults == 0 else 1)
