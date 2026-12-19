extends RefCounted
## Read-only city indicators from actual resident schedules; no changes to existing price tables.
const Residents = preload("res://residents.gd")
const Career = preload("res://career_045.gd")
var cached_day := -1
var resident_jobs: Dictionary = {}
var workers := 0

func snapshot(minute: int, players: Dictionary) -> Dictionary:
	var day := int(minute / 1440)
	if cached_day != day:
		cached_day = day
		workers = 0
		resident_jobs.clear()
		for id in range(Residents.COUNT):
			var row = Residents.citizen(id)
			if row[1] == "": continue
			workers += 1
			var workplace: String = row[1]
			resident_jobs[workplace] = int(resident_jobs.get(workplace, 0)) + 1
	var employed := 0
	for p in players.values():
		var value = p.get("career_045", {})
		if value is Dictionary and Career.JOBS.has(value.get("job")): employed += 1
	return {"residents": Residents.COUNT, "assigned": workers, "district_jobs":resident_jobs, "player_jobs":employed}
