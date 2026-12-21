extends SceneTree
const Workforce = preload("res://workforce_0463.gd")
const Company = preload("res://business_company_0463.gd")
const Life = preload("res://npc_life_047.gd")

func _initialize():
	var owner := {"id":1,"name":"Владелец","cash":20000,"place":"cafe"}
	var guest := {"id":2,"name":"Гость","cash":1000,"place":"cafe"}
	var world := {"seconds":400.0,"estate":{},"players":{"a":owner,"b":guest}}
	Life.ensure(world,800,4)
	for citizen in world.npc_047.agents.values(): citizen.work = ""
	Company.apply(owner,"business3:buy:0",world,0,[1,2])
	Company.apply(owner,"business3:vacancy:1",world,0,[1,2])
	var b: Dictionary = owner.business_045
	var c: Dictionary = b.company
	if not Workforce.advance_resident_recruitment(world,800) or not c.staffing.contract.is_empty() or c.staffing.resident_applicants.size() != 1:
		print("FAIL authentic vacancy application without automatic hiring"); quit(1); return
	var token := str(c.staffing.resident_applicants.keys()[0])
	Company.apply(owner,"business3:offer_resident:%s:799" % token,world,0,[1,2])
	Company.apply(guest,"business3:offer_resident:%s:800" % token,world,0,[1,2])
	if c.staffing.has("resident_offer"):
		print("FAIL owner and exact application preconditions"); quit(1); return
	Company.apply(owner,"business3:offer_resident:%s:800" % token,world,0,[1,2])
	Workforce.advance_resident_recruitment(world,805)
	if not c.staffing.contract.is_empty() or not c.staffing.has("resident_offer"):
		print("FAIL application decision must wait for resident"); quit(1); return
	Workforce.advance_resident_recruitment(world,815)
	var employee := Workforce.city_resident(world,int(token))
	var contract := c.staffing.contract as Dictionary
	if contract.get("kind") != "resident" or int(contract.id) != int(token) or int(contract.xp) != 0 or not Workforce.valid(c.staffing):
		print("FAIL accepted durable contract"); quit(1); return
	Company.apply(owner,"business3:fund:1500",world,0,[1,2])
	Company.apply(owner,"business3:stock",world,0,[1,2])
	for id in range(4):
		var a: Dictionary = world.npc_047.agents[str(id)]
		if int(id)+1000 == int(token): continue
		a.cash = 1500
		a.place = "cafe"
		a.task = "order"
		a.phase = "active"
		a.eta = 775
		a.until = 840
		a.order_id = "test:%d" % id
		a.order_owner = 1
		a.traits.thrifty = 45
	if not Company.ready_operator(world,800).is_empty():
		print("FAIL resident not physically on duty"); quit(1); return
	employee.employment_owner = 1
	employee.place = "cafe"
	employee.task = "work"
	employee.phase = "active"
	var wallet := int(employee.cash)
	var ready := Company.ready_operator(world,800)
	if ready.is_empty() or not Company.tick(world,800,0,ready) or int(employee.cash) != wallet+int(contract.wage) or contract.xp <= 0 or not Company.valid(c,b):
		print("FAIL actual resident service/funds/experience"); quit(1); return
	if Company.tick(world,800,0,{}):
		print("FAIL daily repeat"); quit(1); return
	print("PASS actual vacancy, autonomous application, owner decision, consent, successful shift, single payroll and XP")
	quit()
