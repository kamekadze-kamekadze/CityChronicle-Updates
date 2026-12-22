extends SceneTree
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(2); return
	var output := args[0]
	var job = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not job is Dictionary or job.is_empty(): quit(3); return
	var packer := PCKPacker.new()
	if packer.pck_start(output) != OK: quit(4); return
	for path in job:
		if packer.add_file(path, job[path]) != OK:
			printerr("Failed to pack ", path); quit(5); return
	var err := packer.flush()
	print("PCK assets=", job.size(), " status=", err)
	quit(0 if err == OK else 6)
