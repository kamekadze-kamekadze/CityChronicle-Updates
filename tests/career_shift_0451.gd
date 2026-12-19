extends SceneTree
const C = preload("res://career_045.gd")
var failures := 0
func check(ok, why):
	if not ok:
		print("FAIL ", why)
		failures += 1
func _initialize():
	var p := {"cash":500,"place":"cafe","energy":100,"style":[1,2,1,2,1,0,0,31]}
	var wardrobe: Array = p.style.duplicate()
	C.apply(p,"career:hire:barista",480)
	check(C.work_uniform(p,480) == "", "hiring does not replace civilian clothing")
	C.apply(p,"career:start",480)
	check(C.work_uniform(p,480) == "barista", "shift selects uniform")
	C.apply(p,"career:cancel",485)
	check(C.work_uniform(p,485) == "" and p.cash == 500 and p.style == wardrobe, "cancellation restores style without wages")
	C.apply(p,"career:start",490)
	check(C.work_uniform(p,490) == "barista", "restarting an unpaid shift is allowed")
	C.apply(p,"career:quit",1081)
	check(C.profile(p).job == "" and C.work_uniform(p,1081) == "", "expired shift does not obstruct quitting")
	C.apply(p,"career:hire:courier",1920)
	p.place = "bakery"
	C.apply(p,"career:start",1920)
	p = JSON.parse_string(JSON.stringify(p))
	check(C.work_uniform(p,1920) == "courier" and p.style.map(func(i): return int(i)) == wardrobe, "restart resumes new role without replacing wardrobe")
	if failures == 0: print("PASS career shift 0.4.5.1")
	quit(failures)
