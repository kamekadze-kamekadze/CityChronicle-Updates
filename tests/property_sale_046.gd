extends SceneTree

const Host = preload("res://host.gd")
const Lots = preload("res://lots.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const BUYER := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const THIRD := "cccccccccccccccccccccccccccccccccccccccccccccccc"
var host
var failures := 0
class FaultHost extends Host:
	var fail := false
	func write_world_file(path, bytes):
		return false if fail and path == PATH else super.write_world_file(path, bytes)

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func cmd(key: String, action: String, seq: int = -1) -> Dictionary:
	return host.request({"key": key, "seq": host.world.players[key].seq + 1 if seq < 0 else seq, "action": action}, key != OWNER)

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Property-Sale-046" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	host = FaultHost.new()
	check(host.start(OWNER, false).is_empty(), "new world")
	for key in [OWNER, BUYER, THIRD]: host.request({"key": key, "start": 1000, "look": 0})
	host.world.players[OWNER].cash = 100000
	host.world.players[BUYER].cash = 100000
	var land := cmd(OWNER, "estate:land:30")
	cmd(OWNER, "estate:plot_checked:30:%d:%s" % [int(land.estate["30"].construction_revision), Lots.rect(5, 5)])
	cmd(OWNER, "estate:visit:30")
	cmd(OWNER, "flat:30:0:finebuy:chair~1:900:200:0")
	cmd(OWNER, "estate:leave:30")
	cmd(OWNER, "estate:offer_sale:30")
	check(not host.world.estate["30"].has("sale_asking"), "seller must store furniture first")
	cmd(OWNER, "estate:visit:30")
	cmd(OWNER, "flat:30:0:store:chair~1")
	cmd(OWNER, "estate:leave:30")
	var listed := cmd(OWNER, "estate:offer_sale:30")
	var price: int = int(listed.estate["30"].get("sale_asking", 0))
	check(price > 0, "owner sets authoritative quote")
	var owner_cash: int = int(host.world.players[OWNER].cash)
	var buyer_cash: int = int(host.world.players[BUYER].cash)
	var revision: int = int(listed.estate["30"].get("sale_revision", 0))
	var previous_offer := "estate:buy_offer:30:%d:%d" % [price, revision]
	cmd(OWNER, "estate:withdraw_sale:30")
	var relisted := cmd(OWNER, "estate:offer_sale:30")
	check(relisted.estate["30"].sale_asking == price, "same price on replacement listing")
	cmd(BUYER, previous_offer)
	check(host.world.estate["30"].owner == 1 and host.world.players[BUYER].cash == buyer_cash, "stale confirmation cannot accept a replacement offer")
	revision = int(relisted.estate["30"].get("sale_revision", 0))
	var buy := "estate:buy_offer:30:%d:%d" % [price, revision]
	cmd(THIRD, buy)
	cmd(BUYER, "estate:buy_offer:30:%d:%d" % [price + 1, revision])
	check(host.world.estate["30"].owner == 1 and host.world.players[BUYER].cash == buyer_cash, "no sale at altered quote or without funds")
	var seq: int = int(host.world.players[BUYER].seq) + 1
	host.fail = true
	check(cmd(BUYER, buy, seq).has("rejected_seq"), "write fault rejected")
	check(host.world.estate["30"].owner == 1 and host.world.players[OWNER].cash == owner_cash and host.world.players[BUYER].cash == buyer_cash, "write fault rolls back both balances and owner")
	host.fail = false
	host.online.erase(OWNER)
	cmd(BUYER, buy, seq)
	cmd(BUYER, buy, seq)
	cmd(THIRD, buy)
	check(host.world.estate["30"].owner == 2 and host.world.players[OWNER].cash == owner_cash + price and host.world.players[BUYER].cash == buyer_cash - price, "once-only atomic transfer pays offline former owner")
	check(host.world.players[OWNER].furniture.has("chair~1") and not host.world.players[OWNER].plans.has("30") and host.world.players[BUYER].get("plans", {}).has("30"), "private furniture stays; only empty house and plan transfer")
	var reopened := Host.new()
	check(reopened.start(OWNER, false).is_empty() and reopened.world.estate["30"].owner == 2, "title survives restart")
	if failures == 0: print("PASS player property sale 0.4.6")
	quit(failures)
