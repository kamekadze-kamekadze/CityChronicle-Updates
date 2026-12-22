extends SceneTree
const Host = preload("res://host.gd")
const Worker = preload("res://autosave_worker_0485.gd")
const Save = preload("res://world_save.gd")
const Session = preload("res://network_session.gd")
const Owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const Guest := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

func _initialize():
	run.call_deferred()

func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc491-contention") or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	var h := Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	assert(not h.dirty)
	var seq := int(h.world.players[Owner].seq)+1
	var before_cash := float(h.world.players[Owner].cash)
	var before_bytes := h.committed_bytes
	var meta: Dictionary = Save.metadata(h.world,{"version":Save.SCHEMA,"_save":h.committed_meta},int(Time.get_unix_time_from_system()))
	var args := [h.world.duplicate(true),meta,before_bytes,h.reserved_bytes,ProjectSettings.globalize_path(Host.PATH),ProjectSettings.globalize_path(Host.LAST_PATH)]
	h.autosave_thread = Thread.new()
	h.autosave_requested_at = Time.get_ticks_usec()
	# A real save worker with an artificial preflight delay: deterministic overlap.
	assert(h.autosave_thread.start(func(): OS.delay_msec(300); return Worker.run.callv(args)) == OK)
	var command := {"key":Owner,"seq":seq,"action":"test_cash_30"}
	var start := Time.get_ticks_usec()
	var response: Dictionary = h.request(command)
	var elapsed := Time.get_ticks_usec()-start
	if not response.get("save_pending",false) or int(response.me.seq)!=seq-1 or h.world.players[Owner].cash!=before_cash or h.autosave_thread == null or not h.autosave_thread.is_alive() or Session.acknowledgement(command,response)!="":
		printerr("FAIL command blocked/jumped before autosave; elapsed_us=",elapsed," seq=",response.get("me",{}).get("seq",-1))
		quit(1)
		return
	h._join_autosave()
	var autosaved: Dictionary = Save.read(Host.PATH)
	assert(autosaved.status=="ok" and autosaved.world.players[Owner].cash==before_cash)
	var final: Dictionary = h.request(command)
	assert(int(final.me.seq)==seq and h.world.players[Owner].cash==before_cash+1000000 and Session.acknowledgement(command,final)=="confirmed")
	assert(Save.read(Host.PATH).world.players[Owner].cash==before_cash+1000000)
	assert(Save.read(Host.LAST_PATH).world.players[Owner].cash==before_cash)
	h.request(command)
	assert(Save.read(Host.PATH).world.players[Owner].cash==before_cash+1000000)
	# A remote guest sends its normal vote while another writer is in flight.
	h.request({"key":Guest,"name":"Гость","start":h.prices.start[0],"look":0},true)
	var remote_command := {"key":Guest,"seq":1,"action":"normal","world_epoch":h.committed_meta.epoch}
	meta = Save.metadata(h.world,{"version":Save.SCHEMA,"_save":h.committed_meta},int(Time.get_unix_time_from_system()))
	args = [h.world.duplicate(true),meta,h.committed_bytes,h.reserved_bytes,ProjectSettings.globalize_path(Host.PATH),ProjectSettings.globalize_path(Host.LAST_PATH)]
	h.autosave_thread = Thread.new()
	h.autosave_requested_at = Time.get_ticks_usec()
	assert(h.autosave_thread.start(func(): OS.delay_msec(300); return Worker.run.callv(args)) == OK)
	var remote_pending: Dictionary = h.request(remote_command,true)
	assert(remote_pending.get("save_pending",false) and Session.acknowledgement(remote_command,remote_pending)=="" and h.world.players[Guest].seq==0)
	h._join_autosave()
	var remote_final: Dictionary = h.request(remote_command,true)
	assert(Session.acknowledgement(remote_command,remote_final)=="confirmed" and Save.read(Host.PATH).world.players[Guest].seq==1)
	h.request(remote_command,true)
	assert(Save.read(Host.PATH).world.players[Guest].seq==1)
	print("PASS 0491 save contention: delayed worker 300 ms; pending-response elapsed_us=",elapsed,", local + remote retries durable, no repeated award, backup intact")
	quit()
