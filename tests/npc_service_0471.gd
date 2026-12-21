extends SceneTree

const Buyers = preload("res://npc_business_047.gd")
const Life = preload("res://npc_life_047.gd")

var failures := 0

func expect(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ",label)
		failures += 1

func enqueue(world: Dictionary, id: int, minute: int, budget: int, slot := -1) -> Dictionary:
	var agent: Dictionary = world.npc_047.agents[str(id)]
	agent.merge({"cash":budget,"task":"order","place":"cafe","target":"cafe","phase":"active",
		"eta":minute,"until":minute+30,"order_id":"%d/1" % id,"order_owner":1},true)
	agent.traits.thrifty = 0
	if slot >= 0: agent.queue_slot = slot
	return agent

func _initialize() -> void:
	var world := {"players":{},"estate":{}}
	Life.ensure(world,780,6)
	# Existing waiting records need no queue_slot. A reused slot is not a FIFO rank.
	var first := enqueue(world,4,780,250)
	var second := enqueue(world,2,785,251,4)
	var third := enqueue(world,3,785,250,2)
	var future := enqueue(world,0,800,1500,0)
	var expired := enqueue(world,1,765,1500,1)
	var former_operator := enqueue(world,5,780,1500,3)
	former_operator.order_owner = 2

	var before_quote := world.duplicate(true)
	var quote := Buyers.quote(world,795,751,1)
	expect(quote == [{"id":"4","amount":250},{"id":"2","amount":251},{"id":"3","amount":250}],
		"FIFO serves the oldest feasible set even when the extra ruble belongs to a later customer")
	expect(Buyers.quote(world,795,755,1).is_empty(),"no partial batch or payment by expired, future or wrong-operator customer")
	expect(world == before_quote,"quote does not deduct money or consume orders")
	expect(not Buyers.waiting(expired,795),"an order that expires now is no longer eligible")
	expect(not Buyers.waiting(future,795),"future visitor cannot join the queue")
	if not quote.is_empty():
		var account := {}
		Buyers.complete(world,1,account,795,quote,60)
		expect(first.cash+second.cash+third.cash == 0 and account.customer_047.revenue == 751,
			"all recorded revenue matches NPC wallet deductions exactly")
		expect(Buyers.quote(world,795,751,1).is_empty(),"completed orders cannot be charged a second time")

	Life.advance(future,800,{"cafe_available":false,"cafe_owner":1},false)
	expect(not future.has("order_id") and not Buyers.waiting(future,800) and future.cash == 1500,
		"closing the café releases the order without charging the customer")
	if failures == 0: print("PASS NPC queue FIFO, one-ruble split, close, expiry, no double debit")
	quit(failures)
