extends SceneTree
func _initialize():
	var path := "res://diagnostics/graphics_diagnostic.gd"
	if not ResourceLoader.exists(path):
		printerr("FAIL missing isolated harness");quit(1);return
	var harness = load(path).new()
	var order0: Array = harness.factor_order(0)
	var order1: Array = harness.factor_order(1)
	order1.reverse()
	if order0 != order1 or order0.size()<12 or harness.camera_pose(0.0)!=harness.camera_pose(1.0):
		printerr("FAIL balanced order / closed path");quit(1);return
	print("PASS graphics diagnostic deterministic schedule and route")
	harness.free();quit()
