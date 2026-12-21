extends SceneTree
const Host = preload("res://host.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var h
var failures := 0
class FaultHost extends Host:
	var fail := false
	func write_world_file(path, bytes):
		return false if fail and path == PATH else super.write_world_file(path, bytes)

func check(ok, name):
	if not ok:
		failures += 1
		print("FAIL ", name)

func action(key, verb, seq = -1):
	return h.request({"key":key,"seq":h.world.players[key].seq + 1 if seq < 0 else seq,"action":verb}, key == GUEST)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Finance-045" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	h = FaultHost.new()
	check(h.start(OWNER, false).is_empty(), "host")
	h.request({"key":OWNER,"start":1000,"look":0})
	h.request({"key":GUEST,"start":500,"look":1})
	h.world.players[OWNER].cash = 9000
	action(OWNER, "mobile:deposit")
	check(h.world.players[OWNER].finance_045.history[-1].type == "transfer", "old savings use factual history")
	action(OWNER, "finance:deposit_open:500")
	action(OWNER, "finance:loan_open:1000")
	var cash = h.world.players[OWNER].cash
	var seq = h.world.players[OWNER].seq + 1
	h.fail = true
	check(action(OWNER, "finance:loan_pay:500", seq).has("rejected_seq") and h.world.players[OWNER].cash == cash, "atomic loan rollback")
	h.fail = false
	action(OWNER, "finance:loan_pay:500", seq)
	action(OWNER, "finance:loan_pay:500", seq)
	check(h.world.players[OWNER].finance_045.loan.balance == 550, "loan retry only charged once")
	action(OWNER, "commercial:rent:41:0")
	action(OWNER, "cafe")
	action(GUEST, "cafe")
	action(OWNER, "business:open")
	action(OWNER, "business:stock")
	action(OWNER, "business:hire:2")
	var before = h.world.duplicate(true)
	var guest_seq = h.world.players[GUEST].seq + 1
	var guest = h.request({"key": GUEST, "labor_market":true}, true)
	check(guest.business_offers.size() == 1 and guest.labor_market.residents == 176, "only intended employee sees offer; market from resident data")
	for row in guest.players:
		check(not row.has("finance_045") and not row.has("business_045"), "records stay private")
	h.fail = true
	check(action(GUEST,"business:work:1",guest_seq).has("rejected_seq") and h.world == before, "failed disk write rolls both wallets back")
	h.fail = false
	action(GUEST,"business:work:1",guest_seq)
	action(GUEST,"business:work:1",guest_seq)
	check(h.world.players[GUEST].cash == 750 and h.world.players[OWNER].cash == before.players[OWNER].cash + 700, "exactly one shared payout")
	var owner_cash = h.world.players[OWNER].cash
	var new_seq = h.world.players[GUEST].seq + 1
	h.fail = true
	check(action(GUEST, "finance:transfer:1:150", new_seq).has("rejected_seq") and h.world.players[GUEST].cash == 750 and h.world.players[OWNER].cash == owner_cash, "two wallets rollback on transfer")
	h.fail = false
	action(GUEST, "finance:transfer:1:150", new_seq)
	action(GUEST, "finance:transfer:1:150", new_seq)
	action(GUEST, "finance:transfer:99:150")
	check(h.world.players[GUEST].cash == 600 and h.world.players[OWNER].cash == owner_cash + 150, "repeat and unknown recipient cannot change balances")
	check(h.world.players[GUEST].finance_045.history[-1].transaction_id == h.world.players[OWNER].finance_045.history[-1].transaction_id, "matching transfer audit identifier")
	var reopened = Host.new()
	check(reopened.start(OWNER, false).is_empty() and reopened.world.players[GUEST].cash == 600, "worker payout persists through host restart")
	if failures == 0: print("PASS finance Host 0.4.5")
	quit(failures)
