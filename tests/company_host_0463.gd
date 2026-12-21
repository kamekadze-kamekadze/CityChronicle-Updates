extends SceneTree
const Host = preload("res://host.gd")
const Com = preload("res://business_company_0463.gd")
const Work = preload("res://workforce_0463.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const THIRD := "cccccccccccccccccccccccccccccccccccccccccccccccc"
var h
var failures := 0

class FaultHost extends Host:
	var fail := false
	func write_world_file(path, bytes):
		return false if fail and path == PATH else super.write_world_file(path, bytes)

func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	print("FAIL ",label)

func send(key: String, action: String, seq := -1) -> Dictionary:
	return h.request({"key":key,"company_0463":true,"seq":int(h.world.players[key].seq)+1 if seq<0 else seq,"action":action},key!=OWNER)

func turn_to(minute: int) -> void:
	h.world.seconds = (minute - 480.0) / 0.8

func company() -> Dictionary:
	return h.world.players[OWNER].get("business_045",{}).get("company",{})

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Company-0463" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	h = FaultHost.new()
	check(h.start(OWNER,false).is_empty(),"start clean")
	for key in [OWNER,GUEST,THIRD]:
		h.request({"key":key,"name":key.left(1),"start":1000,"look":0},key != OWNER)
		h.world.players[key].cash = 20000
	turn_to(780)
	var setup: Dictionary = send(OWNER,"business3:rent:0")
	check(not company().is_empty() and company().tenure == "rented" and setup.me.cash == 18810 and int(setup.company_0463.market.lease_until) > 780,"rent without duplicate license fee")
	send(OWNER,"business3:fund:2500")
	var seq: int = int(h.world.players[OWNER].seq)
	send(OWNER,"business3:fund:2500",seq)
	check(company().balance == 2500 and h.world.players[OWNER].cash == 16310,"replayed funding has one debit")
	h.fail = true
	var rejected := send(OWNER,"business3:withdraw:500")
	check(rejected.has("rejected_seq") and company().balance == 2500 and h.world.players[OWNER].cash == 16310,"failed save rolls transfer back")
	h.fail = false
	send(OWNER,"cafe")
	send(OWNER,"business3:stock")
	send(OWNER,"business3:offer:2:250")
	var my_offers: Array = h.request({"key":GUEST,"company_0463":true},true).company_0463.offers
	var other: Dictionary = h.request({"key":THIRD,"company_0463":true},true)
	check(my_offers.size() == 1 and other.company_0463.offers.is_empty() and not other.players[0].has("business_045"),"offer and private account scoped to recipient")
	var oid := int(my_offers[0].id) if not my_offers.is_empty() else 0
	send(GUEST,"business3:accept:1:%d" % oid)
	check(company().staffing.contract.kind == "player","worker consent activates real contract")
	send(GUEST,"business3:work:1")
	check(h.world.players[GUEST].cash == 20000 and company().units == 1,"remote worker cannot claim wage")
	var shift_snapshot: Dictionary = send(GUEST,"cafe")
	check(shift_snapshot.me.get("work_uniform") == "barista" and not shift_snapshot.cafe_public_anna_0464 and shift_snapshot.business_worker_0463.is_empty(),"real connected employee gets uniform without Anna or a cosmetic NPC")
	var peer_snapshot: Dictionary = h.request({"key":THIRD},true)
	var visible_worker: Array = peer_snapshot.players.filter(func(p): return int(p.id) == int(shift_snapshot.me.id))
	check(visible_worker.size() == 1 and visible_worker[0].get("work_uniform") == "barista","other connected clients see the same real employee exactly once")
	send(GUEST,"go:-16:-2")
	send(GUEST,"business3:work:1")
	check(h.world.players[GUEST].cash == 20000 and company().units == 1,"table position alone does not prove pickup")
	send(GUEST,"go:-22:-6")
	send(GUEST,"business3:pickup:1")
	send(GUEST,"go:-16:-2")
	send(GUEST,"business3:work:1")
	send(GUEST,"business3:work:1")
	check(h.world.players[GUEST].cash == 20250 and company().units == 0 and company().balance == 2700 and company().staffing.contract.tasks == 1,"delivered job pays from company once")
	send(OWNER,"business3:fire")
	send(OWNER,"business3:hire_npc:1")
	check(company().staffing.contract.kind == "npc","hire selected NPC")
	turn_to(1440+780)
	send(OWNER,"business3:stock")
	send(OWNER,"square")
	check(not Com.visible_worker(h.world,2220).is_empty(),"on-shift NPC visible")
	var state: Dictionary = company().duplicate(true)
	turn_to(2234)
	h.fail = true
	h.tick(2.0)
	check(company().units == state.units and company().balance == state.balance,"clock-based work rolls back on failed save")
	h.fail = false
	turn_to(2234)
	h.tick(2.0)
	check(company().units == 0 and company().staffing.contract.tasks == 1 and company().balance > 2200,"scheduled NPC serves real customers without proprietor")
	var old_cash: float = h.world.players[OWNER].cash
	var bal: int = company().balance
	var reloaded = Host.new()
	check(reloaded.start(OWNER,false).is_empty(),"load validated company save")
	check(reloaded.world.players[OWNER].business_045.company.balance == bal and reloaded.world.players[OWNER].cash == old_cash,"company and personal accounts round-trip separately")
	var until: int = int(h.world.estate["41"].commercial_lease.until)
	turn_to(until+1)
	var revision: int = int(h.world.estate["41"].commercial_revision)
	send(OWNER,"business3:renew:%d" % revision)
	check(company().balance == bal - 1190 and h.world.players[OWNER].cash == old_cash and int(h.world.estate["41"].commercial_lease.until) > until,"actual renewed term charged to business only")
	if failures == 0: print("PASS company LAN authority, consent, payroll, NPC simulation, expiry, restore, duplicate commands and rollback")
	quit(failures)
