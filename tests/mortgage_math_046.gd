extends SceneTree

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Mortgage-046":
		quit(2)
		return
	var calc = load("res://mortgage_046.gd")
	if calc == null:
		printerr("FAIL: mortgage preview module missing")
		quit(1)
		return
	var failures: Array[String] = []
	var example: Dictionary = calc.quote(28000, 7000, 12, 100, 8000)
	if not example.get("ok", false):
		printerr("FAIL: illustrative quote rejected")
		quit(1)
		return
	if example.get("can_originate", true) or not example.affordable or example.cash_after_down != 1000:
		failures.append("preview cannot lend; balance shown after down payment")
	if example.principal != 21000 or example.schedule.size() != 12 or example.first_payment != 1960 or example.last_payment != 1768:
		failures.append("first and last payment, principal, term")
	if example.total_interest != 1368 or example.total_installments != 22368 or example.total_price != 29368:
		failures.append("half-up interest rounding and totals")
	if calc.payoff_after(example, 0) != 21000 or calc.payoff_after(example, 6) != 10500 or calc.payoff_after(example, 12) != 0:
		failures.append("payoff immediately after installment")
	if calc.payoff_after(example, 13) != -1 or calc.payoff_after(example, -1) != -1:
		failures.append("out-of-range payoff lookup rejected")
	var approved: Dictionary = calc.example(48445, 5000)
	if approved.get("down_payment", -1) != 4845 or approved.get("requested_months", -1) != 36 or approved.get("monthly_rate_bps", -1) != 160:
		failures.append("default must show the three approved game parameters")
	if approved.get("principal", -1) != 43600 or approved.get("first_payment", -1) != 1910 or approved.get("last_payment", -1) != 1230 or approved.get("total_interest", -1) != 12906 or approved.get("total_price", -1) != 61351:
		failures.append("approved default example has wrong integer totals")
	if approved.get("status") != "preview_only" or approved.get("schema", -1) != 1 or approved.get("outstanding_principal", -1) != 43600 or approved.get("can_originate", true) or approved.get("payment_history") != []:
		failures.append("only a read-only versioned quote, never an active contract or actual history")
	var new_example: Dictionary = calc.example(48445, 2000)
	if new_example.get("payment_history") != [] or new_example.get("affordable", true) or new_example.get("cash_after_down") != -2845:
		failures.append("example stays usable without cash and never creates history")
	var short_cash: Dictionary = calc.quote(1000, 500, 3, 0, 499)
	if not short_cash.ok or short_cash.affordable or short_cash.cash_after_down != -1:
		failures.append("unaffordable illustration stays visible")
	var outright: Dictionary = calc.quote(100, 100, 12, 100, 100)
	if not outright.ok or not outright.schedule.is_empty() or outright.total_price != 100 or calc.payoff_after(outright, 0) != 0:
		failures.append("zero principal has no installments")
	var tiny: Dictionary = calc.quote(7, 5, 12, 100, 5)
	if not tiny.ok or tiny.schedule.size() != 2:
		failures.append("principal too small for requested term produces no zero-principal installments")
	for args in [[0,0,1,0,0], [100,-1,2,100,100], [100,101,2,100,100], [100,50,0,100,100], [100,50,121,100,100], [100,50,2,-1,100], [100,50,2,10001,100], [100,50,2,0,-1], [1.5,0,1,0,0], [1000000001,0,1,0,0]]:
		if calc.quote.callv(args).get("ok", true):
			failures.append("invalid input accepted: %s" % [args])

	for price in [1, 5, 581, 19999, 1000000000]:
		for months in [1, 2, 7, 12, 120]:
			for rate in [0, 1, 100, 999, 10000]:
				var q: Dictionary = calc.quote(price, 0, months, rate, 0)
				var principal := 0
				var interest := 0
				var paid := 0
				var remaining: int = price
				if not q.ok:
					failures.append("valid input rejected: %d/%d/%d" % [price, months, rate])
					continue
				for row in q.schedule:
					principal += row.principal
					interest += row.interest
					paid += row.payment
					remaining -= row.principal
					if row.principal < 1 or row.interest < 0 or row.payment != row.principal + row.interest or row.remaining != remaining:
						failures.append("schedule invariant")
						break
				if principal != price or remaining != 0 or interest != q.total_interest or paid != q.total_installments or paid != q.total_price:
					failures.append("conservation invariant")

	for err in failures:
		printerr("FAIL: ", err)
	if failures.is_empty():
		print("PASS mortgage 0.4.6.1 (inactive integer preview with legacy regression)")
	quit(0 if failures.is_empty() else 1)

