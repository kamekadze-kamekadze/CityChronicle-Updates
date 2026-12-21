extends SceneTree

const Company = preload("res://business_company_0463.gd")
var good := true

func expect(value: bool, label: String):
	if not value:
		printerr("FAIL " + label)
		good = false

func _initialize():
	var p := {"id":1, "name":"Владелец", "cash":20000.25, "savings":3000.5, "place":"cafe"}
	var q := {"id":2, "name":"Другой", "cash":1200, "place":"cafe"}
	var world := {"players":{"a":p,"b":q},"estate":{},"seconds":400}
	Company.apply(p,"business3:buy:0",world,0,[])
	var c: Dictionary = p.business_045.company
	c.erase("cashbox")
	c.erase("account_id")
	c.erase("opened_minute")
	c.erase("sale_destination")
	c.balance = 900
	var total := 6200.25 + 3000.5 + 900.0
	var restore: Dictionary = Company.view(p,world,800,[]).company
	expect(restore.get("balance") == 900 and restore.get("cashbox") == 0 and str(restore.get("account_id","")).ends_with("-1"),"legacy balance shows without reseeding money")
	for move in ["personal_cash_to_account:200", "personal_bank_to_account:300", "account_to_personal_bank:100", "account_to_cashbox:200", "cashbox_to_account:65"]:
		Company.apply(p,"business3:transfer:" + move,world,0,[])
	expect(c.get("balance") == 1165 and c.get("cashbox") == 135 and p.cash == 6000.25 and p.savings == 2800.5,"five routes and fractional personal balances")
	expect(p.cash + p.savings + c.get("balance",0) + c.get("cashbox",0) == total,"transfers conserve funds")
	var snapshot := c.duplicate(true)
	for move in ["account_to_cashbox:-1","account_to_cashbox:0","cashbox_to_account:136","personal_bank_to_account:2801","personal_cash_to_account:01","other:50"]:
		Company.apply(p,"business3:transfer:" + move,world,0,[])
	Company.apply(q,"business3:transfer:cashbox_to_account:20",world,0,[])
	expect(c == snapshot and not q.has("business_045"),"malformed, insufficient and non-owner do not mutate balances")
	Company.apply(p,"business3:stock",world,0,[])
	Company.apply(p,"business3:sale_destination:cashbox",world,0,[])
	Company.apply(p,"business3:run",world,0,[])
	Company.apply(p,"business3:run",world,0,[])
	expect(c.get("balance") == 665 and c.get("cashbox") == 885,"one cash sale credits the cashbox only")
	expect(c.history[0].get("source") == "customers" and c.history[0].get("target") == "cashbox" and c.history[0].get("minute") == 800 and c.history[0].get("status") == "ok","auditable sale")
	expect(c.periods["0"].get("balance") == 665 and c.periods["0"].get("cashbox") == 885 and c.periods["0"].get("sales") == 750,"same-period wallet snapshots and revenue")
	expect(Company.valid(c,p.business_045),"extended record validates")
	c.cashbox = -1
	expect(not Company.valid(c,p.business_045),"negative saved cashbox rejected")
	if good: print("PASS dual wallets, exclusive sale routing, stable migration, transaction audits")
	quit(0 if good else 1)
