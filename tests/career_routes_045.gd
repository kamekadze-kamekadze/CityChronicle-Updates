extends SceneTree
const Career = preload("res://career_045.gd")
var failed := 0

func check(ok: bool, label: String):
	if not ok:
		failed += 1
		print("FAIL ", label)

func _initialize():
	for id in ["barista", "courier", "clerk", "office", "cleaner"]:
		var row: Dictionary = Career.JOBS[id]
		var p := {"cash":1000, "energy":100, "place":"street", "shift":false}
		var before := p.duplicate(true)
		check(Career.level(p, id) == 0 and p == before, id + " legacy profile read does not mutate")
		Career.apply(p, "career:hire:" + id, 480)
		p.place = row.steps[0][0]
		Career.apply(p, "career:start", 480)
		for i in range(row.steps.size()):
			var clock := 480 + 16 * (i + 1)
			p.place = "street"
			Career.apply(p, "career:task:" + str(i), clock)
			check(p.career_045.active.get("step", -1) == i, id + " rejects wrong location")
			p.place = row.steps[i][0]
			Career.apply(p, "career:task:" + str(i), clock)
			Career.apply(p, "career:task:" + str(i), clock)
		check(p.cash == 1000 + row.base and p.career_045.xp[id] == 8 and p.energy == 80, id + " exact reward/XP, once")
		p.place = row.steps[0][0]
		Career.apply(p, "career:start", 560)
		check(p.career_045.active.is_empty(), id + " second shift disallowed")
		var restored: Dictionary = JSON.parse_string(JSON.stringify(p))
		check(Career.pay(restored, id) == Career.pay(p, id), id + " persisted profile")
	var bad := {"career_045": {"active": "bad"}, "cash":1000, "energy":100, "place":"square"}
	check(Career.level(bad, "clerk") == 0, "malformed optional state does not break view")
	Career.apply(bad, "career:hire:clerk", 480)
	check(Career.profile(bad).get("job") == "clerk", "malformed optional state can recover")
	if not failed: print("PASS five career routes 0.4.5")
	quit(failed)
