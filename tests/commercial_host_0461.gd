extends SceneTree
const Host = preload("res://host.gd")
const Commercial = preload("res://commercial_0461.gd")
const Business = preload("res://business_045.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const THIRD := "cccccccccccccccccccccccccccccccccccccccccccccccc"
var h
var failures := 0
class FaultHost extends Host:
	var fail := false
	func write_world_file(path, bytes):
		return false if fail and path == PATH else super.write_world_file(path, bytes)

func check(ok: bool, name: String) -> void:
	if ok: return
	failures += 1
	print("FAIL ", name)

func action(key: String, verb: String, seq := -1) -> Dictionary:
	return h.request({"key": key, "seq": h.world.players[key].seq + 1 if seq < 0 else seq, "action": verb}, key != OWNER)

func property(key: String, op: String, unit := Commercial.COFFEE, arg := -1) -> Dictionary:
	var rev: int = int(h.world.estate.get(str(unit), {}).get("commercial_revision", 0))
	return action(key, "commercial:%s:%d:%d" % [op, unit, rev] + (":%d" % arg if arg >= 0 else ""))

func building_business_available(player: Dictionary) -> bool:
	return Business.book(player).get("commercial_unit", -1) == Commercial.COFFEE and not Business.book(player).get("closed", false)

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Commercial-0461" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	h = FaultHost.new()
	check(h.start(OWNER, false).is_empty(), "clean synthetic host")
	for key in [OWNER, GUEST, THIRD]:
		h.request({"key": key, "start": 1000, "look": 0})
		h.world.players[key].cash = 20000
	action(OWNER, "cafe")
	action(OWNER, "business:open")
	check(not h.world.players[OWNER].has("business_045"), "new licence requires a valid premises")
	var seq: int = int(h.world.players[OWNER].seq) + 1
	h.fail = true
	check(action(OWNER, "commercial:buy:41:0", seq).has("rejected_seq") and h.world.players[OWNER].cash == 20000 and not h.world.estate.has("41"), "failed write rolls back cash and title")
	h.fail = false
	action(OWNER, "commercial:buy:41:0", seq)
	action(OWNER, "commercial:buy:41:0", seq)
	action(GUEST, "commercial:buy:41:0")
	check(h.world.players[OWNER].cash == 10200 and h.world.players[GUEST].cash == 20000 and h.world.estate["41"].owner == 1, "same request and stale second buyer cannot buy twice")
	property(OWNER, "grant", 41, 2)
	check(property(GUEST, "visit").me.place == "cafe", "granted guest can visit the business address")
	check(property(GUEST, "enter").me.get("commercial_inside", 0) == 41, "granted guest can enter the correct interior only after visiting")
	var snapshot: Dictionary = h.request({"key": THIRD}, true)
	check(snapshot.estate["41"].access.is_empty(), "other player does not see private access roster")
	property(OWNER, "revoke", 41, 2)
	check(not property(GUEST, "enter").me.has("commercial_inside"), "revoked access ends the managed interior visit")
	property(GUEST, "finish", 41, 1)
	check(h.world.estate["41"].get("finish", 0) == 0, "ordinary guest cannot renovate")
	property(OWNER, "finish", 41, 1)
	check(h.world.estate["41"].finish == 1 and h.world.players[OWNER].cash == 9750, "finish records one upfront cost")
	action(OWNER, "business:open")
	action(OWNER, "business:stock")
	action(OWNER, "business:run")
	check(Business.book(h.world.players[OWNER]).commercial_unit == 41 and Business.book(h.world.players[OWNER]).income == 750, "existing coffee economics linked to purchased premises")
	property(OWNER, "rent_list")
	var rent_before: int = int(h.world.players[OWNER].cash)
	h.online.erase(OWNER)
	property(GUEST, "rent")
	check(h.world.players[OWNER].cash == rent_before + 1190 and h.world.players[GUEST].cash == 18810, "upfront rent credited once to offline owner")
	check(h.world.estate["41"].commercial_lease.tenant == 2, "lease names correct renter")
	action(OWNER, "business:stock")
	check(not Business.book(h.world.players[OWNER]).stock, "leased premises cannot be used by its landlord")
	property(OWNER, "sale")
	check(not h.world.estate["41"].has("sale_asking"), "active tenant blocks sale")
	action(GUEST, "business:open")
	action(GUEST, "business:stock")
	action(GUEST, "business:close")
	action(GUEST, "business:bind")
	check(h.world.players[GUEST].cash == 14310 and Business.book(h.world.players[GUEST]).stock, "renter opens and reopens without repaying licence or losing stock")
	var book: Dictionary = Business.book(h.world.players[GUEST])
	var guest_before: int = int(h.world.players[GUEST].cash)
	var ended: float = float(h.world.estate["41"].commercial_lease.until)
	h.world.seconds = (ended - 480.0 + 60.0) / 0.8
	action(GUEST, "business:run")
	check(h.world.players[GUEST].cash == guest_before and book.stock, "expired tenant cannot sell stock")
	var sale := property(OWNER, "sale")
	check(sale.estate["41"].has("sale_asking") and not h.world.estate["41"].has("commercial_lease"), "expired contract does not block sale or violate saved state")
	property(THIRD, "buy")
	check(h.world.estate["41"].owner == 3, "another player can buy the expired and relisted premises")
	var old_stock: bool = Business.book(h.world.players[OWNER]).stock
	action(OWNER, "business:stock")
	check(Business.book(h.world.players[OWNER]).stock == old_stock, "previous owner cannot operate after title transfer")
	var building_cash: int = int(h.world.players[THIRD].cash)
	action(THIRD, "business:open")
	var paid_seq: int = int(h.world.players[THIRD].seq)
	action(THIRD, "business:open", paid_seq)
	check(building_business_available(h.world.players[THIRD]) and h.world.players[THIRD].cash == building_cash - Business.LICENSE, "commercial phone opens coffee exactly once from outside café")
	action(THIRD, "business:stock")
	check(not Business.book(h.world.players[THIRD]).get("stock", false), "physical supply actions still require presence")
	var original_guest_cash: int = int(h.world.players[GUEST].cash)
	h.world.players[GUEST].cash = 100
	property(GUEST, "buy", 40)
	property(GUEST, "rent", 40)
	check(h.world.players[GUEST].cash == 100 and not h.world.estate.has("40"), "insufficient funds preserve the city offer and wallet")
	h.world.players[GUEST].cash = original_guest_cash
	var rent_seq := int(h.world.players[GUEST].seq) + 1
	action(GUEST, "commercial:rent:40:0", rent_seq)
	action(GUEST, "commercial:rent:40:0", rent_seq)
	check(h.world.players[GUEST].cash == original_guest_cash - 1400, "same lease sequence never charges twice")
	var reloaded = Host.new()
	check(reloaded.start(OWNER, false).is_empty() and reloaded.world.estate["41"].owner == 3 and reloaded.world.estate["41"].finish == 1, "commercial ownership and decoration survive restart")
	check(reloaded.world.estate.get("40", {}).get("commercial_lease", {}).get("tenant") == 2, "active lease survives restart")
	if failures == 0: print("PASS commercial market, rights, atomic sales, leases and coffee 0.4.6.2")
	quit(failures)
