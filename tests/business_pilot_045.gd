extends SceneTree
var failed := 0
func check(ok: bool, message: String):
	if not ok:
		failed += 1
		print("FAIL ", message)
func _initialize():
	var script := load("res://business_045.gd")
	if script == null:
		check(false, "business rules are installed")
		quit(failed)
		return
	var p := {"id":1,"place":"square","cash":5000,"name":"A"}
	var q := {"id":2,"place":"cafe","cash":100,"name":"B"}
	var users := {"a":p,"b":q}
	script.apply(p,"business:open",480,users)
	check(p.cash == 5000, "license requires location")
	p.place = "cafe"
	script.apply(p,"business:open",480,users)
	check(p.cash == 1000, "license costs 4000")
	script.apply(p,"business:open",480,users)
	check(p.cash == 1000, "duplicate license does not charge")
	script.apply(p,"business:stock",480,users)
	check(p.cash == 500, "stock costs 500")
	script.apply(p,"business:hire:2",480,users)
	script.apply(q,"business:work:1",480,users)
	check(q.cash == 350 and p.cash == 1200, "staffed sale credits owner and employee")
	script.apply(q,"business:work:1",480,users)
	check(q.cash == 350 and p.cash == 1200, "cannot repeat sale or wages")
	var book = p.get("business_045", {})
	check(book.get("income") == 950 and book.get("expenses") == 4750, "ledger includes stock, license and wages")
	script.apply(p,"business:stock",480,users)
	script.apply(p,"business:run",480,users)
	check(p.cash == 700, "one batch per calendar day")
	script.apply(p,"business:run",1920,users)
	check(p.cash == 1450, "solo batch on next game day")
	if not failed: print("PASS cafe business 0.4.5")
	quit(failed)
