extends SceneTree

const Company = preload("res://business_company_0463.gd")
const Buyers = preload("res://npc_business_047.gd")
const Life = preload("res://npc_life_047.gd")
const Social = preload("res://npc_social_047.gd")
const Workforce = preload("res://workforce_0463.gd")
var errors := 0

func expect(ok: bool, label: String):
	if ok: return
	print("FAIL ",label)
	errors += 1

func add_order(world: Dictionary, id: int, minute: int, phase := "active", purse := 1500):
	var a: Dictionary = world.npc_047.agents[str(id)]
	a.cash = purse
	a.needs.hunger = 90
	a.task = "order"
	a.phase = phase
	a.place = "cafe"
	a.target = "cafe"
	a.eta = minute - 20
	a.until = minute + 20
	a.order_id = "%d/%d" % [id,minute]
	a.order_owner = 1
	a.traits.thrifty = 50

func sum_cash(world: Dictionary) -> int:
	var total := 0
	for a in world.npc_047.agents.values(): total += int(a.cash)
	return total

func _initialize():
	var m := 800
	var player := {"id":1,"name":"Владелец","cash":22000,"place":"cafe"}
	var w := {"players":{"a":player},"estate":{},"seconds":(m-480)/0.8}
	Life.ensure(w,m,5)
	Company.apply(player,"business3:buy:0",w,0,[1])
	Company.apply(player,"business3:fund:2000",w,0,[1])
	Company.apply(player,"business3:stock",w,0,[1])
	var c: Dictionary = player.business_045.company
	expect(Company.npc_context(w,m,[1]).cafe_available,"actual owner at café allows a visit")
	expect(not Company.npc_context(w,m,[]).cafe_available,"offline owner cannot attract new guests")
	add_order(w,0,m,"travel")
	add_order(w,1,m,"active",50)
	expect(Company.apply(player,"business3:run",w,0,[]).begins_with("Нет ожидающих"),"scheduled traveling and unfunded visitors cannot pay")
	expect(c.balance == 1500 and c.units == 1 and not c.has("customer_047"),"unpaid order changes no assets or reports")
	for id in range(3): add_order(w,id,m)
	for id in range(3): w.npc_047.agents[str(id)].order_owner = 2
	expect(Company.apply(player,"business3:run",w,0,[]).begins_with("Нет ожидающих"),"the shop cannot consume a former operator's order")
	for id in range(3): w.npc_047.agents[str(id)].order_owner = 1
	var legacy := {"id":2,"name":"Чужая лицензия","cash":1000,"place":"cafe","business_045":{"stock":true,"staff":0,"sale_day":-1,"income":0,"expenses":0,"history":[]}}
	w.players.b = legacy
	expect(Company.legacy_checkout(legacy,"business:run",w,m,0).contains("другой оператор") and legacy.cash == 1000,"an unaffiliated legacy counter cannot consume paid premises customers")
	var buyers_before := sum_cash(w)
	expect(Company.apply(player,"business3:run",w,0,[]).begins_with("Партия продана"),"arrived residents receive service")
	expect(c.balance == 2250 and c.units == 0 and sum_cash(w) == buyers_before-750,"debits fund exactly one account credit and one stock batch")
	expect(c.customer_047.count == 3 and c.customer_047.revenue == 750 and c.customer_047.repeat == 0,
		"analytics reflects three payments and no synthetic repeats")
	expect(w.npc_047.agents["0"].task == "eat_cafe" and w.npc_047.agents["0"].needs.hunger < 90 and Life.valid(w.npc_047),
		"completion updates needs and preserves validated resident state")
	expect(w.npc_047.social.people["0"].business["1"].result == "served","real service feeds into memory")
	Company.apply(player,"business3:run",w,0,[])
	expect(c.balance == 2250 and sum_cash(w) == buyers_before-750 and c.customer_047.count == 3,"daily limit blocks replay")
	m += 1440
	w.seconds = (m-480)/0.8
	Company.apply(player,"business3:hire_npc:3",w,0,[1])
	Company.apply(player,"business3:stock",w,0,[1])
	Company.apply(player,"business3:sale_destination:cashbox",w,0,[1])
	for id in range(3): add_order(w,id,m)
	buyers_before = sum_cash(w)
	var balance_before := int(c.balance)
	var ready := Company.ready_operator(w,m,0)
	expect(not ready.is_empty() and Company.tick(w,m,0,ready),"contract worker serves real orders")
	var wage := int(Workforce.candidate(3).wage)
	expect(c.cashbox > 0 and c.balance == balance_before-wage and w.npc_047.staff_wallets["3"] == wage,
		"cashbox gets only revenue; salary is credited to dedicated staff wallet")
	expect(sum_cash(w) == buyers_before-int(c.cashbox) and c.units == 0 and c.customer_047.repeat == 3
		and Buyers.valid_analytics(c.customer_047),"repeat visits and cash conservation")
	var snapshot := Company.view(player,w,m,[])
	expect(snapshot.company.customer_analytics_047.count == 6 and not snapshot.company.has("customer_047"),
		"owner receives bounded analytics, no customer identities")
	expect(not Company.tick(w,m,0,{}),"automation does not rerun after completion")
	if errors == 0: print("PASS actual customer arrival, legacy-free funding, repeat prevention, analytics, cashbox, worker wage, reputation")
	quit(errors)
