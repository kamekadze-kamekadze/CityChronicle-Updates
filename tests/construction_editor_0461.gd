extends SceneTree

const Lots = preload("res://lots.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		print("FAIL ", label)

func run() -> void:
	if not ResourceLoader.exists("res://construction_editor_0461.gd"):
		print("FAIL no local upper-floor editor")
		quit(1)
		return
	var ui = load("res://construction_editor_0461.gd").new()
	root.add_child(ui)
	ui.configure(Lots.plan(Lots.rect(5, 6)), {}, 100000)
	var sent: Array = []
	ui.requested.connect(func(mask: String, route: String): sent.append([mask, route]))
	var first: int = Lots.index(6, 5)
	var second: int = Lots.index(6, 4)
	ui.step(first)
	ui.step(Lots.index(7, 4))
	check(ui.route.size() == 1, "reject disconnected stair tile")
	ui.step(second)
	ui.step(Lots.index(6, 3))
	ui.step(Lots.index(6, 2))
	ui.step(Lots.index(6, 1))
	check(ui.route.size() == 5, "five ordered stair cells")
	var plan: String = ui.mask
	ui.undo()
	check(ui.route.size() == 4, "undo restores route state")
	ui.redo()
	check(ui.route.size() == 5 and ui.mask == plan, "redo restores exact route and draft")
	ui.toggle(second)
	check(ui.mask == plan, "opening cannot be filled")
	check(sent.is_empty(), "editing and gestures never send a construction order")
	check(ui.commit_button != null and not ui.commit_button.disabled, "valid project can be confirmed")
	ui.cash = 0
	ui.repaint()
	check(ui.commit_button.disabled, "insufficient funds disables submit")
	ui.queue_free()
	await process_frame
	if failures == 0: print("PASS two-floor editor draft, undo, stair clearance, and balance")
	quit(failures)
