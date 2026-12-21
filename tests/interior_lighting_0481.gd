extends SceneTree

var errors := 0
func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		errors += 1
		print("FAIL ", label)

func visible_builtin(flat) -> int:
	var count := 0
	for lamp in flat.built_in_lights: count += int(lamp[0].visible)
	return count

func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc-048") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var owner: String = host.owner
	var player: Dictionary = host.world.players[owner]
	host.request({"key":owner,"seq":int(player.seq) + 1,"action":"test_cash_30"})
	game.show_world(host.request({"key":owner,"seq":int(player.seq)+1,"action":"estate:rent:1"}))
	player = host.world.players[owner]
	player["layouts"] = {"1":{"lamp":[3.4,0.85,0],"lamp@2":[4.2,0.85,0]}}
	game.show_world(host.request({"key":owner}))
	for _i in range(4): await process_frame
	var apartment = game.home_view
	if not is_instance_valid(apartment) or not is_instance_valid(apartment.flat):
		quit(3)
		return
	var flat = apartment.flat
	var camera := flat.camera.get_instance_id() as int
	var viewport := flat.view.get_instance_id() as int
	var rig := flat.models.get("lamp") as Node3D
	if not is_instance_valid(rig):
		quit(3)
		return
	var rig_id := rig.get_instance_id()
	var geometry_state: Array = apartment.geometry_inputs()
	game.latest.minutes = 720
	flat.refresh_room_state()
	var sun := flat.sun.light_energy as float
	var ambient := flat.camera.environment.ambient_light_energy as float
	game.latest.minutes = 0
	flat.refresh_room_state()
	check(flat.sun.light_energy < sun * 0.25, "night removes strong window light")
	check(flat.camera.environment.ambient_light_energy < ambient * 0.60, "night fill fades visibly")
	var off_ambient := flat.camera.environment.ambient_light_energy as float
	game.me.light = true
	flat.refresh_room_state()
	var light = flat.models["lamp"].get_node_or_null("TaskLight") as OmniLight3D
	var styled = flat.models["lamp@2"].get_node_or_null("TaskLight") as OmniLight3D
	check(light != null and styled != null, "base and styled floor lamps use actual local lights")
	if light != null and styled != null:
		var energy: float = light.light_energy
		check(light.visible and styled.visible and energy > 0.5, "on changes real light rather than only shade")
		check(light.position.y < 1.5 and light.position.y > 1.1, "emitter is below opaque shade")
		game.me.dim = true
		flat.refresh_room_state()
		check(light.visible and light.light_energy < energy * 0.5, "dim changes real light energy")
		game.me.light = false
		flat.refresh_room_state()
		check(not light.visible and not styled.visible, "off extinguishes real light")
	check(flat.models["lamp"].get_instance_id() == rig_id, "light changes preserve floor lamp mesh")
	check(is_equal_approx(flat.camera.environment.ambient_light_energy, off_ambient), "off restores midnight ambient")
	game.show_world(host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":"home_light"}))
	apartment._process(0.0)
	check(apartment.geometry_inputs() == geometry_state, "wall lights do not invalidate geometry")
	check(visible_builtin(flat) == 2, "wall control enables two actual sconces")
	game.show_world(host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":"home_light"}))
	apartment._process(0.0)
	check(visible_builtin(flat) == 4, "wall control adds two actual ceiling lights")
	game.show_world(host.request({"key":owner,"seq":int(host.world.players[owner].seq)+1,"action":"home_light"}))
	apartment._process(0.0)
	check(visible_builtin(flat) == 0, "wall control switches off all built-in emitters")
	check(flat.camera.get_instance_id() == camera and flat.view.get_instance_id() == viewport, "camera and viewport continuous")
	game.graphics_settings.choose("high")
	var world_sun := game.get_node("Sun") as DirectionalLight3D
	var high_distance := world_sun.directional_shadow_max_distance
	var high_msaa := game.get_viewport().msaa_3d
	game.graphics_settings.choose("ultra")
	check(world_sun.directional_shadow_max_distance > high_distance and game.get_viewport().msaa_3d > high_msaa, "Ultra extends actual shadow range and 3D antialiasing over High")
	if errors == 0: print("PASS lighting 0.4.8.1: window cycle, floor lamps normal/dim/off, persistent scene")
	quit(0 if errors == 0 else 1)
