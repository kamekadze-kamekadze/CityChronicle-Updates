extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const Worker=preload("res://autosave_worker_0485.gd")
const Session=preload("res://network_session.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
class DelayedHost extends Host:
	var fail:=false
	func _start_snapshot_worker(copy:Dictionary, started:int)->bool:
		var meta:Dictionary=Save.metadata(copy,{"version":Save.SCHEMA,"_save":committed_meta},int(Time.get_unix_time_from_system()))
		var args:Array=[copy,meta,committed_bytes,reserved_bytes,ProjectSettings.globalize_path(PATH),ProjectSettings.globalize_path("user://missing/last.json" if fail else LAST_PATH)]
		autosave_thread=Thread.new()
		autosave_requested_at=Time.get_ticks_usec()
		return autosave_thread.start(func(): OS.delay_msec(80); return Worker.run.callv(args))==OK
func _initialize(): run.call_deferred()
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("cc494-domestic") and not FileAccess.file_exists(Host.PATH))
	var h:=DelayedHost.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[2],"look":0})
	h.world.players[Owner].place="home"
	h.world.players[Owner].room=1
	h.world.players[Owner].stock=0
	assert(h.save())
	h.async_location_commands=true
	var old:Dictionary=h.world.players[Owner].duplicate(true)
	var bytes:=FileAccess.get_file_as_bytes(Host.PATH)
	var command:={"key":Owner,"seq":1,"action":"cook"}
	h.fail=true
	var reply:Dictionary=h.request(command)
	assert(reply.get("save_pending",false))
	assert(h.world.players[Owner]==old and FileAccess.get_file_as_bytes(Host.PATH)==bytes)
	h.tick(.05)
	assert(h.request({"key":Owner,"seq":2,"action":"home_light"}).get("save_pending",false))
	h._join_autosave()
	assert(Session.acknowledgement(command,h.request(command))=="rejected")
	assert(h.world.players[Owner]==old and FileAccess.get_file_as_bytes(Host.PATH)==bytes)
	h.fail=false
	assert(h.request(command).get("save_pending",false))
	h._join_autosave()
	reply=h.request(command)
	assert(Session.acknowledgement(command,reply)=="confirmed")
	var durable:Dictionary=Save.read(Host.PATH).world.players[Owner]
	assert(durable.cash==old.cash-h.prices.cook and durable.stock==2 and durable.seq==1)
	assert(h.request(command).me.cash==durable.cash)
	var ledger:Array=Save.read(Host.PATH).world.players[Owner].finance_045.history
	assert(ledger.size()==1 and ledger[0].amount==h.prices.cook and ledger[0].type=="expense:other" and ledger[0].result=="ok")
	var next:={"key":Owner,"seq":2,"action":"home_light"}
	assert(h.request(next).get("save_pending",false))
	h._join_autosave()
	assert(Session.acknowledgement(next,h.request(next))=="confirmed")
	assert(Save.read(Host.PATH).world.players[Owner].lighting==1)
	assert(h.autosave_diagnostics.domestic_completed==2 and h.autosave_diagnostics.domestic_errors==1)
	# Remote and direct financial actions retain synchronous protocol.
	assert(not h._can_stage_location(Owner,"cook",true))
	assert(not h._can_stage_location(Owner,"finance:deposit:1",false))
	assert(h.world.npc_047.agents.size()==176)
	print("PASS 0494 domestic durable commit rollback/idempotence/remote guards")
	quit()
