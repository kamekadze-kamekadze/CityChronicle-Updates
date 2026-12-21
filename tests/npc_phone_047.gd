extends SceneTree

const PROFILE = "CityChronicle-QA-NPCPhone047"
var errors = 0

func check(pass_: bool, label: String):
	if pass_: return
	errors += 1
	print("FAIL ",label)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists("user://quarter.json"): quit(2); return
	run.call_deferred()

func matching(node: Node,value: String) -> bool:
	if (node is Label or node is Button) and node.text.contains(value): return true
	for child in node.get_children():
		if matching(child,value): return true
	return false

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.tutorial = false
	game.open_world(false)
	game.set_process(false)
	game.me.tx = 0
	game.me.tz = 8
	game.me.place = "square"
	game.latest.npc_047 = {"8":["square","Гуляет","square",1.0,[0,2],false,false],"9":["square","В доме","square",1.0,[0,2],false,true]}
	game.latest.npc_profiles_047 = {"8":{"name":"Катя Орлова","job":"Кондитер","cash":99999,"traits":{"social":71}}}
	game.latest.npc_contacts_047 = {"contacts":[{"id":8,"name":"Катя Орлова","job":"Кондитер","familiarity":40,"relationship":"Друг","last":480}]}
	game.open_mobile()
	var phone = game.mobile
	phone.set_process(false)
	phone.contacts()
	check(matching(phone.body,"Катя Орлова") and matching(phone.body,"День 1, 08:00"),"Contacts uses authoritative relationship")
	phone.npc_phone.search = "неизвестно"
	phone.npc_phone.open_contacts()
	check(matching(phone.body,"Нет контактов") and not matching(phone.body,"Катя Орлова"),"search filters")
	phone.npc_phone.search = "кондитер"
	phone.npc_phone.filter = 3
	phone.npc_phone.open_contacts()
	check(matching(phone.body,"Катя Орлова"),"profession filter")
	phone.profile(8)
	check(matching(phone.body,"Гуляет") and matching(phone.body,"Поздороваться") and not matching(phone.body,"99999"),"observed state and actionable relationship without private balance")
	phone.profile(9)
	check(matching(phone.body,"Сейчас не в поле зрения") and not matching(phone.body,"Познакомиться"),"hidden resident not disclosed")
	phone.profile(8)
	phone.npc_social(8,"hello")
	check(game.queue.has("npc47:8:hello"),"uses host action")
	game.cancel_action(0)
	phone._process(0.0)
	check(phone.social_seq == -1 and matching(phone.body,"Действие отменено"),"cancelled NPC command unblocks interaction")
	phone.npc_social(8,"info")
	check(game.queue.has("npc47:8:info"),"next interaction can be sent")
	if errors == 0: print("PASS NPC Contacts search, profile, privacy and host command")
	quit(errors)
