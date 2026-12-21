extends SceneTree
## Economy fixture. Same utility, routes, sale and payroll as the server, but no UI or disk writes.
const Company = preload("res://business_company_0463.gd")
const Life = preload("res://npc_life_047.gd")
const Social = preload("res://npc_social_047.gd")
const Routes = preload("res://npc_routes_047.gd")
const Paths = preload("res://paths.gd")
const Labor = preload("res://labor_045.gd")
const Fashion = preload("res://fashion.gd")
const Prices = preload("res://price_config.gd")

func simulate(tenure: String, worker: int, days: int, n: int, routes, paths) -> Dictionary:
	var start := 480
	var owner := {"id":1,"name":"Владелец","cash":20000,"place":"cafe"}
	var w := {"players":{"a":owner},"estate":{},"seconds":0.0}
	Fashion.shop(w,n,0)
	Life.ensure(w,start,n)
	var labor = Labor.new()
	var prices: Dictionary = Prices.load_prices()
	Company.apply(owner,"business3:%s:0" % ("rent" if tenure == "rented" else "buy"),w,0,[1])
	Company.apply(owner,"business3:fund:4000",w,0,[1])
	if worker > 0: Company.apply(owner,"business3:hire_npc:%d" % worker,w,0,[1])
	var c: Dictionary = owner.business_045.company
	var before_cash := int(c.balance)
	var wallet_start := 0
	for a in w.npc_047.agents.values(): wallet_start += int(a.cash)
	var fulfilled := 0
	var occasions := 0
	var max_queue := 0
	var seen: Dictionary = {}
	var bought_stock := 0
	for m in range(start + 5, days*1440,5):
		w.seconds = (m-480.0)/0.8
		var minute := m % 1440
		var day := int(m/1440)
		# Owner funds and attempts one stock purchase each morning, no unsolicited free stock.
		var stock_at := 490 if day == 0 else 470
		if minute == stock_at:
			owner.place = "cafe"
			if Company.apply(owner,"business3:stock",w,0,[1]) == "Ингредиенты на складе": bought_stock += 1
		if tenure == "rented" and day > 0 and day % 7 == 0 and minute == 485:
			Company.apply(owner,"business3:renew:%d" % int(Company.market(owner,w,m).revision),w,0,[1])
			owner.place = "cafe"
			if Company.apply(owner,"business3:stock",w,0,[1]) == "Ингредиенты на складе": bought_stock += 1
		if worker > 0 and minute != stock_at: owner.place = "square"
		var ctx := Company.npc_context(w,m,[1])
		ctx.bread_price = int(prices.get("bread",70))
		ctx.grocery_price = int(prices.get("groceries",80))
		ctx.route_minutes = func(from: String,target: String): return routes.duration(from,target,paths)
		ctx.cafe_preferences = func(buyer: int,business: int): return Social.cafe_modifier(w,buyer,business)
		Life.step(w,m,ctx)
		var queued: Array = Company.Buyers.candidates(w,m)
		max_queue = maxi(max_queue,queued.size())
		for candidate in queued:
			var a: Dictionary = w.npc_047.agents[candidate.id]
			seen[a.order_id] = true
		if queued.is_empty(): continue
		occasions += 1
		if minute % 15: continue
		var modifier := labor.cafe_modifier(m,w.players)
		var units := int(c.units)
		if worker > 0:
			var ready := Company.ready_operator(w,m,modifier)
			if not ready.is_empty(): Company.tick(w,m,modifier,ready)
		else:
			Company.apply(owner,"business3:run",w,modifier,[1])
		if units > int(c.units): fulfilled += 1
	var stats := Company.Buyers.analytics(c)
	var sum_cash := 0
	for a in w.npc_047.agents.values(): sum_cash += int(a.cash)
	var revenue := 0
	var wages := 0
	var paid_rent := 0
	for period in c.periods.values():
		revenue += int(period.get("sales",0))
		wages -= int(period.get("wage",0))
		paid_rent -= int(period.get("rent",0))
	return {"population":n,"days":days,"tenure":tenure,"worker":worker,"arrived_orders":seen.size(),
		"minutes_with_demand":occasions*5,"max_waiting":max_queue,"batches":fulfilled,"customers":stats.get("count",0),
		"repeat":stats.get("repeat",0),"avg_check":stats.get("average",0),"revenue":revenue,"stock_purchased":bought_stock,
		"ingredients_cost":bought_stock*500,"wages":wages,"rent":paid_rent,"net":revenue-wages-paid_rent-bought_stock*500,
		"operating_account_delta":int(c.balance)-before_cash,"resident_cash_before":wallet_start,"resident_cash_after":sum_cash}

func _initialize():
	var routes = Routes.new()
	var paths = Paths.new()
	var args := OS.get_cmdline_user_args()
	var days := int(args[0]) if not args.is_empty() else 14
	for cfg in [["owned",0],["rented",0],["owned",1],["owned",3],["rented",3],["owned",4]]:
		if args.size() > 1 and args[1] != "%s-%d" % [cfg[0],cfg[1]]: continue
		var row := simulate(cfg[0],cfg[1],days,176,routes,paths)
		print("ECONOMY047 ",JSON.stringify(row))
	quit(0)
