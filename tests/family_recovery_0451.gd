extends SceneTree
const Host = preload("res://host.gd")
const Business = preload("res://business_045.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const OTHER = "cccccccccccccccccccccccccccccccccccccccccccccccc"
var h
var errors := 0

func check(actual: bool, label: String):
	if not actual:
		print("FAIL ", label)
		errors += 1

func cmd(key: String, action: String, seq := -1, epoch := "") -> Dictionary:
	return h.request({"key":key,"seq":int(h.world.players[key].seq) + 1 if seq == -1 else seq,"action":action,
		"world_epoch":h.world._save.epoch if epoch.is_empty() else epoch}, key != OWNER)

func family() -> Dictionary:
	return h.world.players[OWNER].household

func test_economy_restore():
	h.request({"key":OWNER})
	h.request({"key":GUEST,"resume":true}, true)
	h.world.players[OWNER].cash = 6000
	cmd(GUEST, "cafe")
	cmd(OWNER, "commercial:rent:41:0")
	cmd(OWNER, "business:open")
	var balance = h.world.players[OWNER].cash
	cmd(OWNER, "business:open")
	check(balance == 6000 - 1190 - Business.LICENSE and h.world.players[OWNER].cash == balance, "no second license debit")
	cmd(OWNER, "business:stock")
	cmd(OWNER, "business:hire:2")
	var snapshot = h.world.duplicate(true)
	var stale_epoch: String = h.world._save.epoch
	var owner_cash = h.world.players[OWNER].cash
	var guest_cash = h.world.players[GUEST].cash
	var sale_seq := int(h.world.players[GUEST].seq) + 1
	cmd(GUEST, "business:work:1", sale_seq)
	var transfer_seq := sale_seq + 1
	cmd(GUEST, "finance:transfer:1:150", transfer_seq)
	check(h.world.players[OWNER].cash == owner_cash + Business.STAFFED_SALES - Business.STAFF_PAY + 150 and h.world.players[GUEST].cash == guest_cash + Business.STAFF_PAY - 150, "staffed sale and two-sided transfer")
	var reopened = Host.new()
	check(reopened.start(OWNER, false).is_empty(), "read latest commercial state")
	check(reopened.world.players[OWNER].business_045.income == Business.STAFFED_SALES and not reopened.world.players[OWNER].business_045.stock, "business proceeds and consumed stock persisted")
	var restore = Host.new()
	check(restore.restore_backup(snapshot, OWNER).is_empty(), "recover pre-sale household and bank state")
	h = restore
	check(h.world.players[OWNER].cash == owner_cash and h.world.players[GUEST].cash == guest_cash, "restore both wallets together")
	check(h.world.players[OWNER].business_045.stock and h.world.players[OWNER].business_045.income == 0, "restore both stock and proceeds")
	check(cmd(GUEST, "finance:transfer:1:150", transfer_seq, stale_epoch).has("error"), "reject stale payment epoch")
	cmd(GUEST, "business:work:1", sale_seq)
	cmd(GUEST, "finance:transfer:1:150", transfer_seq)
	check(h.world.players[OWNER].cash == owner_cash and h.world.players[GUEST].cash == guest_cash and h.world.players[OWNER].business_045.stock, "restored command watermark protects transfer and staffed sale")

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Family-0451" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	h = Host.new()
	check(h.start(OWNER, false).is_empty(), "start")
	for key in [OWNER, GUEST, OTHER]: h.request({"key":key,"start":1000,"look":0}, key != OWNER)
	h.world.players[OWNER].household = {"id":"1","other":{"name":"Partner","cash":0}, "children":[],"fund":0,"due":100,"memory":[]}
	cmd(OWNER, "family:goal:5000")
	cmd(OWNER, "family:deposit")
	cmd(OWNER, "family:deposit")
	cmd(OWNER, "family:withdraw")
	cmd(OWNER, "family:withdraw")
	cmd(OWNER, "family:withdraw")
	check(family().fund == 0 and h.world.players[OWNER].cash == 1000, "insufficient shared funds")
	cmd(OWNER, "family:deposit")
	cmd(OWNER, "community:grant:2:bills")
	cmd(OWNER, "career:hire:barista")
	cmd(OWNER, "cafe")
	cmd(OWNER, "career:start")
	var snapshot = h.world.duplicate(true)
	var guest_view = h.request({"key":GUEST}, true)
	check(not guest_view.players[0].has("household"), "guest cannot see household in shared player data")
	cmd(OTHER, "community:assist:1:pay")
	cmd(GUEST, "community:assist:1:withdraw")
	check(family().fund == 100, "outsider and delegated withdrawal denied")
	var seq := int(h.world.players[GUEST].seq) + 1
	cmd(GUEST, "community:assist:1:pay", seq)
	cmd(OWNER, "family:pay")
	cmd(GUEST, "community:assist:1:pay", seq)
	check(family().fund == 0 and family().due == 0 and family().cash_history_045[0].amount == -100, "interleaved bill payment and replay debit once")
	var size: int = family().cash_history_045.size()
	var epoch: String = h.world._save.epoch
	var reopened = Host.new()
	check(reopened.start(OWNER, false).is_empty(), "restart")
	h = reopened
	var m = h.request({"key":OWNER})
	check(m.me.work_uniform == "barista" and m.me.career_045.active.step == 0, "shift and work outfit survive restart")
	h.request({"key":GUEST,"resume":true}, true)
	cmd(GUEST, "community:assist:1:pay", seq)
	check(family().goal_045 == 5000 and family().cash_history_045.size() == size, "goal and payment history persist after reconnect")
	var restore = Host.new()
	check(restore.restore_backup(snapshot, OWNER).is_empty(), "restore earlier snapshot")
	h = restore
	check(family().fund == 100 and family().due == 100 and h.world._save.epoch != epoch, "restore fund and rotate epoch")
	check(cmd(GUEST, "community:assist:1:pay", seq, epoch).has("error"), "delayed request from old epoch is rejected")
	cmd(GUEST, "community:assist:1:pay", seq)
	check(family().fund == 100, "restored sequence prevents duplicate bill")
	test_economy_restore()
	if errors == 0: print("PASS family recovery 0.4.5.1")
	quit(errors)
