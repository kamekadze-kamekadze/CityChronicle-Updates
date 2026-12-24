extends SceneTree
## Structural boot of the extracted, *signed* APK. Not hardware acceptance.
func _initialize() -> void: run.call_deferred()

func run() -> void:
	var scene_path := str(ProjectSettings.get_setting("application/run/main_scene"))
	var ident = JSON.parse_string(FileAccess.get_file_as_string("res://build_identity.json"))
	if not OS.has_feature("city_050_district_refine") or scene_path != "res://new_city_050/district.tscn" or not ident is Dictionary or ident.get("source_commit") != OS.get_environment("CITY050_EXPECTED_COMMIT"):
		printerr("Packed export identity or feature mismatch"); quit(2); return
	if str(ProjectSettings.get_setting("application/config/custom_user_dir_name")) != "CityChronicleDistrict050Refine" or root.get_node_or_null("PerformanceMonitor") == null:
		printerr("Incorrect isolation or telemetry autoload"); quit(3); return
	var required:Array[String] = [
		"res://new_city_050/assets/apartment_far.glb","res://new_city_050/assets/cafe_far.glb",
		"res://benchmark/architecture483_assets/cafe.glb","res://benchmark/architecture483_assets/apartment.glb",
		"res://assets/city_original_049/residential_4.glb","res://new_city_050/assets/valley_pine.glb",
		"res://assets/city_original_049/characters/prepared_hair_0496.res","res://assets/city_original_049/characters/male_young/arianna_483.glb",
		"res://assets/city_original_049/characters/male_young/motion.res","res://assets/characters/arianna_483_motion.res",
		"res://benchmark/character483_assets/arianna_483.glb",
	]
	for family in ["stone","oak","brick","plaster","boucle"]:
		var folder := "res://benchmark/architecture482_assets/" if family=="boucle" else "res://benchmark/architecture_assets/"
		var size := 1024 if family in ["plaster","boucle"] else 2048
		required.append(folder+"%s_base_%d.jpg"%[family,size])
		required.append(folder+"%s_normal.png"%family)
		required.append(folder+"%s_rough.jpg"%family)
	for path in required:
		if not ResourceLoader.exists(path):
			printerr("Missing packed dynamic asset: ",path); quit(6);return
	if change_scene_to_file(scene_path) != OK:
		printerr("Entry failed to instantiate"); quit(4); return
	for i in 24: await process_frame
	var expected:="combined"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--district-variant="):expected=arg.trim_prefix("--district-variant=")
	if not is_instance_valid(current_scene) or current_scene.get("variant")!=expected or current_scene.scene_file_path != scene_path or not current_scene.get("ready_for_play") or int(current_scene.district_stats().get("population",{}).get("logical",-1)) != 100:
		printerr("Entry did not boot a live district"); quit(5); return
	print("PASS packed district source, feature, autoload, dynamic assets, 100 logical residents and entry tree; variant=",expected)
	quit()
