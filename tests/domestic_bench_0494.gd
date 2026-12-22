extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize():run.call_deferred()
func pct(v:Array,p:float)->float:
	v.sort()
	return v[ceili(v.size()*p)-1]
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("cc494-domestic-bench") and not FileAccess.file_exists(Host.PATH))
	var h:=Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[2],"look":0})
	h.world.players[Owner].place="home"
	h.world.players[Owner].room=1
	assert(h.save())
	var asynchronous:=OS.get_cmdline_user_args().has("async")
	h.async_location_commands=asynchronous
	var times:Array=[]
	var total:Array=[]
	for i in 26:
		var command:={"key":Owner,"seq":i+1,"action":["home_light","wash","nap","flat:1:0:do:watch"][i%4]}
		var t:=Time.get_ticks_usec()
		var answer:Dictionary=h.request(command)
		var submit:=Time.get_ticks_usec()-t
		if asynchronous:
			assert(answer.get("save_pending",false))
			h._join_autosave()
			answer=h.request(command)
		var elapsed:=Time.get_ticks_usec()-t
		assert(answer.me.seq==i+1 and Save.read(Host.PATH).world.players[Owner].seq==i+1)
		if i>=2:times.append(submit);total.append(elapsed)
	print("DOMESTIC0494 ",JSON.stringify({"async":asynchronous,"samples":times.size(),"main_p50_us":pct(times,.5),"main_p95_us":pct(times,.95),"durable_p50_us":pct(total,.5),"durable_p95_us":pct(total,.95)}))
	quit()
