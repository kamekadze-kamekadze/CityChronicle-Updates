extends SceneTree
## Run with isolated user data and actual exported bridge resources, using
## a loopback HTTP fixture for deterministic interruption/retry checks.
class TestPack extends "res://graphics_pack_049.gd":
	var test_url := ""
	func pack_url() -> String:
		return test_url

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_environment("XDG_DATA_HOME").contains("cc049-pack-download"):
		quit(2); return
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(2); return
	var pack := TestPack.new()
	var label := Label.new()
	root.add_child(label)
	root.add_child(pack)
	pack.test_url = args[0]
	if await pack.ensure_ready(label) or FileAccess.file_exists(pack.PATH) or FileAccess.file_exists(pack.PART):
		print("FAIL invalid download not rejected and cleaned"); quit(1); return
	pack.test_url = args[1]
	if not await pack.ensure_ready(label):
		print("FAIL valid download after retry: ",pack.last_error);quit(3);return
	if not FileAccess.file_exists(pack.PATH) or FileAccess.file_exists(pack.PART):
		print("FAIL validated pack was not committed");quit(4);return
	print("PASS rejected corrupt download, verified and atomically mounted full graphics package on retry")
	quit()
