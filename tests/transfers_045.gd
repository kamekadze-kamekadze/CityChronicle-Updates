extends SceneTree

var failures = 0

func expect(ok: bool, label: String):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize():
	var bank = load("res://bank_045.gd")
	if not bank.has_method("transfer"):
		expect(false, "in-game transfer unavailable")
		quit(1)
		return
	var p = {"id": 17, "cash": 4000.75, "savings": 20}
	var r = {"id": 18, "cash": 100.25}
	var old_p = p.duplicate(true)
	var old_r = r.duplicate(true)
	for bad in ["19:200", "18:0", "18:-100", "18:1.5", "18:1e2", "18:3010", "18:100:1", "18:+100", "018:100"]:
		bank.transfer(p, r, ("finance:transfer:" + bad).split(":"), 7)
	bank.transfer(p, p, "finance:transfer:17:500".split(":"), 7)
	bank.transfer(p, {}, "finance:transfer:18:500".split(":"), 7)
	expect(p == old_p and r == old_r, "malformed, unknown, self and above-limit transfers do not mutate wallets")
	bank.transfer(p, r, "finance:transfer:18:2000".split(":"), 7)
	expect(p.cash == 2000.75 and r.cash == 2100.25 and p.savings == 20, "equal opposite wallet deltas preserve old fractional balances")
	var outgoing = p.finance_045.history.back()
	var incoming = r.finance_045.history.back()
	expect(outgoing.type == "transfer_out" and incoming.type == "transfer_in", "direction recorded on both accounts")
	expect(outgoing.transaction_id == incoming.transaction_id and outgoing.amount == incoming.amount, "both rows agree on unique transaction")
	p = JSON.parse_string(JSON.stringify(p))
	bank.transfer(p, r, "finance:transfer:18:1001".split(":"), 7)
	bank.transfer(p, r, "finance:transfer:18:1001".split(":"), 6)
	expect(p.cash == 2000.75, "persisted daily cumulative cap survives restart and earlier day rejected")
	bank.transfer(p, r, "finance:transfer:18:1000".split(":"), 7)
	bank.transfer(p, r, "finance:transfer:18:1001".split(":"), 8)
	expect(p.cash == 1000.75, "insufficient whole funds rejected for next day")
	bank.transfer(p, r, "finance:transfer:18:1000".split(":"), 8)
	expect(p.cash == 0.75 and r.cash == 4100.25, "next day cap refreshes without moving reserve or savings")
	var bad_receiver = {"id": 18, "cash": 20, "finance_045": {"history": false}}
	var sender = {"id": 17, "cash": 1400}
	bank.transfer(sender, bad_receiver, "finance:transfer:18:1000".split(":"), 8)
	expect(sender.cash == 1400 and bad_receiver.cash == 20, "failed recipient validation makes no debit")
	if failures == 0:
		print("PASS transfers 0.4.5")
	quit(int(failures != 0))
