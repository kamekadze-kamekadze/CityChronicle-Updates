extends SceneTree

func check(ok: bool, label: String) -> bool:
	if not ok: push_error("FAIL " + label)
	return ok

func _initialize():
	var engine = load("res://business_company_0463.gd")
	if not check(engine != null, "company domain exists"):
		quit(1)
		return
	var owner := {"id":1, "name":"Владелец", "cash":20000.0,"place":"cafe"}
	var guest := {"id":2,"name":"Гость","cash":2000,"place":"square"}
	var world := {"players":{"a":owner,"b":guest},"estate":{},"seconds":400}
	var ok := true
	engine.apply(owner,"business3:buy:0",world,0,[])
	var b: Dictionary = owner.get("business_045", {})
	var c: Dictionary = b.get("company", {})
	ok = check(owner.cash == 6200 and not c.is_empty() and c.balance == 0, "authoritative purchase: 9800 premises + 4000 license") and ok
	engine.apply(guest,"business3:buy:0",world,0,[])
	ok = check(guest.cash == 2000 and not guest.has("business_045"), "no duplicate purchase") and ok
	engine.apply(owner,"business3:fund:1000",world,0,[])
	engine.apply(owner,"business3:fund:-500",world,0,[])
	ok = check(owner.cash == 5200 and c.balance == 1000, "positive owner-to-company transfer only") and ok
	engine.apply(owner,"business3:stock",world,0,[])
	engine.apply(owner,"business3:run",world,0,[])
	engine.apply(owner,"business3:run",world,0,[])
	ok = check(owner.cash == 5200 and c.balance == 1250 and c.units == 0 and b.sale_day == 0, "sales reach account; one real stock batch") and ok
	ok = check(c.periods["0"].sales == 750 and c.periods["0"].cogs == 500 and c.periods["0"].fund == 1000, "revenue excludes capital contribution") and ok
	engine.apply(owner,"business3:withdraw:250",world,0,[])
	ok = check(owner.cash == 5450 and c.balance == 1000, "withdraw changes both balances") and ok
	var legacy := {"id":3,"name":"Старая стойка","cash":1000,"place":"cafe","business_045":{"stock":true,"staff":0,"sale_day":4,"income":3750,"expenses":6500,"history":[{"day":4,"label":"Выручка за партию","amount":750}]}}
	var migrated: Dictionary = engine.initial(legacy.business_045)
	ok = check(migrated.balance == 0 and migrated.units == 1 and migrated.periods["4"].sales == 750 and legacy.cash == 1000, "old license and inventory retained, no gifted revenue") and ok
	if ok: print("PASS business account, authority, historic migration, actual sales")
	quit(0 if ok else 1)
