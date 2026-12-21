extends SceneTree
const Estate = preload("res://estate.gd")
const Lots = preload("res://lots.gd")

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Facade-0462" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, reason: String) -> bool:
	if not ok:
		print("FAIL ", reason)
		quit(1)
	return ok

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
	var purchase: Dictionary = commit.call("estate:land:30")
	commit.call("estate:plot_checked:30:%d:%s" % [int(purchase.estate["30"].construction_revision), Lots.rect(4, 5)])
	var painted: Dictionary = commit.call("estate:facade_brick:30")
	game.show_world(painted)
	if not check(painted.estate["30"].get("extras", {}).has("facade_brick"), "fixture construction and original facade"): return
	var estate = Estate.new()
	estate.launch(game, 30)
	await process_frame
	var before := estate.find_children("*", "SubViewport", true, false)
	if not check(before.size() == 1, "lot starts with a single viewport"): return
	estate.garden_page(true)
	await process_frame
	var after := estate.find_children("*", "SubViewport", true, false)
	if not check(after.size() == 1 and after[0] == before[0], "yard action discarded its viewport"): return
	if not check("house_preview" in estate and "property_scroll" in estate, "preview and catalog are not independently pinned"): return
	var preview = estate.get("house_preview")
	var scroll = estate.get("property_scroll")
	if not check(not scroll.is_ancestor_of(preview), "preview is inside catalog scroll"): return
	var camera_id: int = preview.camera.get_instance_id()
	var house_id: int = preview.house.get_instance_id()
	var shell: Node = preview.house.get_node("FootprintShell")
	var shell_id := shell.get_instance_id()
	var wall := shell.get_children().filter(func(node): return node.has_meta("facade_wall"))[0] as MultiMeshInstance3D
	var wall_mesh := wall.multimesh
	var previous_material := wall.material_override
	estate.rotate_plot()
	var camera_pose: Transform3D = preview.camera.transform
	var cash: float = game.me.cash
	var seq: int = game.me.seq
	var scroll_bar: VScrollBar = scroll.get_v_scroll_bar()
	scroll.scroll_vertical = int(scroll_bar.max_value / 2)
	var scroll_at: int = scroll.scroll_vertical
	if not check(scroll_at > 0, "fixture did not actually scroll the material list"): return
	var wood: Button = estate.finish_cards["facade_wood"]
	wood.pressed.emit()
	if not check(preview.camera.get_instance_id() == camera_id and preview.camera.transform == camera_pose and scroll.scroll_vertical == scroll_at, "material choice reset camera or catalog"): return
	if not check(preview.house.get_instance_id() == house_id and shell.get_instance_id() == shell_id and shell.get_meta("facade_style") == "facade_wood", "facade did not change in the existing 3D mesh"): return
	if not check(wall.multimesh == wall_mesh and wall.material_override != previous_material and wall.material_override.albedo_texture != null, "existing geometry retained but actual material was not changed"): return
	estate.compare()
	if not check(shell.get_meta("facade_style") == "facade_brick" and wall.material_override == previous_material, "compare does not show prior facade"): return
	estate.compare()
	if not check(shell.get_meta("facade_style") == "facade_wood", "compare does not restore the draft"): return
	estate.cancel_sample()
	if not check(shell.get_meta("facade_style") == "facade_brick" and scroll.scroll_vertical == scroll_at, "cancel did not restore saved facade in place"): return
	estate.inspect_part("roof_shed")
	var new_shell: Node = preview.house.get_node("FootprintShell")
	if not check(new_shell.get_meta("roof_style") == "roof_shed" and new_shell.get_instance_id() == shell_id and preview.house.get_instance_id() == house_id and preview.viewport == before[0] and preview.camera.transform == camera_pose, "roof preview did not replace only its geometry"): return
	if not check(host.world.estate["30"].extras == {"facade_brick": true} and float(host.world.players[owner].cash) == cash and int(host.world.players[owner].seq) == seq, "preview modified authoritative extras, wallet, or command sequence"): return
	estate.apply_button.pressed.emit()
	var dialogs := estate.find_children("*", "ConfirmationDialog", false, false)
	if not check(dialogs.size() == 1 and game.queue.is_empty() and int(host.world.players[owner].seq) == seq, "apply skipped explicit confirmation"): return
	dialogs[0].confirmed.emit()
	if not check(game.queue.size() == 1 and game.queue[0] == "estate:roof_shed:30", "confirmed draft did not submit the existing host purchase exactly once"): return
	var applied: Dictionary = commit.call(game.queue.pop_front())
	game.show_world(applied)
	estate._process(0.0)
	if not check(applied.estate["30"].extras.has("roof_shed") and float(applied.me.cash) == cash - Estate.Market.PRICES.roof_shed and estate.awaiting == -1, "confirmed draft did not persist and charge the authoritative price"): return
	print("PASS pinned facade and roof preview, catalog scroll, camera, zero-deduction compare/cancel and confirmed host purchase")
	quit()
