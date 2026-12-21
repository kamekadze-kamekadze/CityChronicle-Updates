extends RefCounted
## Café demand is backed by persistent arrived residents, not recurring schedule counts.
## The caller owns the disk commit: never invoke separately from the business sale.
const Rules = preload("res://commercial_0461.gd")
const Life = preload("res://npc_life_047.gd")
const Social = preload("res://npc_social_047.gd")
const MAX_REVIEWS := 16
const CAP := Rules.CAP
const SHOP := "cafe"

static func enabled(world: Dictionary) -> bool:
	return world.get("npc_047") is Dictionary and world.npc_047.get("agents") is Dictionary

static func roster(world: Dictionary) -> Dictionary:
	return world.npc_047.agents if enabled(world) else {}

static func active_operator(world: Dictionary, minute: int) -> int:
	var rec := Rules.record(world.get("estate",{}),Rules.COFFEE)
	var lease := Rules.active_lease(rec,minute)
	return int(lease.get("tenant",rec.get("owner",0)))

static func may_sell(world: Dictionary, owner_id: int, minute: int) -> bool:
	var actual := active_operator(world,minute)
	return actual <= 0 or actual == owner_id

static func waiting(agent: Dictionary, minute: int) -> bool:
	return (agent.get("place") == SHOP and agent.get("task") == "order" and agent.get("phase") == "active"
		and agent.get("order_id") is String and not agent.order_id.is_empty()
		and int(agent.get("eta",-1)) >= 0 and int(agent.eta) <= minute and int(agent.get("until",-1)) > minute
		and int(agent.get("cafe_attempt_day",-1)) != int(minute / 1440) and Rules.integer(agent.get("cash"), 1, CAP))

static func willing(agent: Dictionary) -> int:
	var thrift := clampi(int(agent.get("traits",{}).get("thrifty",50)),0,100)
	# Always preserve some spending room if a cheaper meal is an option.
	return mini(int(agent.cash), 620 - 3 * thrift)

static func candidates(world: Dictionary, minute: int, owner_id := 0) -> Array:
	var result: Array = []
	for id in roster(world):
		var agent: Dictionary = world.npc_047.agents[id]
		if waiting(agent,minute) and (owner_id == 0 or int(agent.get("order_owner",0)) in [0,owner_id]):
			result.append({"id":str(id),"eta":int(agent.eta),"budget":willing(agent)})
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.eta < b.eta or (a.eta == b.eta and int(a.id) < int(b.id)))
	return result

## Keep the existing full batch price and quantity. Within a viable batch select
## the earliest affordable set; inability to pay cannot block everyone behind it.
## Any indivisible ruble goes to the first selected customer who can cover it.
static func quote(world: Dictionary, minute: int, price: int, owner_id := 0) -> Array:
	if price <= 0 or (owner_id > 0 and not may_sell(world,owner_id,minute)): return []
	var pool := candidates(world,minute,owner_id)
	for count in [3,2,1]:
		if price < count: continue # No zero-value customer payment.
		var share := int(price / count)
		var extra := price % int(count)
		var qualified := 0
		var can_round_up := 0
		for buyer in pool:
			if int(buyer.budget) >= share: qualified += 1
			if int(buyer.budget) > share: can_round_up += 1
		if qualified < count or can_round_up < extra: continue
		var orders: Array = []
		for buyer in pool:
			var budget := int(buyer.budget)
			var spare_slots := int(count) - orders.size() - 1
			if budget < share or (budget == share and extra > spare_slots): continue
			var add := int(extra > 0 and budget > share)
			orders.append({"id":buyer.id,"amount":share+add})
			extra -= add
			if orders.size() == count: return orders
	return []

static func valid_analytics(value) -> bool:
	if not value is Dictionary: return false
	if not Rules.integer(value.get("count"),0,CAP) or not Rules.integer(value.get("repeat"),0,int(value.count)): return false
	for field in ["revenue","score"]:
		if not Rules.integer(value.get(field),0,CAP): return false
	if value.score > int(value.count) * 100: return false
	var hours = value.get("hours")
	var reviews = value.get("reviews")
	if not hours is Array or hours.size() != 24 or not reviews is Array or reviews.size() > MAX_REVIEWS: return false
	for n in hours:
		if not Rules.integer(n,0,int(value.count)): return false
	for review in reviews:
		if not review is Dictionary or not Rules.integer(review.get("minute"),0,CAP) or not Rules.integer(review.get("wait"),0,1440): return false
		if not Rules.integer(review.get("score"),0,100) or not Rules.integer(review.get("amount"),1,1000000): return false
	return true

static func analytics(company: Dictionary) -> Dictionary:
	var x: Dictionary = company.get("customer_047",{})
	if x.is_empty(): return {}
	var count := int(x.count)
	var best := 0
	for hour in range(1,24):
		if int(x.hours[hour]) > int(x.hours[best]): best = hour
	return {"count":count,"repeat":int(x.repeat),"average":int(int(x.revenue) / maxi(count,1)),
		"satisfaction":int(int(x.score) / maxi(count,1)),"peak":best,"reviews":x.reviews.duplicate(true)}

static func make_analytics() -> Dictionary:
	var hours := []
	hours.resize(24)
	hours.fill(0)
	return {"count":0,"repeat":0,"revenue":0,"score":0,"hours":hours,"reviews":[]}

static func complete(world: Dictionary, owner_id: int, company: Dictionary, minute: int, orders: Array, quality: int) -> void:
	var stats: Dictionary = company.get("customer_047",{})
	if stats.is_empty():
		stats = make_analytics()
		company.customer_047 = stats
	var agents := roster(world)
	var hour := int(minute % 1440 / 60)
	for order in orders:
		var agent: Dictionary = agents[order.id]
		var waited := clampi(minute - int(agent.eta),0,1440)
		var score := clampi(quality + 15 - maxi(0,waited-12),0,100)
		var repeat := int(agent.get("cafe_last_owner",-1)) == owner_id
		agent.cash = int(agent.cash) - int(order.amount)
		agent.cafe_attempt_day = int(minute / 1440)
		agent.cafe_last_owner = owner_id
		Life.order_complete(agent,minute,score)
		Social.record_business(world,int(order.id),owner_id,minute,"served",score,waited)
		stats.count = mini(CAP,int(stats.count)+1)
		stats.repeat = mini(int(stats.count),int(stats.repeat)+int(repeat))
		stats.revenue = mini(CAP,int(stats.revenue)+int(order.amount))
		stats.score = mini(CAP,int(stats.score)+score)
		stats.hours[hour] = mini(CAP,int(stats.hours[hour])+1)
		stats.reviews.push_front({"minute":minute,"score":score,"amount":order.amount,"wait":waited})
		if stats.reviews.size() > MAX_REVIEWS: stats.reviews.resize(MAX_REVIEWS)

## Worker identifiers belong to the existing 1–4 candidate namespace. Do not pay
## residents with coincident numeric ids. This record is not public data.
static func worker_can_receive(world: Dictionary, id: int, amount: int) -> bool:
	if not enabled(world) or id < 1 or id > 4 or amount < 1: return false
	var balance = world.npc_047.get("staff_wallets",{}).get(str(id),0)
	return Rules.integer(balance,0,CAP-amount)

static func pay_worker(world: Dictionary, id: int, amount: int) -> void:
	var wallets: Dictionary = world.npc_047.get("staff_wallets",{})
	var key := str(id)
	wallets[key] = int(wallets.get(key,0)) + amount
	world.npc_047.staff_wallets = wallets
