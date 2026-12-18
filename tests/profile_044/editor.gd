extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-044-Render" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.nickname.text = "Алексей"
	game.capital.select(2)
	game.graphics_settings.choose("low")
	game.open_world(false)
	for i in range(4): await RenderingServer.frame_post_draw
	if not game.running or game.me.is_empty():
		quit(3)
		return
	root.get_texture().get_image().save_png("user://hud_portrait.png")
	game.wardrobe()
	for i in range(6): await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://wardrobe.png")
	quit()
