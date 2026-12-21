extends SceneTree
const Host = preload("res://host.gd")
const K = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const G = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var host
func _initialize():
	if not ProjectSettings.get_setting("application/config/name").begins_with("CityChronicle-QA-") or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	run.call_deferred()
func act(a: String):
	return host.request({"key":K,"action":a,"seq":int(host.world.players[K].seq)+1})
func median(sorted: Array[float]) -> float:
	sorted.sort()
	return sorted[sorted.size()/2]
func run():
	host = Host.new()
	host.start(K,false)
	host.request({"key":K,"start":1000,"look":0})
	host.request({"key":G,"start":500,"look":1})
	var p = host.world.players[K]
	p.cash = 10000
	p.place = "cafe"
	p.household = {"id":"1","fund":0,"due":0,"other":{"name":"Друг","cash":10},"children":[],"memory":[]}
	if ResourceLoader.exists("res://commercial_0461.gd"): act("commercial:rent:41:0")
	act("business:open")
	act("business:stock")
	act("career:hire:barista")
	act("career:start")
	act("career:task:0")
	host.world.seconds += 24
	if not host.save():
		print("FAIL seed")
		quit(3)
		return
	var baseline: Dictionary = host.world.duplicate(true)
	var out: Dictionary = {}
	for item in [["salary","career:task:1",1200],["transfer","finance:transfer:2:200",-200],["family","family:deposit",-100],["business","business:run",750]]:
		var times: Array[float] = []
		for i in range(35):
			host.world = baseline.duplicate(true)
			var before = host.world.players[K].cash
			var t := Time.get_ticks_usec()
			var reply = act(item[1])
			var took := (Time.get_ticks_usec()-t) / 1000.0
			if reply.has("rejected_seq") or reply.has("error") or host.world.players[K].cash != before + item[2]:
				print("FAIL ", item[0], " ", reply.get("error", reply.get("me", {}).get("msg", "")))
				quit(4)
				return
			if i >= 5: times.append(took)
		out[item[0]] = median(times)
	var saves: Array[float] = []
	var loads: Array[float] = []
	for i in range(35):
		var t := Time.get_ticks_usec()
		host.world.players[K].msg = str(i)
		if not host.save(): quit(5); return
		if i >= 5: saves.append((Time.get_ticks_usec()-t)/1000.0)
		t = Time.get_ticks_usec()
		var r = Host.new()
		if r.start(K,false) != "": quit(6); return
		if i >= 5: loads.append((Time.get_ticks_usec()-t)/1000.0)
	out.save_ms = median(saves)
	out.load_ms = median(loads)
	print("ECONPROFILE " + JSON.stringify(out))
	quit()
