extends SceneTree
var faults := 0
func _initialize():
	call_deferred("run")
func check(ok: bool, label: String):
	if not ok:
		faults += 1
		print("FAIL ", label)
func finger(game, index, point, down):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	game._input(event)
func run():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-UI-043" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var g = current_scene
	check(g.pages.has("interface") and g.pages.has("about"), "interface and info screens")
	if faults:
		quit(1)
		return
	for dimensions in [Vector2i(640, 480), Vector2i(960, 540), Vector2i(1080, 540), Vector2i(1170, 540), Vector2i(1200, 540)]:
		root.size = dimensions
		await process_frame
		g.position_hud()
		var box = g.menu_frame.get_rect()
		var effective_size := root.get_visible_rect().size
		check(absf(effective_size.aspect() - Vector2(dimensions).aspect()) < 0.005, "actual viewport aspect")
		check(box.end.x <= effective_size.x and box.end.y <= effective_size.y and box.position.x >= 0, "scrolling menu stays on viewport")
	g.screen("interface")
	g.setting(true, "reduced_motion")
	g.setting(120, "text_scale")
	var config := ConfigFile.new()
	check(config.load("user://local.cfg") == OK and config.get_value("ui", "reduced_motion", false), "local option saved")
	check(config.get_value("ui", "text_scale", 0) == 120, "text size stored locally")
	g.back()
	check(g.page == "options", "back from interface")
	g.tutorial = false
	g.capital.select(2)
	g.open_world(false)
	await process_frame
	check(g.running and not g.me.is_empty() and not g.menu_frame.visible, "world opens, menu leaves input tree")
	if g.me.is_empty():
		quit(3)
		return
	check(g.action_btn.text == "Действия" and not g.action_btn.tooltip_text.is_empty(), "action label stays readable by separating location")
	var press_at = g.tools_bar.position + Vector2(20, 20)
	finger(g, 1, press_at, true)
	finger(g, 2, Vector2(470, 250), true)
	check(g.touch_points.size() <= 1 and not g.gesture, "HUD finger cannot initiate world pinch")
	finger(g, 2, Vector2(470, 250), false)
	finger(g, 1, press_at, false)
	check(g.has_method("update_character_details"), "card can safely read optional older guest fields")
	if g.has_method("update_character_details"):
		var malformed = g.me.duplicate(true)
		malformed.household = ["unexpected"]
		malformed.age = "unknown"
		g.update_character_details(malformed)
		check(g.character_details.text.begins_with("24 лет"), "malformed optional fields do not break HUD")
	g.host_server.save()
	g.refresh_save_buttons()
	check(g.play_btn.text == "Продолжить игру" and g.solo_btn.text == "Продолжить", "continue labels reflect loaded or restored world")
	var original = g.me.duplicate(true)
	g.activity_feed.push("Сеть", "Нет ответа хозяина", 1)
	g.activity_feed.push("Сеть", "Нет ответа хозяина", 100)
	check(g.activity_feed.entries.back().count == 2, "repeat network notice consolidated")
	check(g.me == original, "history does not alter player")
	g.open_mobile()
	await process_frame
	if not is_instance_valid(g.mobile):
		check(false, "phone opens")
	else:
		finger(g, 1, Vector2(500, 200), true)
		finger(g, 2, Vector2(535, 240), true)
		check(g.touch_points.is_empty() and not g.gesture, "modal blocks world touch")
		g.mobile.hide()
	await process_frame
	g.extra.show()
	g.talk_to(-1)
	await process_frame
	check(is_instance_valid(g.conversation) and not g.extra.visible, "dialog hides other panels")
	g.back()
	await process_frame
	check(g.extra.visible, "dialog Back restores prior HUD")
	print("PASS modern UI 0.4.3" if faults == 0 else "FAILURES %d" % faults)
	quit(0 if faults == 0 else 1)
