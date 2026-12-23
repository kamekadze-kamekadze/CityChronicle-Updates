extends SceneTree
## Headless test of real planner. Golden digest is recorded on pristine P1,
## not inferred from the optimized implementation. No save or scene is loaded.
const Life = preload("res://npc_life_047.gd")
const Capacity = preload("res://npc_capacity_0471.gd")
const City = preload("res://city.gd")
const BASE_DIGEST = "69356311bfcf220a385ec2b0bece22c2fc4f795d401e393ea3d41cce3c2bb5db"
func _initialize():
	var traces: Array = []
	for minute in [5,200,485,490,650,900,1240,1380,1500]:
		for id in range(72):
			var a := Life.profile(id,{},480,true)
			a.place = City.PLACES.keys()[id % City.PLACES.size()]
			a.task = ["social","rest","work","wait","order","leisure"][id % 6]
			a.until = minute
			a.mood = Life.MOODS[(id+int(minute/5))%Life.MOODS.size()]
			a.needs.hunger = 80 if id%3 else 20
			if id%5 == 0:
				a.work = "cafe"; a.employment_owner = 1000+id
			a.activity_retries = {"square/social":minute+5,"market/eat":minute-5}
			var calls: Array = []
			var book := {"park":{6:1,7:1,-7:1,18:1,12:1},"cafe":{0:1,2:1,24:1},"square":{6:1}}
			var ctx := {"capacity_book":book,"closed":["bakery"] if id%2 else {"quay":true},
				"work_closed":["cafe"] if id%3 else [], "cafe_available":true,"cafe_owner":17,"cafe_price":100,
				"route_capacity":func(f,t,who,froom,troom,fs,ts):
					calls.append([f,t,who,froom,troom,fs,ts])
					return -1 if (id%11==0 or t=="park" and ts in [15,18,21]) else (0 if f==t else 12),
				"cafe_preferences":func(who,employer):
					calls.append(["cafe",who,employer]);return -6}
			Life.plan(a,minute,ctx)
			# Change mutable conditions before the next decision for this same ID.
			book.park = {6:2,8:1,-7:3,18:1,20:1}
			ctx.closed = ["gallery","market"]; ctx.cafe_available = false
			a.cash = 3; a.needs.energy = 97
			Life.plan(a,minute+Life.STEP,ctx)
			traces.append([a,calls,book])
	var digest := JSON.stringify(traces).sha256_text()
	print("P13_DECISIONS ",traces.size()*2," digest=",digest)
	if digest != BASE_DIGEST:
		printerr("P13_FAIL planner oracle (state and callback sequence)"); quit(3); return
	# Check bounded immutable scoring metadata is ready and parity holds.
	var script: Script = Life
	var rules = script.get("_decision_rules")
	if not rules is Dictionary or not rules.is_read_only():
		printerr("P13_FAIL expected reusable read-only city option descriptors"); quit(4); return
	if rules.size() != Life.TASKS.size():
		printerr("P13_FAIL catalog size"); quit(5); return
	for task in Life.TASKS:
		var by_place: Dictionary = rules[task]
		if by_place.size() != City.PLACES.size() or not by_place.is_read_only():
			printerr("P13_FAIL per-task catalog ",task); quit(5); return
		for goal in City.PLACES:
			var rule: Array = by_place[goal]
			var private_here := Life.private_shift({"employment_owner":17},goal)
			# A future change to private-shift eligibility must update the
			# captured flag in both scoring and vacancy selection.
			if private_here != (goal == "cafe"):
				printerr("P13_FAIL private shift domain ",goal); quit(5); return
			var normal: Array = rule[1]
			var hired: Array = rule[2]
			if rule[0] != "%s/%s" % [goal,task] or normal != Capacity.pool(task,goal,false) or hired != Capacity.pool(task,goal,private_here):
				printerr("P13_FAIL key/pool ",task," ",goal); quit(5); return
			if not rule.is_read_only() or not normal.is_read_only() or not hired.is_read_only():
				printerr("P13_FAIL mutable nested rule ",task," ",goal); quit(5); return
			if rule[3] != (task in Life.HOME_TASKS) or rule[4] != (task in Life.DISCRETIONARY) or rule[5] != City.PLACES[goal][1]:
				printerr("P13_FAIL classification/position ",task," ",goal); quit(5); return
	print("P13_DECISION_PARITY_PASS")
	quit()
