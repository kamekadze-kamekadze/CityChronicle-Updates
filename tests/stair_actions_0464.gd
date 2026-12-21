extends SceneTree
## Real control callbacks, draft isolation, and local render size/quality policy.
const Editor = preload("res://construction_editor_0461.gd")
const Lots = preload("res://lots.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL " + what)

func run() -> void:
	var ui = Editor.new()
	root.add_child(ui)
	ui.configure(Lots.plan(Lots.rect(7, 8)), {}, 100000)
	ui.size = Vector2(640, 540)
	await process_frame
	await process_frame
	var events: Array = []
	ui.back.connect(func(): events.append("back"))
	ui.requested.connect(func(mask: String, route: String): events.append([mask, route]))
	for button in [ui.rotate_left_button, ui.rotate_right_button, ui.stair_confirm_button, ui.stair_cancel_button]:
		check(button.is_visible_in_tree() and not ui.stair_panel.is_ancestor_of(button), "action visible outside catalog")
		check(not button.get_global_rect().intersects(ui.preview.get_global_rect()), "action does not obscure preview")
		check(button.size.y >= 48, "touch affordance")
	check(ui.rotate_left_button.icon != null and ui.rotate_right_button.icon != null, "direction icons installed")
	check(ui.stair_confirm_button.disabled, "unplaced staircase cannot be confirmed")
	ui.place_anchor(Vector2i(7, 5))
	var path: String = ui.csv()
	ui.rotate_right_button.pressed.emit()
	check(path != ui.csv(), "right rotation changes one quarter-turn")
	ui.rotate_left_button.pressed.emit()
	check(path == ui.csv(), "left rotation restores route")
	ui.stair_confirm_button.pressed.emit()
	check(is_instance_valid(ui.confirm_dialog) and events.is_empty(), "confirmation asks before sending a paid command")
	ui.confirm_dialog.canceled.emit()
	await process_frame
	ui.stair_cancel_button.pressed.emit()
	check(events == ["back"] and ui.cash == 100000, "cancel returns to building and never sends a paid command")
	check(ui.preview.stair_cells.is_empty() and ui.route.is_empty(), "cancel clears committed-overlays-free draft")
	ui.place_anchor(Vector2i(7, 5))
	ui.stair_confirm_button.pressed.emit()
	check(is_instance_valid(ui.confirm_dialog), "confirmation can be reopened")
	if is_instance_valid(ui.confirm_dialog):
		ui.confirm_dialog.confirmed.emit()
	check(events.size() == 2 and events[1] is Array and events[1][1] == path, "exactly one confirmed command keeps original route")
	var preview = ui.preview
	check(preview.viewport.msaa_3d == Viewport.MSAA_2X, "edge smoothing is local to preview")
	check(preview.surface.mouse_filter == Control.MOUSE_FILTER_IGNORE, "viewport image preserves placement touch handling")
	ui.queue_free()
	await process_frame
	if failures == 0:
		print("PASS pinned staircase controls, safe draft cancellation and local edge smoothing")
	quit(failures)
