extends RefCounted
## Read-only city indicators from actual resident schedules; no changes to existing price tables.
const Residents = preload("res://residents.gd")
const Business = preload("res://business_045.gd")
const Career = preload("res://career_045.gd")
var cached_day := -1
var resident_jobs: Dictionary = {}
var workers := 0
var cafe_demand := 0

func daily(minute: int):
	var day := int(minute / 1440)
	if cached_day != day:
		cached_day = day
		workers = 0
		cafe_demand = 0
		resident_jobs.clear()
		for id in range(Residents.COUNT):
			var row = Residents.citizen(id)
			if Residents.schedule(id, day * 1440 + 828)[0] == "cafe": cafe_demand += 1
			if row[1] == "": continue
			workers += 1
			var workplace: String = row[1]
			resident_jobs[workplace] = int(resident_jobs.get(workplace, 0)) + 1
func cafe_modifier(minute: int, players: Dictionary) -> int:
	daily(minute)
	# Opening day uses the list price. Later supply is the number of licensed
	# counters; each serves one batch and demand is taken from actual schedules.
	if cached_day == 0: return 0
	var counters := 0
	for p in players.values():
		if not Business.book(p).is_empty(): counters += 1
	return clampi(int((cafe_demand - maxi(1, counters) * 40) / 4), -10, 10)

func snapshot(minute: int, players: Dictionary) -> Dictionary:
	daily(minute)
	var employed := 0
	for p in players.values():
		var value = p.get("career_045", {})
		if value is Dictionary and Career.JOBS.has(value.get("job")): employed += 1
	return {"residents": Residents.COUNT, "assigned": workers, "district_jobs":resident_jobs, "player_jobs":employed, "unassigned":Residents.COUNT - workers, "cafe_demand":cafe_demand}
