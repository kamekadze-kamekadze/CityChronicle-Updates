extends RefCounted
## City jobs use existing career names and venues. Their NPC pay remains the
## existing per-shift city formula; this module only places job seekers.
const Career = preload("res://career_045.gd")
const City = preload("res://city.gd")
const POSITIONS := {
	"barista":{"place":"cafe","skill":"service","minimum":28,"capacity":15,"start":480,"end":960,"interest":"food"},
	"courier":{"place":"bakery","skill":"service","minimum":23,"capacity":26,"start":450,"end":900,"interest":"hike"},
	"clerk":{"place":"market","skill":"service","minimum":25,"capacity":35,"start":540,"end":1020,"interest":"food"},
	"office":{"place":"bank","skill":"craft","minimum":40,"capacity":36,"start":540,"end":1020,"interest":"art"},
	"cleaner":{"place":"square","skill":"craft","minimum":0,"capacity":32,"start":630,"end":1050,"interest":"hike"},
}
const SEARCH_INTERVAL := 30

static func valid_agent(actor: Dictionary) -> bool:
	for key in ["search_after","employment_owner","career_xp","career_paid_day","since_unemployed","cafe_job_retry","cafe_xp"]:
		if not actor.has(key): continue
		var n = actor[key]
		if not (n is int or n is float) or not is_finite(n) or n != int(n) or n < 0 or n > (1000 if key in ["career_xp","cafe_xp"] else 9007199254740000): return false
	return str(actor.get("career_key","")).is_empty() or POSITIONS.has(actor.career_key)

static func candidate_job(actor: Dictionary, rules: Dictionary, occupied: Dictionary, closed: Array) -> String:
	var position: Vector2 = City.PLACES.get(actor.get("place","square"),City.PLACES.square)[1]
	var best := ""
	var score := -10000
	for key in POSITIONS:
		var job: Dictionary = POSITIONS[key]
		if job.place in closed or int(occupied.get(job.place,0)) >= int(job.capacity): continue
		var skill := int(actor.skills.get(job.skill,0))
		if skill < int(job.minimum): continue
		var rate := 140 + 2 * int(actor.skills.craft)
		var schedule := 15 - mini(15,absi(int(actor.schedule.start)-int(job.start)) / 12)
		var opportunity := rate / 12 + skill / 2 + schedule
		if job.interest == actor.interest: opportunity += 14
		opportunity -= int(position.distance_to(City.PLACES[job.place][1]) / 2.5)
		var route = rules.get("route_minutes_for")
		if route is Callable and route.is_valid():
			var minutes := int(route.call(str(actor.place),str(job.place),int(actor.id)))
			if minutes < 0: continue
			opportunity -= mini(24,minutes / 3)
		if opportunity > score:
			score = opportunity
			best = key
	return best

static func tick(world: Dictionary, minute: int, rules: Dictionary) -> bool:
	var state: Dictionary = world.get("npc_047",{})
	if state.is_empty(): return false
	var agents: Dictionary = state.agents
	var occupants := {}
	var contract_residents: Dictionary = rules.get("resident_contracts",{})
	var closed: Array = rules.get("work_closed",[])
	var changed := false
	var appointment_batch := int(state.get("city_search_tick",-1)) < int(minute / SEARCH_INTERVAL)
	if appointment_batch: state.city_search_tick = int(minute / SEARCH_INTERVAL)
	for key in agents:
		var a: Dictionary = agents[key]
		var assignment: Dictionary = contract_residents.get(key,{})
		var former := int(a.get("employment_owner",0))
		if not assignment.is_empty():
			var contract: Dictionary = assignment.contract
			var owner_id := int(assignment.owner)
			if former != owner_id or a.schedule.start != contract.start or a.schedule.end != contract.end or a.schedule.days != contract.days:
				a.employment_owner = owner_id
				a.career_key = "barista"
				a.work = "cafe"
				a.job = Career.JOBS.barista.name
				for dest in ["start","end","days"]: a.schedule[dest] = int(contract[dest])
				changed = true
			continue
		if former > 0 or (a.work in closed and a.task != "work"):
			a.erase("employment_owner")
			a.career_key = ""
			a.work = ""
			a.job = "В поиске работы"
			a.since_unemployed = minute
			a.search_after = minute + 75 + int(a.id) % 30
			if former > 0 and a.task == "work":
				a.task = "rest"
				a.phase = "active"
				a.is_inside = false
				a.until = minute
				a.worked_minutes = 0
			changed = true
		elif not str(a.work).is_empty():
			occupants[a.work] = int(occupants.get(a.work,0)) + 1
	if not appointment_batch: return changed
	var reserved: Dictionary = rules.get("resident_applicants",{})
	for key in agents:
		var a: Dictionary = agents[key]
		if a.work != "" or a.task == "household" or reserved.has(key) or minute < int(a.get("search_after",0)): continue
		var job := candidate_job(a,rules,occupants,closed)
		if job.is_empty():
			a.search_after = minute + 90 + int(a.id) % 30
			continue
		var slot: Dictionary = POSITIONS[job]
		a.career_key = job
		a.work = slot.place
		a.job = Career.JOBS[job].name
		a.schedule.start = int(slot.start) + (int(a.id) % 9 - 4) * 5
		a.schedule.end = int(slot.end) + (int(a.id) % 9 - 4) * 5
		occupants[a.work] = int(occupants.get(a.work,0)) + 1
		a.erase("search_after")
		changed = true
	return changed

static func record_work(actor: Dictionary, minute: int) -> void:
	var score := int(actor.get("career_xp",0))
	var day := int(actor.get("paid_day",-1))
	if day < 0 or day <= int(actor.get("career_paid_day",-1)) or int(actor.get("employment_owner",0)) > 0: return
	actor.career_paid_day = day
	actor.career_xp = mini(1000,score+2+int(actor.traits.ambitious >= 65))
	if score / 12 < int(actor.career_xp) / 12:
		actor.skills.service = mini(100,int(actor.skills.service)+1)
