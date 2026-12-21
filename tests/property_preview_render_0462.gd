extends SceneTree

const Estate = preload("res://estate.gd")
const Host = preload("res://host.gd")
const Editor = preload("res://construction_editor_0461.gd")
const Lots = preload("res://lots.gd")
const PROFILE := "CityChronicle-QA-Property-Preview-0462"

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	run.call_deferred()

func button(parent: Node, title: String) -> Button:
	for child in parent.find_children("*", "Button", true, false):
		if child.text == title and child.is_visible_in_tree():
			return child
	return null

func signature(estate: Window) -> Array:
	var views := estate.find_children("*", "SubViewport", true, false)
	var cameras := estate.find_children("*", "Camera3D", true, false)
	if views.size() != 1 or cameras.size() != 1:
		return []
	var viewport := views[0] as SubViewport
	var camera := cameras[0] as Camera3D
	if viewport.get_camera_3d() != camera:
		return []
	var shell := viewport.find_child("FootprintShell", true, false) as Node3D
	if not is_instance_valid(shell) or not shell.is_visible_in_tree():
		return []
	return [viewport.get_instance_id(), viewport.get_texture().get_instance_id(),
		camera.get_instance_id(), shell.get_instance_id()]

func press(estate: Window, titles: Array) -> bool:
	for title in titles:
		var found := button(estate, title)
		if is_instance_valid(found):
			found.pressed.emit()
			return true
	return false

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
	var revision: int = int(buy.estate["30"].get("construction_revision", 0))
	var built: Dictionary = commit.call("estate:plot_checked:30:%d:%s" % [revision, Lots.rect(8, 6)])
	game.show_world(built)
	var estate = Estate.new()
	estate.launch(game, 30)
	await process_frame
	var stable := signature(estate)
	var funds: float = game.me.cash
	var memory_before := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	if stable.size() != 4:
		print("FAIL starting property has one current camera, one viewport, a visible shell and a texture")
		quit(1)
		return
	# Use the real button callbacks instead of invoking the render helper.
	for i in range(100):
		if not press(estate, ["Двор и крыша", "‹ К дому", "К дому", "Назад к дому"]):
			print("FAIL actual yard/home button missing at cycle ", i)
			quit(1)
			return
		await process_frame
		if signature(estate) != stable:
			print("FAIL yard toggle replaced preview context at cycle ", i)
			quit(1)
			return
	if not press(estate, ["Двор и крыша"]):
		print("FAIL cannot enter yard again")
		quit(1)
		return
	for i in range(100):
		var camera := instance_from_id(stable[2]) as Camera3D
		var previous := camera.transform
		if not press(estate, ["Ракурс"]):
			print("FAIL actual angle button missing at cycle ", i)
			quit(1)
			return
		await process_frame
		if not is_instance_valid(camera) or signature(estate) != stable or camera.transform == previous:
			print("FAIL angle replacement or no camera motion at cycle ", i)
			quit(1)
			return
	var nodes_before := estate.find_children("*", "", true, false).size()
	for i in range(100):
		if not press(estate, ["‹ К дому", "К дому", "Назад к дому"]) or not press(estate, ["Двор и крыша"]) or not press(estate, ["Ракурс"]):
			print("FAIL missing combined controls at cycle ", i)
			quit(1)
			return
		await process_frame
		if signature(estate) != stable or game.me.cash != funds or not game.queue.is_empty():
			print("FAIL combined cycle replaced preview context or changed money at cycle ", i)
			quit(1)
			return
	await process_frame
	var nodes_after := estate.find_children("*", "", true, false).size()
	var memory_after := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	if nodes_after != nodes_before:
		print("FAIL view switches retained new scene nodes: ", nodes_before, " -> ", nodes_after)
		quit(1)
		return
	if not press(estate, ["‹ К дому", "К дому", "Назад к дому"]) or not press(estate, ["Второй этаж"]):
		print("FAIL cannot reach staircase editor from the tested property")
		quit(1)
		return
	var editor: Control
	for child in estate.body.get_children():
		if child.get_script() == Editor: editor = child
	game.latest.minutes += 1440
	estate._process(0.0)
	await process_frame
	if not is_instance_valid(editor) or editor.get_parent() != estate.body:
		print("FAIL market refresh discards the open staircase draft")
		quit(1)
		return
	var fixed := button(estate, "Отменить установку")
	if fixed == null or not estate.staircase_footer.is_ancestor_of(fixed) or estate.property_scroll.is_ancestor_of(fixed):
		print("FAIL staircase actions are not pinned outside the full property scroll")
		quit(1)
		return
	for _cycle in 3:
		editor.place_anchor(Vector2i(7, 5))
		fixed.pressed.emit()
		await process_frame
		if estate.staircase_footer.get_child_count() != 0 or estate.upper_editing or game.me.cash != funds or not game.queue.is_empty():
			print("FAIL cancel leaked a toolbar, sent payment or failed to return to construction")
			quit(1)
			return
		estate.upper_editor()
		editor = estate.body.get_child(0)
		fixed = button(estate, "Отменить установку")
	print("METRIC headless estate nodes ", nodes_before, " -> ", nodes_after, "; static memory (bytes) ", memory_before, " -> ", memory_after)
	print("PASS property preview: 100 yard toggles, 100 angles, 100 combined runs; stable viewport, texture, camera and shell")
	quit()
