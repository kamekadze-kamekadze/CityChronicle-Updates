extends SceneTree
const Life = preload("res://npc_life_047.gd")
const Routes = preload("res://npc_routes_047.gd")
const Roads = preload("res://paths.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	var minute := 620
	var world := {}
	Life.ensure(world,minute,10)
	for a in world.npc_047.agents.values():
		for k in a.needs: a.needs[k] = 5
		a.needs.hunger = 100
		a.needs.thirst = 100
		a.needs.fun = 100
		a.traits.curious = 90
		a.traits.thrifty = 20
		a.work = ""
		a.until = minute
		a.last_cafe = -180
		a.place = "square"
		a.target = "square"
		a.cash = 1000
	var ctx := {"cafe_available":true,"cafe_owner":9,"cafe_price":275,"closed":["market","bakery"], "route_minutes":func(_a,_b): return 2}
	Life.step(world,minute+10,ctx)
	var customers := 0
	var spots := {}
	var roads := Roads.new()
	var routes := Routes.new()
	for a in world.npc_047.agents.values():
		if a.task == "order":
			customers += 1
			spots[routes.position(a,minute+10,roads)] = true
	check(customers > 0 and customers <= 6,"10 simultaneous visitors cannot overfill café")
	check(spots.size() == customers,"admitted visitors have unique walkable queue points")
	ctx.cafe_available = false
	Life.step(world,minute+15,ctx)
	for a in world.npc_047.agents.values():
		check(a.task != "order" and not a.has("order_id") and a.cash == 1000,"closure cancels queued orders without touching cash")
	check(world.npc_047.agents.size() == 10 and Life.valid(JSON.parse_string(JSON.stringify(world.npc_047))),"resident IDs and save continuity")
	if failures == 0: print("PASS café capacity, distinct queue points and cancellation")
	quit(failures)
