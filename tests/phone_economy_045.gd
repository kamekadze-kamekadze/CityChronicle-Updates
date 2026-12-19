extends SceneTree
var errors := 0
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Economy-Phone-045" or FileAccess.file_exists("user://quarter.json"):
		quit(2)
		return
	run.call_deferred()
func check(ok, label):
	if not ok:
		errors += 1
		print("FAIL ", label)
func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var g = current_scene
	g.tutorial = false
	g.open_world(false)
	g.open_mobile()
	var phone = g.mobile
	phone.career_screen("")
	check(phone.page == "Вакансии", "career screen opens")
	phone.career_screen("barista")
	check(phone.page == "Бариста", "real job opens")
	phone.bank()
	phone.bank_products()
	phone.bank_amount("deposit_open", "Открыть вклад", 100, 5000)
	check(phone.page == "Открыть вклад", "explicit amount screen")
	phone.bank_send("deposit_open", ":100")
	phone.bank_send("deposit_open", ":100")
	check(g.queue.count("finance:deposit_open:100") == 1, "double tap commits one intent")
	phone.business_screen()
	check(phone.page == "Кофейная стойка", "pilot cafe route displayed")
	if errors == 0: print("PASS economy phone 0.4.5")
	quit(errors)
