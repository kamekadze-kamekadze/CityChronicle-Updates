extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const Session=preload("res://network_session.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize():run.call_deferred()
func staged(h, action:String)->Dictionary:
	var prior:=int(h.world.players[Owner].seq)
	var cmd:Dictionary={"key":Owner,"seq":prior+1,"action":action}
	var r:Dictionary=h.request(cmd)
	assert(r.get("save_pending",false) and Session.acknowledgement(cmd,r)=="" and h.world.players[Owner].seq==prior)
	h._join_autosave()
	var final:Dictionary=h.request(cmd)
	assert(Session.acknowledgement(cmd,final)=="confirmed" and Save.read(Host.PATH).world.players[Owner].seq==prior+1)
	return final.me
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("cc492-location") and not FileAccess.file_exists(Host.PATH))
	var h:=Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	h.async_location_commands=true
	var prior:Dictionary=h.world.players[Owner]
	var cash:float=prior.cash
	prior.room=6
	prior.finish=1
	prior.place="home"
	prior.return_room=1
	prior.return_finish=0
	h.history["1"]={"fixture":"apartment undo"}
	assert(h.save())
	# Choose an actual open approach cell by the existing route grid.
	var target:Vector2i=h.roads.nearest(Vector2(0,2))
	var cmd:Dictionary={"key":Owner,"seq":1,"action":"go:%d:%d"%[target.x,target.y]}
	var response:Dictionary=h.request(cmd)
	assert(response.get("save_pending",false))
	assert(h.history.has("1") and prior.place=="home" and prior.room==6 and prior.has("return_room"))
	h._join_autosave()
	var final:Dictionary=h.request(cmd)
	assert(Session.acknowledgement(cmd,final)=="confirmed")
	assert(final.me.room==1 and final.me.finish==0 and not final.me.has("return_room") and not h.history.has("1"))
	assert(Save.read(Host.LAST_PATH).world.players[Owner].room==6)
	assert(staged(h,"cafe").place=="cafe")
	assert(staged(h,"commercial:enter:41:0").commercial_inside==41)
	assert(not staged(h,"commercial:leave:41:0").has("commercial_inside"))
	assert(staged(h,"commercial:enter:41:0").commercial_inside==41)
	assert(not staged(h,"go:%d:%d"%[target.x,target.y]).has("commercial_inside"))
	assert(staged(h,"west_bus").place=="west_bus")
	assert(staged(h,"ride").place=="east_exit")
	# Real save/exit barrier completes the outstanding candidate before teardown.
	cmd={"key":Owner,"seq":int(h.world.players[Owner].seq)+1,"action":"clinic"}
	assert(h.request(cmd).get("save_pending",false))
	assert(h.save())
	h=null
	var restarted:=Host.new()
	assert(restarted.start(Owner,false).is_empty())
	assert(restarted.world.players[Owner].seq==cmd.seq and restarted.world.players[Owner].place=="clinic")
	assert(restarted.world.players[Owner].cash==cash and restarted.world.npc_047.agents.size()==176)
	print("PASS apartment history, commercial enter/leave, go, bus, durable exit/restart")
	quit()
