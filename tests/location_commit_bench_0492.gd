extends SceneTree
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Session = preload("res://network_session.gd")
const Owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize(): run.call_deferred()
func pct(a:Array,p:float)->float:
	var v:=a.duplicate()
	v.sort()
	return v[maxi(0,ceili(float(v.size())*p)-1)]
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc492-location") or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	var h := Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	var async_mode:=OS.get_cmdline_user_args().has("async")
	if async_mode: h.set("async_location_commands",true)
	var request_us:Array=[]
	var durable_us:Array=[]
	var locations: Array=["clinic","market","square","cafe","bank","square","old_lobby","porch:1","square"]
	for n in range(45):
		var q:Dictionary={"key":Owner,"seq":n+1,"action":locations[n%locations.size()]}
		var t:=Time.get_ticks_usec()
		var response:Dictionary=h.request(q)
		var first:=Time.get_ticks_usec()-t
		if async_mode:
			assert(response.get("save_pending",false) and Session.acknowledgement(q,response)=="")
			while h.autosave_thread != null and h.autosave_thread.is_alive():
				OS.delay_usec(200)
			h._poll_autosave()
			var ack_started:=Time.get_ticks_usec()
			response=h.request(q)
			# Count both request/ack work on main; background elapsed separate.
			first+=Time.get_ticks_usec()-ack_started
		assert(Session.acknowledgement(q,response)=="confirmed")
		if n>=5:
			request_us.append(first)
			durable_us.append(Time.get_ticks_usec()-t)
	assert(Save.read(Host.PATH).world.players[Owner].seq==45 and h.world.npc_047.agents.size()==176)
	print("492_LOCATION_BENCH ",JSON.stringify({"mode":"async" if async_mode else "sync","n":request_us.size(),"main_response_p50_us":pct(request_us,.5),"main_response_p95_us":pct(request_us,.95),"main_response_max_us":request_us.max(),"durable_ack_p95_us":pct(durable_us,.95),"request_us":request_us,"durable_us":durable_us}))
	quit()
