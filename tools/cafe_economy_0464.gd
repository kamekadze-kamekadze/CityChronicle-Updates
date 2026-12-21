extends SceneTree
## Baseline model. Run against the published 0.4.6.3 src, not candidate runtime.
const Company = preload("res://business_company_0463.gd")
const Biz = preload("res://business_045.gd")
const Commercial = preload("res://commercial_0461.gd")
const Workforce = preload("res://workforce_0463.gd")
const Labor = preload("res://labor_045.gd")
const Residents = preload("res://residents.gd")

var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAILED: ", message)

func at(world: Dictionary, minute: int) -> void:
	world.seconds = float(minute - 480) / 0.8
	check(Commercial.minute(world) == minute, "fixture clock")

func issue(p: Dictionary, world: Dictionary, op: String, modifier := 0) -> String:
	return Company.apply(p,"business3:" + op,world,modifier,[1])

func fund_to(p: Dictionary, world: Dictionary, c: Dictionary, minimum: int) -> void:
	var amount := minimum - int(c.balance)
	if amount > 0:
		check(issue(p,world,"fund:%d" % amount) == "Счёт пополнен", "funding literal")

func scenario(tenure: String, worker: Dictionary, narrow := false) -> Dictionary:
	var p := {"id":1,"place":"cafe","cash":200000}
	var world := {"seconds":0.0,"estate":{},"players":{"1":p}}
	issue(p,world,tenure + ":0")
	var upfront := 200000 - int(p.cash)
	var b := Biz.book(p)
	var c := Company.read_company(b)
	check(not c.is_empty(), "acquire")
	if c.is_empty(): return {}
	if not worker.is_empty(): issue(p,world,"hire_npc:%s" % worker.id)
	var contract: Dictionary = c.staffing.contract
	check(worker.is_empty() == contract.is_empty(), "hire")
	if narrow and not contract.is_empty():
		# 08:00–08:45, to expose the speed advantage hidden by all-day schedules.
		contract.end = 525
	var effects := Workforce.skills_effects(contract)
	var wage := int(contract.get("wage",0))
	var week := {}
	var later := {}
	var rent_total := upfront if tenure == "rent" else 0
	var sales_count := 0
	var supplies := 0
	var revenue := 0
	var last_wage := 0
	var first_tod := -1
	var first_real_customers := 0
	var modifier_values := {}
	var duration := 7 if narrow else 365
	for day in range(duration):
		at(world,day * 1440 + 480)
		if tenure == "rent" and day > 0 and day % Commercial.TERM == 0:
			var terms := Company.market(p,world,Commercial.minute(world))
			fund_to(p,world,c,int(terms.rent_price) + wage)
			var res := issue(p,world,"renew:%d" % terms.revision)
			check(res == "Аренда продлена на 7 игровых дней",res)
			rent_total += int(terms.rent_price)
		if (contract.is_empty() and day % 7 < 5) or (not contract.is_empty() and Workforce.on_shift(contract,Commercial.minute(world))):
			if int(c.units) == 0:
				fund_to(p,world,c,Biz.STOCK_COST + wage)
				check(issue(p,world,"stock") == "Ингредиенты на складе","stock")
				supplies += Biz.STOCK_COST
			var labor := Labor.new()
			for tod in range(480,1080,15):
				at(world,day * 1440 + tod)
				var m := Commercial.minute(world)
				var mod_ := labor.cafe_modifier(m,world.players)
				var before := int(c.balance)
				if contract.is_empty():
					if Company.customers(m) == 0: continue
					issue(p,world,"run",mod_)
				else:
					var ready := Company.ready_operator(world,m)
					if ready.is_empty(): continue
					Company.tick(world,m,mod_,ready)
				if int(b.sale_day) != day: continue
				if first_tod < 0:
					first_tod = tod
					for id in Residents.COUNT:
						var slot: Array = Residents.schedule(id,m)
						if slot[0] != "cafe": continue
						if slot[1] not in ["В пути","На работе"]: first_real_customers += 1
				revenue += int(c.balance) - before + wage
				last_wage += wage
				sales_count += 1
				modifier_values[str(mod_)] = int(modifier_values.get(str(mod_),0)) + 1
				break
			if not narrow: check(int(b.sale_day) == day,"fixture completed planned service")
		var days := day + 1
		var op_net := revenue - supplies - last_wage
		var total_net := op_net - rent_total
		var holdings := int(p.cash) + int(c.balance)
		check(holdings - 200000 == total_net - (upfront if tenure=="buy" else 0),"cash conservation")
		var result := {"batches":sales_count,"revenue":revenue,"supplies":supplies,"wages":last_wage,"rent":rent_total,"net_after_rent":total_net,"net_after_all":holdings - 200000}
		if days == 7: week = result
		if days in [30,90,365]: later[str(days)] = result
	return {"tenure":tenure,"name":"Владелец" if worker.is_empty() else worker.name,"upfront":upfront,"wage":wage,
		"service_minutes":effects.service_minutes if wage > 0 else null,"xp_per_task":effects.xp_per_task if wage > 0 else null,
		"first_service_minute":first_tod,"arrived_non_workers_at_first_sale":first_real_customers,"observed_base_modifier_counts":modifier_values,
		"week":week,"later":later,"xp_at_end":int(contract.get("xp",0)),"narrow_shift":narrow}

func _initialize() -> void:
	var result: Array = []
	for tenure in ["buy","rent"]:
		for worker in [{}] + Workforce.candidates():
			result.append(scenario(tenure,worker))
	var narrow_shifts: Array = []
	for worker in Workforce.candidates():
		narrow_shifts.append(scenario("rent",worker,true))
	check(int(narrow_shifts.back().week.batches) > int(narrow_shifts.front().week.batches),"speed affects the narrow-shift throughput without changing prices")
	result.append_array(narrow_shifts)
	if failed:
		quit(1)
		return
	print("CAFE_BASELINE ",JSON.stringify(result))
	print("PASS deterministic model reproduced the baseline GDScript transaction and cash reconciliation")
	quit(0)
