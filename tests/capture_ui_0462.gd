extends SceneTree
## Manual evidence helper: normal Compatibility renderer, never the headless driver.
const Estate = preload("res://estate.gd")
const Host = preload("res://host.gd")
const Lots = preload("res://lots.gd")
const Editor = preload("res://construction_editor_0461.gd")
var destination := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless" or ProjectSettings.get_setting(
		"application/config/name") != "CityChronicle-QA-Visual-0462" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	destination = args[0]
	run.call_deferred()

func capture(tag: String) -> bool:
	for _i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(destination.path_join(tag + ".png")) == OK

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	var host = game.host_server
	var owner: String = host.owner
	var commit := func(action: String) -> Dictionary:
		return host.request({"key": owner, "seq": int(host.world.players[owner].seq) + 1, "action": action})
	commit.call("test_cash_30")
	var buy: Dictionary = commit.call("estate:land:30")
	var rev: int = int(buy.estate["30"].get("construction_revision", 0))
	game.show_world(commit.call("estate:plot_checked:30:%d:%s" % [rev, Lots.rect(8, 6)]))
	var estate = Estate.new()
	estate.launch(game, 30)
	await process_frame
	estate.upper_editor()
	var editor: Control
	for child in estate.body.get_children():
		if child.get_script() == Editor: editor = child
	if not is_instance_valid(editor):
		quit(3)
		return
	var new_build := editor.has_method("place_anchor")
	if new_build: editor.call("place_anchor", Vector2i(7, 5))
	if not await capture("stairs_after" if new_build else "stairs_before"):
		quit(4)
		return
	estate.refresh()
	estate.garden_page(true)
	estate.inspect_part("facade_wood")
	if not await capture("facade_after" if new_build else "facade_before"):
		quit(5)
		return
	estate.open_commercial()
	if not await capture("market_after" if new_build else "market_before"):
		quit(6)
		return
	print("PASS captured real Compatibility-rendered game UI")
	quit()
