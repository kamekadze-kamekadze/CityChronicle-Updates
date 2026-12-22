extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var impl = load("res://graphics_pack_049.gd")
	if impl == null:
		print("FAIL pack verifier not implemented"); quit(1); return
	var path := "user://test_graphics_pack_049.pck"
	var test_data := "user://test_graphics_pack_049.txt"
	var f := FileAccess.open(test_data, FileAccess.WRITE)
	f.store_string("CityChronicle only"); f.close()
	var packer := PCKPacker.new()
	if packer.pck_start(path) != OK or packer.add_file("res://qa_pack_probe.txt", ProjectSettings.globalize_path(test_data)) != OK or packer.flush() != OK:
		print("FAIL test fixture"); quit(2); return
	var rf := FileAccess.open(path, FileAccess.READ)
	var size := rf.get_length()
	rf.close()
	var meta := {"name":"CityChronicle-0.4.9-Graphics.pck","size":size,"sha256":FileAccess.get_sha256(path)}
	var invalid := meta.duplicate()
	invalid.sha256 = "0".repeat(64)
	if not impl.valid_file(path, meta) or impl.valid_file(path, invalid):
		print("FAIL hash verification"); quit(1); return
	invalid = meta.duplicate()
	invalid.size += 1
	if impl.valid_file(path, invalid):
		print("FAIL length verification"); quit(1); return
	if impl.validate_descriptor({"name":"../evil.pck","size":size,"sha256":meta.sha256}):
		print("FAIL traversal"); quit(1); return
	if not ProjectSettings.load_resource_pack(path, false) or FileAccess.get_file_as_string("res://qa_pack_probe.txt") != "CityChronicle only":
		print("FAIL mount actual Godot pack"); quit(1); return
	print("PASS actual Godot pack, SHA-256, exact length and filename validation")
	quit()
