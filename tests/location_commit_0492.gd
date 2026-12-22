extends SceneTree
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Session = preload("res://network_session.gd")
const Owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize(): run.call_deferred()
func require(ok:bool, label:String) -> bool:
	if not ok: printerr("FAIL: ",label); quit(1)
	return ok
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc492-location") or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	var h := Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	# This property may be absent on the old release. In that case the response remains synchronous.
	if h.get("async_location_commands") != null: h.set("async_location_commands",true)
	var before:int=int(h.world.players[Owner].seq)
	var cmd := {"key":Owner,"seq":before+1,"action":"clinic"}
	var started:=Time.get_ticks_usec()
	var response:Dictionary=h.request(cmd)
	var cost:=Time.get_ticks_usec()-started
	print("492 first response_us=",cost," pending=",response.get("save_pending",false))
	if not require(response.get("save_pending",false) and Session.acknowledgement(cmd,response)=="" and int(h.world.players[Owner].seq)==before,"old sequence visible until durable commit"): return
	if not require(h.world.players[Owner].place=="square","old world visible"): return
	h._join_autosave()
	var final:Dictionary=h.request(cmd)
	if not require(Session.acknowledgement(cmd,final)=="confirmed" and final.me.place=="clinic","confirm after commit"):return
	var committed:Dictionary=Save.read(Host.PATH)
	if not require(committed.status=="ok" and int(committed.world.players[Owner].seq)==before+1 and committed.world.players[Owner].place=="clinic","durable primary matches ack"):return
	if not require(Save.read(Host.LAST_PATH).world.players[Owner].place=="square","backup before transition"):return
	h.request(cmd)
	if not require(int(Save.read(Host.PATH).world.players[Owner].seq)==before+1,"retry no duplicate"):return
	print("PASS 0492 async local location commit")
	quit()
