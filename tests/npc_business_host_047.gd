extends SceneTree
const Host = preload("res://host.gd")
const PROFILE := "CityChronicle-QA-Npc-Cafe-047"
const KEY := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var fails := 0

class FaultHost extends Host:
	var fault := false
	func write_world_file(path, bytes):
		return false if fault and path == PATH else super.write_world_file(path,bytes)

func expect(ok: bool, label: String):
	if not ok:
		fails += 1
		print("FAIL ",label)

func req(h, action: String, seq := -1) -> Dictionary:
	return h.request({"key":KEY,"action":action,"seq":int(h.world.players[KEY].seq)+1 if seq < 0 else seq,"company_0463":true})

func buyer_cash(h) -> int:
	var total := 0
	for id in range(3): total += int(h.world.npc_047.agents[str(id)].cash)
	return total

func set_orders(h, m: int):
	for id in range(3):
		var a: Dictionary = h.world.npc_047.agents[str(id)]
		a.cash = 1200
		a.needs.hunger = 90
		a.task = "order"
		a.phase = "active"
		a.place = "cafe"
		a.target = "cafe"
		a.from = "cafe"
		a.eta = m - 25
		a.until = m + 25
		a.start = m - 30
		a.order_id = "%d/%d" % [id,m]
		a.traits.thrifty = 40
		a.is_inside = false

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists(Host.PATH):
		quit(2); return
	var h := FaultHost.new()
	if not h.start(KEY,false).is_empty():
		quit(2); return
	h.request({"key":KEY,"name":"Повар","start":1000,"look":0})
	h.request({"key":GUEST,"name":"Гость","start":1000,"look":0},true)
	h.world.players[KEY].cash = 20000
	h.world.players[KEY].place = "cafe"
	h.world.seconds = 400.0
	req(h,"business3:buy:0")
	req(h,"business3:fund:2000")
	req(h,"business3:stock")
	set_orders(h,800)
	var wallet := buyer_cash(h)
	var expected := int(h.world.players[KEY].seq)+1
	h.fault = true
	var rejected := req(h,"business3:run",expected)
	expect(rejected.has("rejected_seq") and buyer_cash(h) == wallet and rejected.company_0463.company.balance == 1500 and rejected.company_0463.company.units == 1,"saving failure rolls back buyer and shop atomically")
	h.fault = false
	var accepted := req(h,"business3:run",expected)
	expect(buyer_cash(h) == wallet - 750 and accepted.company_0463.company.balance == 2250 and accepted.company_0463.company.units == 0,"accepted host sale settled")
	var replay := req(h,"business3:run",expected)
	expect(replay.company_0463.company.balance == 2250 and replay.company_0463.company.customer_analytics_047.count == 3 and buyer_cash(h) == wallet-750,"old network sequence cannot charge twice")
	var guest: Dictionary = h.request({"key":GUEST,"company_0463":true,"npc_view_047":true},true)
	expect(guest.company_0463.company.is_empty() and not str(guest.get("npc_047",{})).contains("cash"),"guest cannot inspect others' books or NPC wallets")
	var restart := Host.new()
	expect(restart.start(KEY,false).is_empty(),"world reopened")
	expect(buyer_cash(restart) == wallet - 750 and restart.world.players[KEY].business_045.company.balance == 2250,"cash conservation after restart")
	if fails == 0: print("PASS café manual host transaction: write failure rolls back both sides, replay, private projection and restart")
	quit(fails)
