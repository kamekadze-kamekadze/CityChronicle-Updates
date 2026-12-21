extends SceneTree
const Host = preload("res://host.gd")
func summary(values: Array) -> Array:
	values.sort()
	return [roundi(values[int(values.size()/2)]), roundi(values[int(values.size()*0.95)]), values.back()]
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-NPC-HostProfile047" or FileAccess.file_exists(Host.PATH): quit(2); return
	var owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
	var h := Host.new()
	if not h.start(owner,false).is_empty(): quit(2); return
	h.request({"key":owner,"name":"Игрок","look":0,"start":1000},false)
	var w:Dictionary=h.world
	var lr: Array[int] = []
	var pr: Array[int] = []
	var makes: Array[int] = []
	for i in range(1,205):
		var minute:=450+i*5
		w.seconds=float(minute-480)/0.8 if minute>=480 else 0.
		var started:=Time.get_ticks_usec()
		h.living_city_step(minute)
		lr.append(Time.get_ticks_usec()-started)
		started=Time.get_ticks_usec()
		var p:Dictionary=h.request({"key": owner,"npc_view_047":true},false)
		pr.append(Time.get_ticks_usec()-started)
		if i%20==0:
			started=Time.get_ticks_usec()
			if not h.save(): print("FAIL save");quit(1);return
			makes.append(Time.get_ticks_usec()-started)
		if i in [20,40,60,80]: print("sample rows ",i," ",p.npc_047.size()," bytes ",JSON.stringify(p).to_utf8_buffer().size())
	print("step(req/snapshot+occasional-save excluded) us median,p95,max ",summary(lr))
	print("request(includes initial migration save; simulated loop frequency) us median,p95,max ",summary(pr))
	print("explicit save us median,p95,max ",summary(makes))
	print("PASS authoritative tick, projection and measured save profile")
	quit(0)
