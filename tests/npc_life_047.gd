extends SceneTree

const Residents = preload("res://residents.gd")
const Root := "res://npc_life_047.gd"
var failures := 0

func expect(ok: bool, msg: String):
	if not ok:
		print("FAIL " + msg)
		failures += 1

func _initialize():
	var npc = load(Root)
	if npc == null:
		print("FAIL missing NPC simulation")
		quit(1)
		return
	var fresh := {}
	npc.ensure(fresh,480,176,true)
	var appearances := {}
	for actor in fresh.npc_047.agents.values():
		appearances[str(actor.style)] = true
	expect(appearances.size() >= 65,"new towns have diverse reusable appearances")
	var world := {"players":{}, "boutique":[[997,0]],"fashion":[13]}
	expect(npc.ensure(world,480,50),"created registry once")
	var district: Dictionary = world.npc_047
	expect(district.agents.size() == 50 and npc.valid(district),"bounded valid registry")
	expect(district.agents["0"].cash == 997 and district.agents["0"].style[7] == 13 and district.agents["0"].look == Residents.look(0),"migration keeps wallet and outfit")
	var names := {}
	var starts := {}
	for p in district.agents.values():
		names[p.name + " " + p.surname] = true
		starts[p.schedule.start] = true
	expect(names.size() == 50 and starts.size() > 8,"individual stable profiles and wake schedule")
	expect(not npc.ensure(world,1000,50) and world.npc_047.agents["0"].cash == 997,"no respawn funding")
	var n: Dictionary = district.agents["0"]
	n.needs.hunger = 94
	n.phase = "active"
	n.task = "rest"
	n.until = 480
	npc.step(world,500,{"cafe_available":false})
	expect(n.target in ["bakery","market"],"urgent need prefers an affordable open shop")
	var visited := {}
	var cash_before := int(n.cash)
	for m in range(505, 1440 * 8,5):
		npc.step(world,m,{"cafe_available":false})
		visited[n.task] = true
	expect(visited.has("work") and visited.has("sleep") and visited.has("eat"),"full week works, shops and sleeps")
	expect(n.cash >= 0 and n.cash != cash_before and n.paid_day >= 0,"bounded wallet evolves")
	expect(npc.valid(JSON.parse_string(JSON.stringify(district))),"roundtrip survives numeric save decoding")
	var p: Dictionary = district.agents["2"]
	world.players.owner = {"household":{"id":"2"}}
	npc.step(world,1440 * 8 + 5,{})
	expect(p.task == "household" and p.is_inside,"former resident not duplicated on street")
	var corrupt: Dictionary = district.duplicate(true)
	corrupt.agents["2"].cash = -1
	expect(not npc.valid(corrupt),"negative wallet rejected")
	var unreachable := {"players":{}}
	npc.ensure(unreachable,480,1)
	var stuck: Dictionary = unreachable.npc_047.agents["0"]
	stuck.needs.hunger = 100
	stuck.until = 480
	npc.step(unreachable,500,{"route_minutes":func(_from,_to): return -1,"cafe_available":true,"cafe_price":1})
	expect(stuck.place == stuck.home and stuck.target == stuck.home,"unreachable route cannot teleport into café or shops")
	var buyer: Dictionary = district.agents["3"]
	buyer.task = "order"
	buyer.order_id = "3/1"
	buyer.place = "cafe"
	buyer.phase = "active"
	buyer.is_inside = false
	buyer.needs.hunger = 90
	npc.order_complete(buyer,1440*8+10,85)
	expect(buyer.task == "eat_cafe" and not buyer.has("order_id") and buyer.needs.hunger < 50,"served customer consumes order exactly once in domain")
	var displaced: Dictionary = district.agents["6"]
	displaced.task = "work"
	displaced.phase = "active"
	displaced.place = "cafe"
	displaced.work_day = 8
	displaced.worked_minutes = 60
	displaced.paid_day = -1
	var was_paid := int(displaced.cash)
	npc.step(world,1440*8+10,{"work_closed":["cafe"]})
	expect(displaced.task != "work" and displaced.cash > was_paid and displaced.paid_day == 8,"private café disables public duty, settles previously worked time")
	var settlement := int(displaced.cash)
	npc.step(world,1440*8+10,{"work_closed":["cafe"]})
	expect(displaced.cash == settlement,"closing a job does not pay twice")
	var mood_test: Dictionary = npc.profile(0,{},480)
	for key in mood_test.needs: mood_test.needs[key] = 45
	mood_test.traits.resilient = 0
	expect(npc.mood(mood_test) == "Спокоен","moderate needs are calm")
	mood_test.emotion = 25
	expect(npc.mood(mood_test) == "Воодушевлён","positive events can inspire")
	mood_test.emotion = -25
	expect(npc.mood(mood_test) == "Расстроен","negative events can upset")
	mood_test.emotion = -10
	expect(npc.mood(mood_test) == "Напряжён","negative pressure makes resident tense")
	mood_test.needs.hunger = 90
	mood_test.needs.thirst = 80
	expect(npc.mood(mood_test) == "Раздражён","unmet needs can irritate")
	mood_test.needs.energy = 85
	expect(npc.mood(mood_test) == "Устал","severe energy deficit causes tiredness")
	mood_test.emotion = 0
	for key in mood_test.needs: mood_test.needs[key] = 30
	expect(npc.mood(mood_test) == "Доволен","good needs create contentment")
	for key in mood_test.needs: mood_test.needs[key] = 15
	expect(npc.mood(mood_test) == "Счастлив","satisfied needs create happiness")
	var wallet: int = mood_test.cash
	for count in range(10): npc.emotion_event(mood_test,"order_failed")
	expect(mood_test.emotion == -40 and mood_test.cash == wallet and npc.mood_bias(mood_test,"social") < 0,"events adjust behavior with bounded emotion but no currency multiplier")
	var urgent: Dictionary = district.agents["4"]
	urgent.place = "cafe"
	urgent.target = "cafe"
	urgent.task = "order"
	urgent.phase = "active"
	urgent.is_inside = false
	urgent.order_owner = 41
	urgent.order_id = "4/1"
	urgent.until = 1440*8+40
	npc.step(world,1440*8+15,{"cafe_available":true,"cafe_owner":42})
	expect(not urgent.has("order_owner") and not urgent.has("order_id") and urgent.task != "order","waiter order is invalid after premises changes operator")
	var private_worker: Dictionary = district.agents["5"]
	var shift_day := 8
	var closing := shift_day*1440 + int(private_worker.schedule.end)
	private_worker.employment_owner = 1
	private_worker.work = "cafe"
	private_worker.place = "cafe"
	private_worker.target = "cafe"
	private_worker.task = "work"
	private_worker.phase = "active"
	private_worker.start = closing - 60
	private_worker.eta = closing - 60
	private_worker.until = closing
	private_worker.work_day = shift_day
	private_worker.worked_minutes = 55
	private_worker.paid_day = -1
	var private_cash: int = int(private_worker.cash)
	npc.advance(private_worker,closing-5,{"work_closed":["cafe"]},false)
	expect(private_worker.task == "work" and private_worker.is_inside,"private café workers are allowed in private venue but not duplicated in street")
	npc.advance(private_worker,closing,{"work_closed":["cafe"]},false)
	expect(private_worker.cash == private_cash and private_worker.worked_minutes == 0 and private_worker.paid_day == shift_day,"private employment does not collect public payroll")
	var renter: Dictionary = npc.profile(42,{},1250)
	renter.schedule.bed = 1200
	renter.place = "birch"
	renter.home = "birch"
	renter.home_id = 9
	renter.place_home_id = 8
	var anchors := []
	var resolver := func(src,dest,actor_id,src_room,dest_room):
		anchors.append([src,dest,actor_id,src_room,dest_room])
		return 13
	npc.plan(renter,1250,{"route_minutes_for":resolver})
	expect(renter.task == "sleep" and renter.phase == "travel" and renter.place_home_id == 8 and renter.target_home_id == 9 and anchors.has(["birch","birch",42,8,9]),"same district different homes use two precision route endpoints")
	npc.advance(renter,1265,{},false)
	expect(renter.place_home_id == 9 and renter.is_inside,"arrival persists exact home room")
	if failures == 0: print("PASS NPC identity, migration, needs, schedules, pay, household and save validation")
	quit(failures)
