extends SceneTree
## Real authority and disk saves, no access to the player's actual world.
const Host = preload("res://host.gd")
const HOST_KEY := "cccccccccccccccccccccccccccccccccccccccccccccccc"
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const PROFILE := "CityChronicle-QA-BankingStress0465"
const DEPOSIT := "business3:transfer:personal_bank_to_account:"
const WITHDRAW := "business3:transfer:account_to_personal_bank:"
var host: Host
var failures := 0
var committed: Dictionary = {}

class FaultHost extends Host:
	var block_save := false
	func write_world_file(path, bytes):
		if block_save and path == PATH: return false
		return super.write_world_file(path, bytes)

func check(ok: bool, title: String):
	if not ok:
		print("FAIL ", title)
		failures += 1

func p(key := OWNER) -> Dictionary: return host.world.players[key]
func c() -> Dictionary: return p().business_045.company
func state() -> Array:
	return [int(p().seq), p().savings, p().cash, int(c().balance), int(c().serial), c().history.duplicate(true), p().finance_045.history.duplicate(true)]
func query(key := OWNER) -> Dictionary:
	return host.request({"key":key, "company_0463":true, "resume":true}, key != HOST_KEY)

func send(action: String, key := OWNER, seq := -1) -> Dictionary:
	return host.request({"key":key,"company_0463":true,"world_epoch":host.world._save.epoch,
		"seq":int(p(key).seq)+1 if seq < 0 else seq,"action":action},key != HOST_KEY)

func transfer(action: String, amount: int, is_fund: bool, lose_response := false):
	var personal = p().savings
	var balance := int(c().balance)
	var serial := int(c().serial)
	var seq := int(p().seq) + 1
	var reply := send(action + str(amount))
	if lose_response:
		# Transport lost the first response after the authoritative commit.
		# Reconnect as the same character and resend the exact original sequence.
		host.online[OWNER] = 0
		var restored := query()
		check(int(restored.me.seq) == seq,"reconnect recognizes applied sequence")
		reply = send(action + str(amount), OWNER, seq)
	var row: Dictionary = c().history[0]
	var personal_row: Dictionary = p().finance_045.history.back()
	var txn := str(row.get("transaction_id", ""))
	check(int(p().seq) == seq and int(c().serial) == serial + 1, "one new sequence and journal row (seq %d)" % seq)
	check(not txn.is_empty() and not committed.has(txn) and txn == personal_row.get("transaction_id",""), "one unique linked transaction identity (seq %d)" % seq)
	committed[txn] = true
	var sign_ := 1 if is_fund else -1
	check(p().savings == personal - sign_ * amount and c().balance == balance + sign_ * amount, "balanced transfer (seq %d)" % seq)
	check(reply.me.savings == p().savings and reply.company_0463.company.balance == c().balance and reply.company_0463.personal_bank == p().savings, "single-source response (seq %d)" % seq)
	check(personal_row.type == "transfer" and row.kind == ("fund" if is_fund else "withdraw"),"capital movement never booked as operating income/expense")

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != PROFILE or FileAccess.file_exists(Host.PATH):
		quit(2); return
	host = FaultHost.new()
	check(host.start(HOST_KEY,false).is_empty(),"isolated host initialization")
	for key in [HOST_KEY, OWNER, GUEST]:
		host.request({"key":key,"name":key.left(1),"start":1000,"look":0},key != HOST_KEY)
		p(key).cash = 25000
	p().savings = 20000.25
	p(GUEST).savings = 1000
	host.world.seconds = (780 - 480.0) / 0.8
	var purchase := send("business3:buy:0")
	if purchase.get("company_0463",{}).get("company",{}).is_empty():
		print("FAIL purchase fixture")
		quit(1); return
	var cash = p().cash
	for i in range(100):
		transfer(DEPOSIT, 27 if i < 50 else 17 + i % 19, true, i == 10)
	for i in range(100):
		transfer(WITHDRAW, 27 if i < 50 else 17 + i % 19, false, i == 10)
	check(p().savings == 20000.25 and p().cash == cash and c().balance == 0 and committed.size() == 200, "100 deposits and 100 withdrawals reconcile exactly")
	for i in range(10):
		transfer(DEPOSIT, 31 + i, true)
		transfer(WITHDRAW, 31 + i, false)
	var before_money := [p().savings, c().balance, c().serial]
	for action in [DEPOSIT + "100000", WITHDRAW + "1", DEPOSIT + "0", WITHDRAW + "-1"]:
		send(action)
		check([p().savings, c().balance, c().serial] == before_money,"invalid/insufficient commands leave both balances and serial intact")
	transfer(DEPOSIT,800,true)
	send("business3:hire_npc:1")
	var reserved := int(query().company_0463.company.reserved)
	check(reserved > 0,"scheduled employee reserves wages")
	var before := state()
	send(WITHDRAW + str(800 - reserved + 1))
	check(state().slice(1) == before.slice(1),"cannot withdraw protected wages")
	before = state()
	host.block_save = true
	var rejected := send(WITHDRAW + "50")
	check(rejected.has("rejected_seq") and state() == before,"failed persistence rolls back all wallets, records, serial and sequence")
	host.block_save = false
	# Same rational amount on the next valid sequence commits after an explicit rollback.
	transfer(WITHDRAW,50,false)
	var owner_before := state()
	var guest := send(DEPOSIT + "2",GUEST)
	check(state() == owner_before and guest.company_0463.company.is_empty() and p(GUEST).savings == 1000,"independent guest request cannot change or read owner's wallets")
	# Two requests from the same account, both created against the same snapshot.
	# The host is single-threaded; at most one may claim this sequence.
	transfer(DEPOSIT,10,true)
	var guest_cash = p(GUEST).cash
	var guest_savings = p(GUEST).savings
	var guest_seq := int(p(GUEST).seq) + 1
	var after_owner := state()
	send("mobile:deposit",GUEST,guest_seq)
	check(state() == after_owner and p(GUEST).savings == guest_savings + 100 and p(GUEST).cash == guest_cash - 100,"independent successful financial request interleaves without touching company")
	var first_balance := int(c().balance)
	var first_seq := int(p().seq)
	send(WITHDRAW + "10",OWNER,first_seq)
	check(c().balance == first_balance and int(p().seq) == first_seq,"same-sequence competing request does not alter applied transfer")
	var stored := state()
	var restarted := Host.new()
	check(restarted.start(HOST_KEY,false).is_empty(),"restarted world validates")
	host = restarted
	check(int(p().seq) == int(stored[0]) and p().savings == stored[1] and p().cash == stored[2] and int(c().balance) == int(stored[3]) and int(c().serial) == int(stored[4]),"restart preserves both wallets, identity and counters")
	var latest_row: Dictionary = c().history[0]
	check(latest_row.transaction_id == stored[5][0].transaction_id and p().finance_045.history.back().transaction_id == latest_row.transaction_id,"restart preserves both linked journals")
	send(DEPOSIT + "10",OWNER,first_seq)
	check(c().balance == first_balance and int(p().seq) == first_seq,"saved sequence remains idempotent after restart")
	check(p().savings + c().balance == 20000.25 and p().cash == cash, "no money created or lost across all protected operations")
	if failures == 0: print("PASS 100 deposits, 100 withdrawals, 20 alternating; saved restart, retries, private wallets, reserve and rollback")
	quit(0 if failures == 0 else 1)
