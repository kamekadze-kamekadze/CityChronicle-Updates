extends SceneTree

const Host = preload("res://host.gd")
const Updates = preload("res://updates.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

func request(h: Host, action: String) -> Dictionary:
	return h.request({"key":OWNER,"seq":int(h.world.players[OWNER].seq)+1,"action":action,"company_0463":true},false)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Migrate-0464":
		quit(2)
		return
	var h := Host.new()
	if not h.start(OWNER,false).is_empty():
		print("FAIL saved world cannot be read")
		quit(1)
		return
	if Updates.CODE == 65:
		h.request({"key":OWNER,"name":"Прежний мир","start":1000,"look":0},false)
		h.world.players[OWNER].cash = 20000.25
		h.world.players[OWNER].savings = 1300.5
		request(h,"business3:buy:0")
		request(h,"business3:fund:1200")
		request(h,"cafe")
		request(h,"business3:stock")
		var res := request(h,"business3:hire_npc:2")
		var c: Dictionary = res.company_0463.company
		if c.balance != 700 or c.units != 1 or int(c.staffing.contract.id) != 2 or c.has("cashbox"):
			print("FAIL source fixture ",res.me.msg)
			quit(1)
			return
		print("PASS 0.4.6.3 created funded active company, stock, player and signed-in staff")
	elif Updates.CODE == 66:
		var view: Dictionary = h.request({"key":OWNER,"company_0463":true},false)
		var c: Dictionary = view.company_0463.company
		if c.balance != 700 or c.cashbox != 0 or view.me.cash != 5000.25 or view.me.savings != 1300.5 or c.units != 1 or int(c.staffing.contract.id) != 2:
			print("FAIL prior-world identities, funds, stock or contract changed")
			quit(1)
			return
		var previous_rows: int = c.history.size()
		var changed := request(h,"business3:transfer:account_to_cashbox:150")
		var fresh: Dictionary = changed.company_0463.company
		if fresh.balance != 550 or fresh.cashbox != 150 or fresh.account_id != c.account_id or fresh.history.size() != previous_rows+1 or int(changed.estate["41"].owner) != 1:
			print("FAIL actual migrated wallet transfer or estate invariant: ", changed.me.msg, " company ", fresh.balance, " + ", fresh.cashbox, " account ", fresh.account_id, " history ",fresh.history.size()," vs ",c.history.size()," owner ",changed.estate["41"].owner)
			quit(1)
			return
		print("PASS actual 0.4.6.3 world preserves balances, license, stock, contract, history and converts funds once")
	else:
		quit(2)
		return
	quit(0)
