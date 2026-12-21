extends SceneTree
## Actual Godot frames, no mock metrics. Run in a new XDG_DATA_HOME with a real
## graphics backend. Output is developer visual evidence, not Android data.

var output := ""
var count := 0

func _initialize():
	output = OS.get_environment("CC484_CAPTURE")
	if not output.is_absolute_path() or DisplayServer.get_name() == "headless" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func run():
	DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var telemetry := root.get_node_or_null("PerformanceMonitor")
	if not is_instance_valid(telemetry) or not is_instance_valid(telemetry.get("_panel")):
		printerr("FAIL capture: global panel missing")
		quit(2)
		return
	var panel = telemetry.get("_panel")
	panel.set_mode("compact")
	if not await capture("01-menu-compact",12):
		quit(3)
		return
	telemetry.open_settings()
	if not await capture("02-settings",5):
		quit(3)
		return
	panel.close_settings()
	current_scene.tutorial = false
	current_scene.open_world(false)
	panel.set_mode("expanded")
	if not await capture("03-city-expanded",28):
		quit(3)
		return
	panel.set_mode("hidden")
	if not await capture("04-city-hidden",4):
		quit(3)
		return
	print("PASS ",count," rendered telemetry UI captures")
	quit()

func capture(label: String, frames: int) -> bool:
	for _i in frames:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(output.path_join(label + ".png")) != OK:
		printerr("FAIL capture ", label)
		return false
	count += 1
	print("PASS capture ", label)
	return true
