extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", description)

func run() -> void:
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
	var original: Dictionary = game.me.duplicate(true)
	for size in [Vector2i(640, 480), Vector2i(1170, 540)]:
		root.size = size
		game.wardrobe()
		await process_frame
		var dialog = game.ui.get_node_or_null("AppearanceEditor")
		check(dialog != null, "appearance editor opens in both layouts")
		if dialog == null: break
		var angle = dialog.find_child("PreviewAngle", true, false)
		var zoom = dialog.find_child("PreviewZoom", true, false)
		var viewport = dialog.find_child("AppearanceViewport", true, false)
		check(angle != null and zoom != null and viewport != null, "explicit rotation and zoom controls")
		if angle != null and zoom != null and viewport != null:
			var model = viewport.get_node("Model")
			angle.value = 120
			zoom.value = 1.2
			check(is_equal_approx(model.rotation_degrees.y, 120), "rotation applies to preview model")
			check(viewport.get_node("PreviewCamera").size < 2.4, "zoom adjusts only preview camera")
		check(game.me == original and game.queue.is_empty(), "preview does not commit changes")
		dialog.hide()
		await process_frame
		check(not is_instance_valid(dialog), "closing releases preview")
	print("PASS wardrobe 0.4.4" if failures == 0 else "FAILURES %d" % failures)
	quit(0 if failures == 0 else 1)
