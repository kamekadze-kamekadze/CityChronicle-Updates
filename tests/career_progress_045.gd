extends SceneTree
const C = preload("res://career_045.gd")
var fails := 0

func check(ok: bool, label: String):
	if not ok:
		fails += 1
		print("FAIL ", label)

func _initialize():
	var p := {"cash":1000, "energy":100, "place":"cafe", "shift":false}
	C.apply(p, "career:study:barista", 480)
	check(p.cash == 1000 and C.profile(p).study.is_empty(), "study rejects no experience")
	C.apply(p, "career:hire:barista", 480)
	C.apply(p, "career:start", 480)
	C.apply(p, "career:quit", 481)
	check(C.profile(p).job == "barista", "cannot quit an active shift")
	C.apply(p, "career:break", 481)
	C.apply(p, "career:task:0", 484)
	check(C.profile(p).active.step == 0, "break prevents task")
	C.apply(p, "career:task:0", 486)
	C.apply(p, "career:task:1", 495)
	check(C.profile(p).xp.barista == 8, "eligible experience")
	var before := int(p.cash)
	C.apply(p, "career:study:barista", 496)
	C.apply(p, "career:study:barista", 497)
	check(p.cash == before - C.COURSE_COST, "course billed once")
	C.apply(p, "career:graduate", 496 + C.COURSE_TIME - 1)
	check(not C.profile(p).certificates.has("barista"), "no early certificate")
	C.apply(p, "career:graduate", 496 + C.COURSE_TIME)
	check(C.profile(p).certificates.barista, "certificate on due minute")
	var count := int(C.profile(p).history.size())
	C.apply(p, "career:graduate", 496 + C.COURSE_TIME + 1)
	check(C.profile(p).history.size() == count, "no duplicate graduation")
	for rank in range(5):
		p.career_045.xp.barista = rank * 20
		check(C.level(p, "barista") == rank, "career rank %d" % rank)
		check(C.pay(p, "barista") == 1200 + rank * 75, "career wage %d" % rank)
	p.career_045.certificates.erase("barista")
	check(C.level(p, "barista") == 1, "education gates upper ranks")
	C.apply(p, "career:quit", 800)
	check(C.profile(p).job.is_empty(), "can quit outside active shift")
	C.apply(p, "career:hire:office", 800)
	p.place = "bank"
	C.apply(p, "career:start", 800)
	check(C.profile(p).active.is_empty(), "hiring again cannot bypass daily payout cap")
	if not fails: print("PASS career progression 0.4.5")
	quit(fails)
