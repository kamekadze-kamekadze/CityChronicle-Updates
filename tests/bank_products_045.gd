extends SceneTree

var failures = 0

func expect(ok: bool, label: String):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize():
	if not ResourceLoader.exists("res://bank_045.gd"):
		expect(false, "authoritative banking products unavailable")
		quit(1)
		return
	var bank = load("res://bank_045.gd")
	var player = {"id": 1, "cash": 3000, "savings": 200, "seq": 10}
	var original = player.duplicate(true)
	bank.apply(player, "finance:deposit_open:-500".split(":"), 2)
	expect(player == original, "negative amount never creates account")
	bank.apply(player, "finance:deposit_open:500".split(":"), 2)
	expect(player.savings == 200 and player.cash == 2500, "deposit uses cash without draining ordinary savings")
	bank.apply(player, "finance:deposit_add:500".split(":"), 3)
	expect(player.cash == 2000 and player.finance_045.deposit.due == 10, "top-up renews maturity")
	bank.apply(player, "finance:deposit_close".split(":"), 9)
	expect(player.cash == 3000, "early close returns principal only")
	bank.apply(player, "finance:deposit_open:1000".split(":"), 10)
	player = JSON.parse_string(JSON.stringify(player))
	bank.apply(player, "finance:deposit_close".split(":"), 17)
	bank.apply(player, "finance:deposit_close".split(":"), 17)
	expect(player.cash == 3020, "mature deposit pays 2 percent exactly once")
	bank.apply(player, "finance:loan_open:1000".split(":"), 18)
	bank.apply(player, "finance:loan_open:1000".split(":"), 18)
	expect(player.cash == 4020 and player.finance_045.loan.balance == 1050, "one outstanding loan")
	bank.apply(player, "finance:loan_pay:1051".split(":"), 19)
	expect(player.cash == 4020, "overpayment rejected")
	bank.apply(player, "finance:loan_pay:1050".split(":"), 19)
	expect(player.cash == 2970 and not player.finance_045.has("loan"), "early loan payoff")
	var rows: Array = player.finance_045.history
	expect(rows.size() == 8 and rows[-1].type == "loan_pay", "completed actions and interest recorded")
	for i in range(150):
		bank.record(player, 20, "pay", 10, "work", "cash", "test")
	expect(rows.size() == 100 and int(rows[-1].id) - int(rows[0].id) == 99, "unique bounded history")
	var legacy = {"id": 2, "cash": 2000.25, "savings": 145.75}
	bank.apply(legacy, "finance:loan_open:1000".split(":"), 0)
	bank.apply(legacy, "finance:loan_pay:550".split(":"), 0)
	expect(legacy.finance_045.loan.balance == 500, "partial payments reduce principal without recurring fee")
	bank.apply(legacy, "finance:loan_pay:500".split(":"), 0)
	bank.apply(legacy, "finance:loan_open:1000".split(":"), 0)
	expect(not legacy.finance_045.has("loan") and legacy.cash == 1950.25 and legacy.savings == 145.75, "same-day recycle blocked, legacy fractions preserved")
	var broken = {"cash": 3500, "finance_045": {"deposit": {"principal": 5000, "due": "broken"}}}
	var backup = broken.duplicate(true)
	bank.apply(broken, "finance:deposit_close".split(":"), 100)
	expect(broken == backup, "invalid persisted data fails closed without destroying balances")
	if failures == 0:
		print("PASS bank 0.4.5")
	quit(int(failures != 0))
