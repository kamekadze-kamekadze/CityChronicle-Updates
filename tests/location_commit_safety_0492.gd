extends SceneTree
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Worker = preload("res://autosave_worker_0485.gd")
const Session = preload("res://network_session.gd")
const Owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
class SlowHost extends Host:
	var delay_ms := 300
	var fail_backup := false
	func _start_snapshot_worker(copy: Dictionary, started: int) -> bool:
		# Delay only in fixture. Real production worker still writes and validates.
		var previous:Dictionary={"version":Save.SCHEMA,"_save":committed_meta}
		var meta:Dictionary=Save.metadata(copy,previous,int(Time.get_unix_time_from_system()))
		var path:=ProjectSettings.globalize_path(PATH)
		var last:=ProjectSettings.globalize_path("user://absent-parent/backup.json" if fail_backup else LAST_PATH)
		var args: Array=[copy,meta,committed_bytes,reserved_bytes,path,last]
		autosave_thread=Thread.new()
		autosave_requested_at=Time.get_ticks_usec()
		return autosave_thread.start(func(): OS.delay_msec(delay_ms); return Worker.run.callv(args))==OK
func _initialize(): run.call_deferred()
func run():
	var args:=OS.get_cmdline_user_args()
	assert(OS.get_environment("XDG_DATA_HOME").contains("cc492-location"))
	var h:=SlowHost.new()
	if args.has("probe-old") or args.has("probe-new"):
		assert(h.start(Owner,false).is_empty())
		assert(h.world.players[Owner].seq == (1 if args.has("probe-new") else 0))
		assert(h.world.players[Owner].place == ("clinic" if args.has("probe-new") else "square"))
		assert(h.world.npc_047.agents.size()==176)
		print("PASS restart verified ",h.world.players[Owner].seq)
		quit();return
	assert(not FileAccess.file_exists(Host.PATH))
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	h.async_location_commands=true
	var cmd := {"key":Owner,"seq":1,"action":"clinic"}
	var old_cash:=float(h.world.players[Owner].cash)
	if args.has("kill-pre"): h.delay_ms=3000
	if args.has("failure"): h.fail_backup=true
	var old_bytes:=FileAccess.get_file_as_bytes(Host.PATH)
	var old_seconds:=float(h.world.seconds)
	var prior_player:Dictionary=h.world.players[Owner]
	var response:Dictionary=h.request(cmd)
	assert(response.get("save_pending",false) and Session.acknowledgement(cmd,response)=="")
	assert(prior_player.place=="square" and prior_player.seq==0)
	if args.has("kill-pre"):
		print("KILL_READY_PRE")
		OS.delay_msec(10000)
		quit(5);return
	var t:=Time.get_ticks_usec()
	var competing:Dictionary=h.request({"key":Owner,"seq":2,"action":"test_cash_30"})
	var competing_us:=Time.get_ticks_usec()-t
	assert(competing.get("save_pending",false) and h.world.players[Owner].seq==0 and h.world.players[Owner].cash==old_cash)
	assert(FileAccess.get_file_as_bytes(Host.PATH)==old_bytes)
	# Accumulated simulation time is applied, not discarded or slowed.
	h.votes[Owner]=true
	for n in 10: h.tick(.01)
	assert(is_equal_approx(h.world.seconds,old_seconds))
	h._join_autosave()
	if args.has("kill-post"):
		print("KILL_READY_POST")
		OS.delay_msec(10000)
		quit(5);return
	h.tick(.01)
	assert(is_equal_approx(h.world.seconds,old_seconds+.33))
	var final:Dictionary=h.request(cmd)
	if args.has("failure"):
		assert(Session.acknowledgement(cmd,final)=="rejected" and h.world.players[Owner].place=="square" and h.world.players[Owner].seq==0)
		assert(FileAccess.get_file_as_bytes(Host.PATH)==old_bytes)
		h.fail_backup=false
		assert(h.request(cmd).get("save_pending",false))
		h._join_autosave()
		final=h.request(cmd)
	assert(Session.acknowledgement(cmd,final)=="confirmed" and final.me.place=="clinic" and h.world.players[Owner].cash==old_cash)
	assert(Save.read(Host.PATH).world.players[Owner].seq==1 and Save.read(Host.LAST_PATH).world.players[Owner].seq==0)
	# Financial command remains the original audited synchronous path.
	var money:Dictionary=h.request({"key":Owner,"seq":2,"action":"test_cash_30"})
	assert(not money.get("save_pending",false) and money.me.cash==old_cash+1000000 and Save.read(Host.PATH).world.players[Owner].cash==old_cash+1000000)
	h.request({"key":Owner,"seq":2,"action":"test_cash_30"})
	assert(Save.read(Host.PATH).world.players[Owner].cash==old_cash+1000000)
	print("PASS safety ",args," competing main_us=",competing_us)
	quit()
