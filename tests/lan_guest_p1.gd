extends SceneTree
## Fresh, isolated data dir per delay. No hardware, rendering or FPS claims.
const Host = preload("res://host.gd")
const Worker = preload("res://autosave_worker_0485.gd")
const Save = preload("res://world_save.gd")
const Session = preload("res://network_session.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const SECOND = "cccccccccccccccccccccccccccccccccccccccccccccccc"
const THIRD = "dddddddddddddddddddddddddddddddddddddddddddddddd"
class FaultHost extends Host:
	var fail_primary := false
	func write_world_file(path, bytes):
		if fail_primary and path == PATH: return false
		return super.write_world_file(path, bytes)

func _initialize():
	run.call_deferred()

func fail(what):
	printerr("FAIL ", what)
	quit(1)

func join_q(h,key):
	return {"key":key,"name":"Guest","look":0,"start":h.prices.start[0]}

func start_worker(h,delay_ms):
	var meta: Dictionary = Save.metadata(h.world, {"version":Save.SCHEMA,"_save":h.committed_meta}, int(Time.get_unix_time_from_system()))
	var args := [h.world.duplicate(true),meta,h.committed_bytes,h.reserved_bytes,ProjectSettings.globalize_path(Host.PATH),ProjectSettings.globalize_path(Host.LAST_PATH)]
	h.autosave_thread = Thread.new()
	h.autosave_requested_at = Time.get_ticks_usec()
	return h.autosave_thread.start(func(): OS.delay_msec(delay_ms); return Worker.run.callv(args)) == OK

func run():
	var delay_ms := int(OS.get_environment("CC_WRITER_MS"))
	if not delay_ms in [50,350,1000,3000] or DisplayServer.get_name() != "headless" or not OS.get_environment("XDG_DATA_HOME").contains("/cc-p1-lan-") or FileAccess.file_exists(Host.PATH):
		fail("Use a fresh isolated directory and an allowed delay"); return
	var h := FaultHost.new()
	if h.start(OWNER,false) != "" or not Session.valid_snapshot(h.request(join_q(h,OWNER))):
		fail("Initialization"); return
	h.votes[OWNER] = true
	var keycash = h.world.players[OWNER].cash
	var original_meta = h.committed_meta.duplicate(true)
	if not start_worker(h, delay_ms): fail("Start writer"); return
	var start := Time.get_ticks_usec()
	var response: Dictionary = h.request(join_q(h,GUEST), true)
	var elapsed := Time.get_ticks_usec() - start
	var waited := int(h.autosave_diagnostics.save_main_thread_wait)
	if OS.get_environment("CC_P1_BASELINE") == "1":
		if not Session.valid_snapshot(response) or not Save.read(Host.PATH).world.players.has(GUEST):
			fail("Baseline did not durably admit"); return
		print("BASELINE ", JSON.stringify({"delay_ms":delay_ms,"first_handler_us":elapsed,"writer_wait_us":waited})); quit(); return
	if not response.get("join_pending",false) or Session.valid_snapshot(response) or h.autosave_thread == null or not h.autosave_thread.is_alive():
		fail("First join waited for writer or prematurely ACKed; handler_us=%d writer_wait_us=%d" % [elapsed,waited]); return
	if not h.request(join_q(h,SECOND),true).get("join_pending",false) or not h.request(join_q(h,GUEST),true).get("join_pending",false) or h.online.size()!=1 or h.world.players.size()!=1 or not h.votes.has(OWNER) or h.committed_meta!=original_meta:
		fail("Contending registrations changed state"); return
	if not h.request({"key":SECOND,"resume":true},true).has("error") or not h.request({"key":SECOND,"seq":1},true).has("error"):
		fail("Unknown resume/seq must not create an account"); return
	while h.autosave_thread != null:
		h._poll_autosave()
		OS.delay_msec(1)
	if Save.read(Host.PATH).world.players.size()!=1: fail("Old worker persisted guest prematurely"); return
	var before = h.committed_meta.duplicate(true)
	h.fail_primary = true
	h.dirty = true # a previous unrelated unsaved mutation must remain marked dirty.
	var failed:Dictionary = h.request(join_q(h,GUEST),true)
	if not failed.has("error") or failed.has("me") or h.online.has(GUEST) or h.world.players.has(GUEST) or not h.votes.has(OWNER) or not h.dirty or h.committed_meta!=before or Save.read(Host.PATH).world.players.size()!=1:
		fail("Registration write failure did not roll back"); return
	h.fail_primary = false
	start = Time.get_ticks_usec()
	var success:Dictionary = h.request(join_q(h,GUEST),true)
	var commit_us := Time.get_ticks_usec()-start
	var retry:Dictionary = h.request(join_q(h,GUEST),true)
	var second:Dictionary = h.request(join_q(h,SECOND),true)
	var disk = Save.read(Host.PATH)
	if not Session.valid_snapshot(success) or not Session.valid_snapshot(second) or retry.me.id!=success.me.id or second.me.id==success.me.id or disk.status!="ok" or disk.world.players.size()!=3 or disk.world.players[OWNER].cash!=keycash or disk.world.players[GUEST].cash!=success.me.cash or disk.world.players[GUEST].seq!=0 or disk.world.npc_047.agents.size()!=176:
		fail("Durable retry/identities/capital"); return
	var reopened := Host.new()
	if reopened.start(OWNER,false)!="" or not Session.valid_snapshot(reopened.request({"key":GUEST,"resume":true},true)) or reopened.world.players.size()!=3:
		fail("Restart/resume"); return
	print("PASS LAN_P1 ",JSON.stringify({"delay_ms":delay_ms,"first_handler_us":elapsed,"writer_wait_us":waited,"idle_commit_handler_us":commit_us,"durable_players":disk.world.players.size(),"residents":disk.world.npc_047.agents.size()}))
	quit()
