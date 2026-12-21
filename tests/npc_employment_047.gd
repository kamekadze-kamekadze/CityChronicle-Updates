extends SceneTree
const NPC = preload("res://npc_life_047.gd")
const Jobs = preload("res://npc_employment_047.gd")
var errors := 0
func ok(condition: bool, detail: String):
	if not condition: errors += 1; print("FAIL ",detail)
func _initialize():
	var world := {"players":{},"estate":{}}
	NPC.ensure(world,480,2)
	var a: Dictionary = world.npc_047.agents["0"]
	a.work = ""
	a.job = "В поиске работы"
	a.place = "bakery"
	a.skills = {"craft":35,"service":70}
	a.interest = "hike"
	Jobs.tick(world,510,{"work_closed":["cafe"]})
	ok(a.career_key == "courier" and a.work == "bakery","nearby role matches ability, schedule and interests")
	ok(a.get("career_xp",0) == 0,"mere acceptance gives no XP")
	a.paid_day = 1
	Jobs.record_work(a,1940)
	Jobs.record_work(a,1941)
	ok(a.career_xp in [2,3],"successful shift grows skills once")
	var contract := {"start":480,"end":900,"days":31}
	Jobs.tick(world,2010,{"resident_contracts":{"0":{"owner":4,"contract":contract}}})
	ok(a.employment_owner == 4 and a.work == "cafe" and a.job == "Бариста","existing authoritative private contract takes precedence")
	a.task = "work"
	Jobs.tick(world,2015,{})
	ok(a.work == "" and a.task != "work" and a.get("search_after",0) > 2015,"loss of work re-enters job search without immediate reassignment")
	ok(Jobs.valid_agent(a),"stable job fields validate")
	if errors == 0: print("PASS autonomous city hiring, skill thresholds, actual-work XP and private contract transitions")
	quit(errors)
