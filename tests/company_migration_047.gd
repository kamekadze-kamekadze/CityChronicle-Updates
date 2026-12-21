extends SceneTree
const Host = preload("res://host.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

func ask(h: Host, action: String) -> Dictionary:
	return h.request({"key":OWNER,"seq":int(h.world.players[OWNER].seq)+1,"action":action,"company_0463":true},false)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Migrate-047": quit(2); return
	var h := Host.new()
	if not h.start(OWNER,false).is_empty(): print("FAIL world could not open"); quit(1); return
	if not h.world.has("npc_047"):
		h.request({"key":OWNER,"name":"Проверка","start":1000,"look":0},false)
		h.world.players[OWNER].cash = 20000.25
		h.world.players[OWNER].savings = 1800.5
		ask(h,"business3:buy:0")
		ask(h,"business3:transfer:personal_bank_to_account:1200")
		ask(h,"business3:transfer:account_to_cashbox:200")
		ask(h,"cafe")
		ask(h,"business3:stock")
		var old := ask(h,"business3:hire_npc:2")
		var c: Dictionary = old.company_0463.company
		h.world.boutique[8] = [582,1]
		h.world.fashion[8] = 1
		h.world.players[OWNER].friends = {"8":{"bond":10,"love":0,"memory":[],"times":{}}}
		if c.balance != 500 or c.cashbox != 200 or c.units != 1 or int(c.staffing.contract.id) != 2 or not h.save():
			print("FAIL old release fixture not ready"); quit(1); return
		print("PASS authentic 0.4.6.5 saved commercial rights, paid personal and company wallets, hire and resident wardrobe")
	else:
		var new: Dictionary = h.request({"key":OWNER,"company_0463":true,"npc_contacts_047":true},false)
		var c: Dictionary = new.company_0463.company
		var a: Dictionary = h.world.npc_047.agents["8"]
		if c.balance != 500 or c.cashbox != 200 or c.units != 1 or int(c.staffing.contract.id) != 2 or int(new.estate["41"].owner) != 1 or new.me.savings != 600.5 or new.me.cash != 6200.25:
			print("FAIL migrated property/wallet/contract"); quit(1); return
		if int(a.cash) != 582 or int(a.style[7]) != 1 or h.world.npc_047.agents.size() != 176 or new.npc_contacts_047.get("contacts",[]).is_empty():
			print("FAIL old resident cash/appearance or contact"); quit(1); return
		var funded := ask(h,"business3:transfer:account_to_personal_bank:25")
		if funded.company_0463.company.balance != 475 or funded.me.savings != 625.5:
			print("FAIL first post-migration transfer"); quit(1); return
		var next := Host.new()
		if not next.start(OWNER,false).is_empty() or int(next.world.npc_047.agents["8"].cash) != 582:
			print("FAIL resident persisted on restart"); quit(1); return
		print("PASS actual old-source migration retains resident 8, contract, stock, personal/company balances, wardrobe and contacts")
	quit()
