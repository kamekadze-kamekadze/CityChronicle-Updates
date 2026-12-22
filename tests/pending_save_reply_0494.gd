extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const Worker=preload("res://autosave_worker_0485.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
class DelayedHost extends Host:
	func _start_snapshot_worker(copy:Dictionary, started:int)->bool:
		var meta:Dictionary=Save.metadata(copy,{"version":Save.SCHEMA,"_save":committed_meta},int(Time.get_unix_time_from_system()))
		var args:Array=[copy,meta,committed_bytes,reserved_bytes,ProjectSettings.globalize_path(PATH),ProjectSettings.globalize_path(LAST_PATH)]
		autosave_thread=Thread.new()
		autosave_requested_at=Time.get_ticks_usec()
		return autosave_thread.start(func(): OS.delay_msec(4000); return Worker.run.callv(args))==OK
func _initialize():run.call_deferred()
func pct(v:Array,p:float)->int:
	v.sort()
	return v[ceili(v.size()*p)-1]
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("cc494-pending") and not FileAccess.file_exists(Host.PATH))
	var h:=DelayedHost.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[2],"look":0})
	assert(h.request_autosave())
	var before:Dictionary=h.world.players[Owner].duplicate(true)
	var synchronous:Array=[]
	var fast:Array=[]
	var cmd:={"key":Owner,"seq":1,"action":"clinic","npc_view_047":true}
	for i in 40:
		h.async_location_commands=false
		var t:=Time.get_ticks_usec()
		var reply:Dictionary=h.request(cmd)
		var baseline:=Time.get_ticks_usec()-t
		assert(reply.get("save_pending",false) and reply.has("npc_047") and reply.me.seq==0)
		h.async_location_commands=true
		t=Time.get_ticks_usec()
		reply=h.request(cmd)
		var candidate:=Time.get_ticks_usec()-t
		assert(reply.get("save_pending",false) and not reply.has("npc_047") and reply.me.seq==0)
		if i>=5: synchronous.append(baseline);fast.append(candidate)
	assert(h.world.players[Owner]==before)
	h._join_autosave()
	var durable:Dictionary=Save.read(Host.PATH).world.players[Owner]
	assert(durable.seq==before.seq and durable.place==before.place and durable.cash==before.cash)
	print("PENDING0494 ",JSON.stringify({"samples":fast.size(),"base_p50_us":pct(synchronous,.5),"base_p95_us":pct(synchronous,.95),"fast_p50_us":pct(fast,.5),"fast_p95_us":pct(fast,.95)}))
	quit()
