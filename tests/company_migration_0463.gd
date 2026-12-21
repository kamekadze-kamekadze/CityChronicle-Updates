extends SceneTree
const Host = preload("res://host.gd")
const Up = preload("res://updates.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Migrate-0463":
		quit(2)
		return
	var h := Host.new()
	if not h.start(OWNER,false).is_empty():
		print("FAIL old source or updated source did not open the world")
		quit(1)
		return
	if Up.CODE == 64:
		h.request({"key":OWNER,"start":1000,"look":0},false)
		h.world.players[OWNER].cash = 18000.25
		for action in ["cafe","business:open","commercial:buy:41:0","business:open","business:stock"]:
			h.request({"key":OWNER,"seq":int(h.world.players[OWNER].seq)+1,"action":action},false)
		var p: Dictionary = h.world.players[OWNER]
		if not p.get("business_045",{}).get("stock",false) or p.cash != 3700.25:
			print("FAIL old game fixture not valid ",p.msg)
			quit(1)
			return
		print("PASS old 0.4.6.2 authored a real company save and stock")
	elif Up.CODE == 65:
		var read: Dictionary = h.request({"key":OWNER,"company_0463":true},false)
		if read.me.cash != 3700.25 or read.company_0463.company.units != 1 or read.company_0463.company.balance != 0 or int(read.estate["41"].owner) != 1:
			print("FAIL old balances, licence, inventory or commercial rights did not migrate")
			quit(1)
			return
		var funded: Dictionary = h.request({"key":OWNER,"seq":int(read.me.seq)+1,"action":"business3:fund:200"},false)
		if funded.company_0463.company.balance != 200 or funded.me.cash != 3500.25 or not funded.me.business_045.stock:
			print("FAIL migrated company cannot transact")
			quit(1)
			return
		print("PASS actual 0.4.6.2 world migrated into the account with unchanged stock and licence")
	else:
		quit(2)
		return
	quit(0)
