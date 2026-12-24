extends SceneTree
## Structural boot of the extracted, *signed* APK. Not hardware acceptance.
func _initialize() -> void: run.call_deferred()

func run() -> void:
	var scene_path := str(ProjectSettings.get_setting("application/run/main_scene"))
	var ident = JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json"))
	if not OS.has_feature("city_050_district_lab") or scene_path != "res://new_city_050/district.tscn" or not ident is Dictionary or ident.get("source_commit") != OS.get_environment("CITY050_EXPECTED_COMMIT"):
		printerr("Packed export identity or feature mismatch"); quit(2); return
	if str(ProjectSettings.get_setting("application/config/custom_user_dir_name")) != "CityChronicleDistrict050Lab" or root.get_node_or_null("PerformanceMonitor") == null:
		printerr("Incorrect isolation or telemetry autoload"); quit(3); return
	if change_scene_to_file(scene_path) != OK:
		printerr("Entry failed to instantiate"); quit(4); return
	for i in 24: await process_frame
	if not is_instance_valid(current_scene) or current_scene.scene_file_path != scene_path or current_scene.get_child_count() < 2:
		printerr("Entry did not boot a live district"); quit(5); return
	print("PASS packed district source, feature, autoload and entry tree")
	quit()
