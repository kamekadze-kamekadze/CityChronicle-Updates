extends SceneTree

func command(api, actor: Dictionary, company: Dictionary, action: String, world: Dictionary, minute: int = 500) -> String:
	return api.apply(actor, company, action.split(":"), minute, world)

func check(condition: bool, label: String) -> void:
	if not condition:
		printerr("FAIL ", label)
		quit(1)
		assert(condition, label)

func _initialize() -> void:
	if not ResourceLoader.exists("res://workforce_0463.gd"):
		printerr("FAIL workforce is absent")
		quit(1)
		return
	var api = load("res://workforce_0463.gd")
	var company: Dictionary = {"staffing":api.initial()}
	var other: Dictionary = {"staffing":api.initial()}
	var owner := {"id":1,"name":"Аня","business_045":{"company":company,"commercial_unit":41}}
	var guest := {"id":2,"name":"Юрий"}
	var owner2 := {"id":3,"name":"Ира","business_045":{"company":other,"commercial_unit":41}}
	var world := {"players":{"owner":owner,"guest":guest,"third":owner2},"estate":{"41":{"owner":1}}}
	var roster: Array = api.candidates()
	check(roster.size() >= 3 and roster.size() <= 6, "candidate count")
	check(roster[0].wage < roster.back().wage and roster[0].skills != roster.back().skills, "distinct qualified wage tiers")
	check(api.valid(company.staffing), "initial staffing schema")
	command(api, owner, company, "business3:hire_npc:1", world)
	check(company.staffing.contract.get("kind") == "npc", "hire NPC")
	command(api, owner2, other, "business3:hire_npc:1", world)
	check(other.staffing.contract.is_empty(), "NPC cannot be assigned to another company")
	check(api.on_shift(company.staffing.contract, 510) and not api.on_shift(company.staffing.contract, 5 * 1440 + 510), "working day and weekend")
	var contract: Dictionary = company.staffing.contract
	var first_xp: int = int(contract.xp)
	api.record_work(contract, 16, 1, int(contract.wage))
	check(contract.xp > first_xp and contract.paid == contract.wage and contract.payment_history.size() == 1, "staff learning and wage history")
	command(api, guest, company, "business3:fire", world)
	check(not company.staffing.contract.is_empty(), "cannot manage other business")
	command(api, owner, company, "business3:fire", world)
	check(company.staffing.former.size() == 1 and company.staffing.former[0].paid == contract.wage, "former staff payments retained")
	world.estate["41"].owner = 3
	command(api, owner2, other, "business3:hire_npc:1", world)
	check(other.staffing.contract.get("xp", 0) == contract.xp, "NPC experience follows employee")
	command(api, owner2, other, "business3:fire", world)
	world.estate["41"].owner = 1
	command(api, owner, company, "business3:offer:2:250", world)
	var visible: Dictionary = api.view(world, 2, 500)
	check(visible.offers.size() == 1 and api.view(world, 3, 500).offers.is_empty(), "private offer projection")
	var offer: Dictionary = visible.offers[0]
	command(api, owner2, other, "business3:accept:1:%d" % offer.id, world)
	check(company.staffing.contract.is_empty(), "cannot accept another player's offer")
	command(api, guest, {}, "business3:reject:1:%d" % offer.id, world)
	check(company.staffing.contract.is_empty() and company.staffing.offers.is_empty(), "reject invitation")
	command(api, owner, company, "business3:offer:2:250", world)
	var fresh: Dictionary = api.view(world, 2, 500).offers[0]
	command(api, guest, {}, "business3:accept:1:%d" % offer.id, world)
	check(company.staffing.contract.is_empty(), "stale offer not accepted")
	command(api, guest, {}, "business3:accept:1:%d" % fresh.id, world)
	check(company.staffing.contract.get("id") == 2 and company.staffing.contract.kind == "player", "guest accepted")
	command(api, owner2, other, "business3:offer:2:250", world)
	check(other.staffing.offers.is_empty(), "exclusive player contract")
	command(api, owner, company, "business3:staff_schedule:480:600:127", world)
	check(company.staffing.contract.end == 1080, "cannot change player schedule without consent")
	command(api, owner, company, "business3:fire", world)
	command(api, owner, company, "business3:vacancy:1", world)
	check(api.view(world, 2, 500).vacancies.size() == 1, "vacancy published")
	command(api, guest, {}, "business3:apply:1", world)
	command(api, owner, company, "business3:accept_applicant:2", world)
	check(company.staffing.contract.is_empty() and api.view(world, 2, 500).offers.size() == 1, "applicant must confirm exact offered terms")
	var result: Dictionary = api.view(world, 2, 500).offers[0]
	command(api, guest, {}, "business3:accept:1:%d" % result.id, world)
	check(api.valid(company.staffing), "saved contract schema")
	check(api.view(world, 2, 500).get("employment", []).size() == 1, "worker sees active employer")
	world.estate["41"].owner = 3
	command(api, guest, {}, "business3:resign:1", world)
	check(company.staffing.contract.is_empty(), "employee can resign after operation right ends")
	command(api, owner2, other, "business3:hire_npc:1", world)
	world.estate["41"].owner = 1
	command(api, owner, company, "business3:hire_npc:1", world)
	check(other.staffing.contract.is_empty() and company.staffing.contract.get("id") == 1, "displaced NPC can rejoin labour market without two active employers")
	print("PASS workforce: qualified candidates, schedules, consistent consent, private projection, and exclusive contracts")
	quit(0)
