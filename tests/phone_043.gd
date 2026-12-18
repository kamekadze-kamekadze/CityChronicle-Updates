extends SceneTree
var errors := 0
func _initialize():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()

func check(ok, detail):
	if not ok:
		errors += 1
		print("FAIL ", detail)

func finger(index, pressed, where, canceled = false):
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = where
	e.canceled = canceled
	return e

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var g = current_scene
	g.tutorial = false
	g.open_world(false)
	check(not g.me.is_empty(), "isolated world")
	if g.me.is_empty():
		quit(1)
		return
	g.me = g.me.duplicate(true)
	var fixture := {"id": "0", "other": {"name": "Александра Константинопольская", "age": 31, "look": 1}, "activity": "Обживает дом", "stage": 3, "partner_active": false, "children": [], "love": 70, "fund": 500, "due": 0, "memory": [], "upset": false}
	g.me.household = fixture
	g.open_mobile()
	await process_frame
	g.me = g.me.duplicate(true)
	g.me.household = fixture
	var phone = g.mobile
	var shell = phone.shell
	check(phone.has_method("fit_phone"), "adaptive logical phone sizing")
	if not phone.has_method("fit_phone"):
		quit(1)
		return
	phone.fit_phone(Vector2i(640, 360))
	check(phone.size.y <= 360 and phone.content_scale_size == Vector2i(304, 602), "fits a short window without changing design coordinates")
	check(shell.mode == "home" and not phone.body.visible, "opens at app launcher")
	shell.drawer()
	shell.search.text = "семья"
	shell.search.text_changed.emit(shell.search.text)
	check(shell.grid.get_child_count() == 1, "named family app search")
	shell.grid.get_child(0).pressed.emit()
	check(phone.page == "Семья", "actual family app callback")
	check(phone.body.find_child("FamilyMembers", true, false) != null, "family cards bounded by scroll")
	phone.house(3)
	phone.house(8)
	shell.back()
	check(phone.page == "Дети", "back retains family hierarchy")
	shell.back()
	check(phone.page == "Семья", "back from children")
	shell.back()
	check(shell.mode == "home", "back from family reaches launcher")
	shell._input(finger(4, true, Vector2(150, 410)))
	shell._input(finger(8, true, Vector2(150, 400)))
	shell._input(finger(8, false, Vector2(150, 130)))
	check(shell.mode == "home", "second finger release cannot trigger swipe")
	shell._input(finger(4, false, Vector2(150, 120)))
	check(shell.mode == "drawer", "original finger opens apps")
	shell.back()
	shell._input(finger(1, true, Vector2(150, 380)))
	shell._input(finger(1, false, Vector2(150, 105), true))
	check(shell.mode == "home", "cancelled swipe stays on launcher")
	shell.show_shade()
	shell.back()
	check(not shell.shade.visible and shell.mode == "home", "back dismisses notification panel first")
	shell.launch(7)
	check(phone.page == "Мебель", "actual furniture callback")
	phone.decor_detail("Гостиная", false, "sofa", 0)
	check(phone.page == "Покупка", "furniture details shown")
	shell.back()
	check(phone.page == "Мебель", "back preserves furniture category")
	shell.launch(6)
	phone.product(phone.Supply.GOODS.keys()[0])
	check(not phone.product_id.is_empty(), "shop product opened")
	shell.back()
	check(phone.page == "Строймагазин" and phone.product_id.is_empty(), "back returns to original shop")
	shell.launch(2)
	check(phone.page == "Банк", "actual bank callback")
	shell.back()
	shell.back()
	await process_frame
	await process_frame
	check(not is_instance_valid(phone), "phone released after closing")
	g.open_mobile()
	var bank = g.mobile
	bank.bank()
	var queued: int = g.queue.size()
	bank.send("mobile:deposit")
	bank.send("mobile:deposit")
	check(g.queue.size() == queued + 1 and g.queue.back() == "mobile:deposit", "double callback on closed bank queues one operation")
	await process_frame
	print("PASS phone 0.4.3" if errors == 0 else "FAIL phone: %s" % errors)
	quit(0 if errors == 0 else 1)
