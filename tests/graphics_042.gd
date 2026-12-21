extends SceneTree
var errors := 0
func _initialize():
	call_deferred("run")

func check(ok, label):
	if not ok:
		errors += 1
		print("FAIL ", label)

func run():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var g = current_scene
	check(g.pages.has("graphics"), "graphics page")
	if not g.pages.has("graphics"):
		quit(1)
		return
	var settings = g.graphics_settings
	var cell = g.roads.nearest(Vector2.ZERO)
	var route = g.roads.grid.get_id_path(cell, g.roads.nearest(Vector2(10, 6)))
	check(g.pages.graphics.get_child_count() == 0, "graphics options not allocated before opening")
	g.screen("graphics")
	var menu = g.pages.graphics.get_child(0)
	check(menu.is_visible_in_tree(), "menu entry")
	menu.preset.item_selected.emit(menu.MODES.find("low"))
	check(settings.mode == "low", "menu changes settings")
	check(g.get_viewport().scaling_3d_scale < 0.8 and not g.get_node("Sun").shadow_enabled, "low live")
	check(g.distant_decor[0].visibility_range_end > 0, "low distant decor")
	check(g.roads.grid.get_id_path(cell, g.roads.nearest(Vector2(10, 6))) == route and route.size() > 1, "graphics do not change navigation")
	g.back()
	check(g.page == "options", "graphics back navigation")
	settings.choose("high")
	check(g.get_node("Sun").shadow_enabled and g.distant_decor[0].visibility_range_end == 0, "high live")
	settings.set_custom("fps", 30)
	check(Engine.max_fps == 30 and settings.mode == "custom", "custom limit")
	var other = load("res://graphics_settings.gd").new()
	other.read()
	check(other.mode == "custom" and other.values.fps == 30, "restart config read")
	check(not FileAccess.file_exists("user://quarter.json"), "settings do not alter world")
	var file = FileAccess.open("user://graphics.cfg", FileAccess.WRITE)
	file.store_string("a bad config")
	file.close()
	other.read()
	check(other.mode == "medium", "corrupt config fallback")
	var bad := ConfigFile.new()
	bad.set_value("graphics", "mode", "custom")
	bad.set_value("graphics", "fps", "30")
	bad.set_value("graphics", "msaa", -230)
	bad.save("user://graphics.cfg")
	other.read()
	check(other.values.fps == 60 and other.values.msaa == 0, "out of range values validated")
	settings.choose("medium")
	check(Engine.max_fps == 60, "reset default")
	g.tutorial = false
	g.capital.select(2)
	g.open_world(false)
	check(g.running, "open isolated world")
	var crowd = g.boulevard.crowd
	var world_before = g.host_server.world.duplicate(true)
	var focus := Vector3(0, 0, 4)
	settings.choose("high")
	crowd.refresh = 0.0
	crowd.pose_delay = 0.0
	crowd.tick(g, 0.0, focus)
	var crossings: Array = crowd.crossing.duplicate()
	var count_high: int = crowd.visible_ids.size()
	check(count_high > 0, "fixture has populated crowd")
	settings.choose("low")
	crowd.refresh = 0.0
	crowd.pose_delay = 0.0
	crowd.tick(g, 0.0, focus)
	check(crowd.crossing == crossings, "traffic sees same crossing positions")
	check(crowd.visible_ids.size() <= count_high and count_high > 0, "limit applies only to distant model budget")
	check(g.host_server.world == world_before, "preset does not write host simulation")
	print("PASS graphics 0.4.2" if errors == 0 else "FAIL graphics: %s" % errors)
	quit(0 if errors == 0 else 1)
