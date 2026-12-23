extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const Worker=preload("res://autosave_worker_0485.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
class DelayedHost extends Host:
	func _start_snapshot_worker(copy:Dictionary, started:int)->bool:
		var meta:Dictionary=Save.metadata(copy,{"version":Save.SCHEMA,"_save":committed_meta},int(Time.get_unix_time_from_system()))
		var args:Array=[copy,meta,committed_bytes,reserved_bytes,ProjectSettings.globalize_path(PATH),ProjectSettings.globalize_path(LAST_PATH)]
		autosave_thread=Thread.new();autosave_requested_at=Time.get_ticks_usec()
		return autosave_thread.start(func(): OS.delay_msec(350);return Worker.run.callv(args))==OK
func _initialize():run.call_deferred()
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc496-backup") or FileAccess.file_exists(Host.PATH):quit(2);return
	var h:=DelayedHost.new()
	if not h.start(Owner,false).is_empty():quit(3);return
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	# A five-minute backup and a previously coalesced periodic save are due
	# on the same tick. The backup may not join a worker just started here.
	h.snapshot=300.0;h.autosave_pending=true;h.interval=0
	var t:=Time.get_ticks_usec()
	h.tick(0.01)
	var elapsed:=Time.get_ticks_usec()-t
	var active:=h.autosave_thread!=null
	var backup:Dictionary=Save.read(Host.backup_path(1))
	# If the backup is deferred until the worker commits, no blocking either.
	if active:h._join_autosave()
	h.tick(0.01)
	var saved:Dictionary=Save.read(Host.PATH)
	var backup_after:Dictionary=Save.read(Host.backup_path(1))
	print("BACKUP_CONTENTION_0496 elapsed_us=",elapsed," worker_active=",active," backup_before=",backup.status," backup_after=",backup_after.status)
	if elapsed>=300000 or not active or saved.status!="ok" or backup_after.status!="ok" or saved.world.players[Owner].cash!=backup_after.world.players[Owner].cash:
		quit(4);return
	if not h.request_autosave():quit(5);return
	h.snapshot=300.0;h.interval=5.0
	t=Time.get_ticks_usec()
	h.tick(0.01)
	var deferred_elapsed:=Time.get_ticks_usec()-t
	if deferred_elapsed>=300000 or h.autosave_thread==null or h.snapshot<300 or not h.autosave_pending or Save.read(Host.backup_path(2)).status!="missing":quit(6);return
	h._join_autosave()
	h.tick(0.01)
	var second:Dictionary=Save.read(Host.backup_path(2))
	if h.autosave_thread!=null:h._join_autosave()
	if second.status!="ok" or Save.read(Host.PATH).status!="ok":quit(7);return
	print("BACKUP_DEFERRED_0496 elapsed_us=",deferred_elapsed," delayed_backup=",second.status)
	quit()
