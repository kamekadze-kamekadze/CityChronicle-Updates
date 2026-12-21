extends SceneTree
var failures := 0
func _initialize():
	run.call_deferred()
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		print("FAIL ", label)
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc-048") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	var profile = game.graphics_settings
	for name in ["minimum", "low", "medium", "high", "ultra"]:
		profile.choose(name)
		check(profile.mode == name, "profile exists: " + name)
	for name in ["low", "medium", "high"]:
		profile.choose(name)
		var copy = load("res://graphics_settings.gd").new()
		copy.read()
		check(copy.mode == name and copy.values == profile.values, "old name and persistence: " + name)
	var gcfg := ConfigFile.new()
	gcfg.set_value("graphics", "mode", "custom")
	gcfg.set_value("graphics", "fps", 30)
	gcfg.set_value("graphics", "scale", 70)
	gcfg.set_value("graphics", "shadows", 0)
	gcfg.save("user://graphics.cfg")
	var legacy = load("res://graphics_settings.gd").new()
	legacy.read()
	check(legacy.mode == "custom" and legacy.values.scale == 70 and legacy.values.shadows == 0 and legacy.values.textures == 1, "0.4.7.2 custom cfg retains previous values; new fields default")
	var appearance = load("res://character_appearance.gd")
	check(appearance.level("minimum", 1.0) == appearance.level("low", 1.0), "minimum stays within low NPC detail")
	check(appearance.level("ultra", 12.0) == appearance.level("high", 12.0), "ultra keeps high NPC detail")
	var before := {}
	for minute in [0, 360, 720, 1080, 1440]:
		game.district.update(game, minute, "")
		var sun: DirectionalLight3D = game.get_node("Sun")
		before[minute] = [sun.light_energy, sun.rotation_degrees]
	check(before[720][0] > 0.4 and before[0][0] == 0.0, "night and noon sun energy")
	check(absf(before[0][1].x - before[1440][1].x) < 0.01, "midnight orientation wraps")
	var lighting := load("res://visual_lighting_048.gd") if ResourceLoader.exists("res://visual_lighting_048.gd") else null
	check(lighting != null, "reusable visual lighting model")
	if lighting != null:
		var noon: Dictionary = lighting.sample(720, 0)
		var cloud: Dictionary = lighting.sample(720, 2)
		check(cloud.direct < noon.direct, "overcast softens sunlight")
		check(noon.azimuth == lighting.sample(2160, 0).azimuth, "solar cycle is independent of calendar day")
		check(absf(lighting.sample(719, 0).ambient.r - noon.ambient.r) < 0.015, "continuous daylight model")
	var library := load("res://surface_library_048.gd") if ResourceLoader.exists("res://surface_library_048.gd") else null
	check(library != null, "shared material library")
	if library != null:
		var wood = library.surface("wood", Color("a58562"))
		check(wood == library.surface("wood", Color("a58562")) and wood.roughness > library.surface("metal", Color.WHITE).roughness, "reuse and material channels")
	var scale = load("res://render_scale_048.gd").new()
	scale.configure(0.7, 30, 0.55)
	for _i in range(100): scale.observe(0.045)
	check(scale.scale < 0.7 and scale.scale >= 0.55, "sustained slow window reduces 3D resolution")
	var lowered: float = scale.scale
	scale.observe(2.0)
	check(scale.scale == lowered, "lifecycle stalls do not adjust dynamic resolution")
	for _i in range(240): scale.observe(1.0 / 30.0)
	check(scale.scale > lowered and scale.scale <= 0.7, "recovery respects ceiling")
	check(not FileAccess.file_exists("user://quarter.json"), "graphics profiles do not create a world save")
	print("PASS graphics 0.4.8" if failures == 0 else "FAIL %s graphics checks" % failures)
	quit(0 if failures == 0 else 1)
