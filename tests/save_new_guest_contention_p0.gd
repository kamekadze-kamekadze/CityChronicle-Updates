extends SceneTree
## Diagnostic only: deterministic overlap with a deliberately delayed real writer.
## Does not open a TCP socket or touch a player's saved world.
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Worker = preload("res://autosave_worker_0485.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const CONTROL := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const GUEST := "cccccccccccccccccccccccccccccccccccccccccccccccc"
const DELAY_MS := 350
class DelayedHost extends Host:
	func _start_snapshot_worker(copy: Dictionary, started: int) -> bool:
		var meta: Dictionary = Save.metadata(copy, {"version": Save.SCHEMA, "_save": committed_meta}, int(Time.get_unix_time_from_system()))
		var args: Array = [copy, meta, committed_bytes, reserved_bytes, ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(LAST_PATH)]
		autosave_thread = Thread.new()
		autosave_requested_at = Time.get_ticks_usec()
		var result := autosave_thread.start(func(): OS.delay_msec(350); return Worker.run.callv(args))
		if result != OK:
			autosave_thread = null
			return false
		return true

func _initialize() -> void:
	run.call_deferred()

func fail(reason: String) -> void:
	printerr("P0_SAVE_FAIL ", reason)
	quit(1)

func run() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_environment("XDG_DATA_HOME").contains("cc-p0-save-") or FileAccess.file_exists(Host.PATH):
		fail("Use a new isolated headless XDG data directory")
		return
	var h := DelayedHost.new()
	if not h.start(OWNER,false).is_empty():
		fail("Host start")
		return
	h.request({"key":OWNER,"name":"Owner","start":h.prices.start[0],"look":0})
	var cash := float(h.world.players[OWNER].cash)
	var request := {"key":CONTROL,"name":"Control","start":h.prices.start[0],"look":0}
	var t := Time.get_ticks_usec()
	var control: Dictionary = h.request(request,true)
	var control_us := Time.get_ticks_usec() - t
	if not control.has("me") or not h.world.players.has(CONTROL) or h.dirty:
		fail("Control join did not commit")
		return
	if not h.request_autosave() or h.autosave_thread == null:
		fail("Delayed worker not started")
		return
	var start_active := h.autosave_thread.is_alive()
	t = Time.get_ticks_usec()
	var guest: Dictionary = h.request({"key":GUEST,"name":"Guest","start":h.prices.start[0],"look":0},true)
	var overlap_us := Time.get_ticks_usec() - t
	var wait_us := int(h.autosave_diagnostics.save_main_thread_wait)
	if h.autosave_thread != null:
		h._join_autosave()
	var persisted: Dictionary = Save.read(Host.PATH)
	var durable: bool = persisted.status == "ok" and persisted.world.players.size() == 3 and persisted.world.players.has(GUEST) and persisted.world.players[GUEST].seq == 0 and persisted.world.players[OWNER].cash == cash and persisted.world.npc_047.agents.size() == 176
	if not guest.has("me") or not durable or not start_active:
		fail("Join/save/identity invariant")
		return
	print("P0_SAVE_NEW_GUEST ", JSON.stringify({"artificial_delay_ms":DELAY_MS,"control_join_us":control_us,"overlap_join_us":overlap_us,"main_thread_wait_us":wait_us,"worker_active_at_start":start_active,"saved_players":persisted.world.players.size(),"saved_residents":persisted.world.npc_047.agents.size(),"durable":durable}))
	quit()
