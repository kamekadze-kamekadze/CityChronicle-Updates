extends SceneTree
const Host = preload("res://host.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
var errors := 0

func demand(ok: bool, why: String):
	if not ok:
		errors += 1
		print("FAIL ",why)

func command(h: Host, action: String) -> Dictionary:
	return h.request({"key":OWNER,"seq":int(h.world.players[OWNER].seq)+1,"action":action,"company_0463":true})

func advance(h: Host, from: int, to: int):
	for minute in range(from,to+1,5):
		h.world.seconds = (minute-480.0)/0.8
		h.living_city_step(minute)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-NPCHireHost047" or FileAccess.file_exists(Host.PATH):
		quit(2); return
	var h := Host.new()
	if not h.start(OWNER,false).is_empty(): quit(2); return
	h.request({"key":OWNER,"name":"Владелец","look":0,"start":1000})
	h.world.players[OWNER].cash = 20000
	command(h,"business3:buy:0")
	command(h,"business3:vacancy:1")
	advance(h,485,530)
	var staff: Dictionary = h.world.players[OWNER].business_045.company.staffing
	var apps: Dictionary = staff.get("resident_applicants",{})
	demand(not apps.is_empty() and staff.contract.is_empty(),"real displaced café residents seek posted vacancy, not auto-hired")
	if apps.is_empty(): quit(1); return
	var token := str(apps.keys()[0])
	var resident := str(int(token)-1000)
	var before := int(h.world.npc_047.agents[resident].cash)
	# Isolate the employer's payroll from actual grocery purchases en route.
	h.prices = h.prices.duplicate()
	h.prices["bread"] = 99999
	h.prices["groceries"] = 99999
	command(h,"business3:offer_resident:%s:%d" % [token,int(apps[token].minute)])
	demand(staff.contract.is_empty(),"offer itself does not create contract")
	advance(h,535,660)
	demand(staff.contract.get("kind") == "resident" and int(staff.contract.get("id",0)) == int(token),"actual opted-in contract")
	var a: Dictionary = h.world.npc_047.agents[resident]
	demand(a.get("employment_owner") == 1 and a.work == "cafe" and a.phase == "active" and a.task == "work" and a.place == "cafe","contract holder walks to real shift")
	demand(bool(a.is_inside) and a.cash == before and int(staff.contract.get("xp",0)) == 0,"no duplicate model, synthetic salary or XP before service")
	var initial_xp := int(a.get("cafe_xp",0))
	command(h,"business3:fire")
	advance(h,665,675)
	demand(not a.has("employment_owner") and a.work == "" and int(a.get("cafe_xp",0)) == initial_xp,"dismissal clears assignment without false XP")
	demand(h.save(),"actual state save validates")
	if errors == 0: print("PASS full host public-work displacement, real player vacancy, independent consent/presence, dismissal")
	quit(errors)
