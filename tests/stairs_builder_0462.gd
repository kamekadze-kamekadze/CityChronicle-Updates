extends SceneTree

const Lots = preload("res://lots.gd")
const Editor = preload("res://construction_editor_0461.gd")
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		print("FAIL ", label)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ui = Editor.new()
	root.add_child(ui)
	ui.configure(Lots.plan(Lots.rect(7, 8)), {}, 100000)
	ui.size = Vector2(970, 490)
	await process_frame
	await process_frame
	var outgoing: Array = []
	ui.requested.connect(func(mask: String, route: String): outgoing.append([mask, route]))
	check(ui.preview.visible and not ui.grid.visible, "3D placement shown directly")
	if not ui.has_method("place_anchor"):
		check(false, "one anchor selects a complete staircase")
		ui.queue_free()
		await process_frame
		quit(failures)
		return
	var preview = ui.preview
	var on_floor: Vector2 = preview.camera.unproject_position(Vector3(7.5, 0, 5.5))
	var tap_at: Vector2 = on_floor * preview.size / Vector2(preview.viewport.size)
	var hit := InputEventScreenTouch.new()
	hit.index = 3
	hit.pressed = true
	hit.position = tap_at
	preview._gui_input(hit)
	var release := InputEventScreenTouch.new()
	release.index = hit.index
	release.position = preview.get_global_transform_with_canvas() * tap_at
	preview._input(release)
	check(ui.route.size() == 5 and not ui.commit_button.disabled, "place by one touch on 3D plan")
	check(ui.preview.stair_cells.size() == 5, "preview reflects route")
	check(ui.preview.stair_overlay.multimesh.instance_count > 20, "three-dimensional steps, rails and markers")
	check(ui.mask.count("1") == 53, "clear three stair opening cells")
	var straight: String = ui.csv()
	ui.begin_move()
	check(ui.commit_button.disabled and "новое место" in ui.status.text, "cannot buy the previous position while selecting a new one")
	ui.confirm()
	check(not is_instance_valid(ui.confirm_dialog), "no stale confirmation while moving")
	ui.place_anchor(Vector2i(7, 5))
	ui.rotate_stair(1)
	check(ui.csv() != straight, "rotate draft without purchase")
	ui.rotate_stair(-1)
	check(ui.csv() == straight, "inverse rotation restores placement")
	ui.select_shape(true)
	check(ui.route.size() == 5 and ui.csv() != straight, "corner preset")
	var angled: String = ui.csv()
	ui.reverse_stair()
	check(ui.csv().get_slice(",", 0) == angled.get_slice(",", 4), "reverse keeps footprint and swaps landings")
	ui.reset_stair()
	check(ui.route.is_empty() and ui.preview.stair_cells.is_empty(), "cancel clears route and geometry")
	check(outgoing.is_empty() and ui.cash == 100000, "preview, rotation and cancellation do not spend")
	preview._gui_input(hit)
	var second_touch := InputEventScreenTouch.new()
	second_touch.index = 4
	second_touch.pressed = true
	second_touch.position = tap_at + Vector2(100, 0)
	preview._gui_input(second_touch)
	var move := InputEventScreenDrag.new()
	move.index = second_touch.index
	move.position = second_touch.position + Vector2(50, 10)
	var old_zoom: float = preview.distance
	preview._gui_input(move)
	preview._input(release)
	check(ui.route.is_empty() and preview.distance < old_zoom, "pinch works during placement without setting a stair")
	release.index = second_touch.index
	preview._input(release)
	ui.place_anchor(Vector2i(14, -4))
	check(ui.commit_button.disabled and "Недостаточно места" in ui.status.text, "red invalid placement explains bounds")
	ui.reset_stair()
	ui.select_shape(false)
	ui.place_anchor(Vector2i(7, 5))
	ui.confirm()
	var dialog: ConfirmationDialog
	for child in ui.get_children():
		if child is ConfirmationDialog: dialog = child
	check(dialog != null and outgoing.is_empty(), "only prompt after explicit action")
	if dialog != null: dialog.confirmed.emit()
	check(outgoing.size() == 1, "confirmed project emits once")
	ui.queue_free()
	await process_frame
	if failures == 0: print("PASS visual staircase draft, clearances, rotation, cancellation and confirmation")
	quit(failures)
