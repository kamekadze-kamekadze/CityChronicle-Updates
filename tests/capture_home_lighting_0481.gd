extends SceneTree

var output: String
func _initialize():
	output = OS.get_environment("CC0481_LIGHT_CAPTURES")
	if output.is_empty() or DisplayServer.get_name() == "headless" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func shot(game, flat, minute: int, lamps: bool, dim: bool, id: String) -> bool:
	var snapshot: Dictionary = game.latest.duplicate(true)
	snapshot.minutes = minute
	snapshot.me["light"] = lamps
	snapshot.me["dim"] = dim
	game.show_world(snapshot)
	flat.refresh_room_state()
	for _i in range(12): await process_frame
	var frame := root.get_texture().get_image()
	if frame == null: return false
	var result := frame.save_png(output.path_join(id + ".png"))
	if result != OK: return false
	print("PASS rendered existing apartment ", id, " ", RenderingServer.get_video_adapter_name())
	return true

func run():
	DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var owner: String = host.owner
	host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":"test_cash_30"})
	game.show_world(host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":"estate:rent:1"}))
	host.world.players[owner]["layouts"] = {"1":{"lamp":[4.5,1.42,0]}}
	game.show_world(host.request({"key":owner}))
	for _i in range(5): await process_frame
	if not is_instance_valid(game.home_view) or not is_instance_valid(game.home_view.flat):
		quit(3)
		return
	var flat = game.home_view.flat
	game.set_process(false)
	game.graphics_settings.choose("medium")
	for scene in [[720,false,false,"day"],[0,false,false,"night"],[0,true,false,"lamp_on"],[0,true,true,"lamp_dim"]]:
		if not await shot(game, flat, scene[0], scene[1], scene[2], scene[3]):
			quit(4)
			return
	quit()
