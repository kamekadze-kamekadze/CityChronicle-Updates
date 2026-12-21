extends SceneTree
const Host = preload("res://host.gd")
const Updates = preload("res://updates.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

func ask(h: Host, command: String) -> Dictionary:
	return h.request({"key":OWNER,"seq":int(h.world.players[OWNER].seq)+1,"action":command,"company_0463":true},false)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Migrate-0465": quit(2); return
	var h := Host.new()
	if not h.start(OWNER,false).is_empty(): print("FAIL cannot read fixture"); quit(1); return
	if Updates.CODE == 66:
		h.request({"key":OWNER,"name":"Проверка","start":1000,"look":0},false)
		h.world.players[OWNER].cash = 20000.25
		h.world.players[OWNER].savings = 1000.5
		ask(h,"business3:buy:0")
		ask(h,"business3:transfer:personal_bank_to_account:600")
		var before := ask(h,"business3:transfer:account_to_cashbox:120")
		if before.company_0463.company.cashbox != 120 or before.company_0463.company.balance != 480 or before.me.savings != 400.5:
			print("FAIL fixture"); quit(1); return
		print("PASS 0.4.6.4 created a real funded business, separate cashbox and personal bank")
	elif Updates.CODE == 67:
		var before: Dictionary = h.request({"key":OWNER,"company_0463":true},false)
		if before.company_0463.company.cashbox != 120 or before.company_0463.company.balance != 480 or before.me.savings != 400.5 or before.me.cash != 6200.25 or int(before.estate["41"].owner) != 1:
			print("FAIL preserved rights or funds"); quit(1); return
		var cmd := "business3:transfer:account_to_personal_bank:100"
		var after := ask(h,cmd)
		if after.company_0463.company.balance != 380 or after.company_0463.company.cashbox != 120 or after.me.savings != 500.5 or after.get("company_transfer_0465",{}).get("state") != "success":
			print("FAIL first post-migration payout"); quit(1); return
		print("PASS actual older world retained rights, cashbox and balances; payout persisted once")
	else: quit(2); return
	quit(0)
