extends SceneTree
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(what: bool, message: String) -> void:
	if not what:
		failures += 1
		printerr("FAIL ", message)

func percentile(values: Array, fraction: float) -> float:
	values.sort()
	return float(values[maxi(0,ceili(values.size()*fraction)-1)])

func run() -> void:
	if not OS.get_environment("XDG_DATA_HOME").contains("cc485-save") or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	var host := Host.new()
	check(host.start(Owner,false).is_empty(),"create isolated world")
	host.request({"key":Owner,"name":"Контроль","start":host.prices.start[0],"look":0})
	check(host.world.npc_047.agents.size()==176,"source fixture contains 176 residents")
	if not host.has_method("request_autosave"):
		if OS.get_cmdline_user_args().has("baseline"):
			var prior: Array = []
			for i in 40:
				host.world.seconds += 0.1
				var start := Time.get_ticks_usec()
				check(host.save(),"baseline save")
				prior.append(Time.get_ticks_usec()-start)
			print("485_SAVE_BASE ",JSON.stringify({"p50_us":percentile(prior,.5),"p95_us":percentile(prior,.95),"max_us":prior.max(),"bytes":host.committed_bytes.size(),"samples":prior}))
			quit(failures)
		else:
			printerr("EXPECTED RED: no asynchronous autosave")
			quit(1)
		return
	var base_revision := int(host.committed_meta.revision)
	var base_cash: float = host.world.players[Owner].cash
	check(host.request_autosave(),"submit snapshot")
	host.world.players[Owner].cash = base_cash + 27
	host.world.players[Owner].seq = 9
	host._join_autosave()
	var initial : Dictionary = Save.read(Host.PATH)
	check(initial.status=="ok" and initial.world.players[Owner].cash==base_cash and initial.world.players[Owner].seq==0,"snapshot isolated from later edits")
	check(host.world.players[Owner].cash==base_cash+27 and host.world.players[Owner].seq==9 and int(host.committed_meta.revision) == base_revision+1,"live edits never replaced by old snapshot")
	check(host.request_autosave(),"enqueue prior commit")
	host.world.players[Owner].cash = base_cash + 43
	host.world.players[Owner].seq = 10
	check(host.save(),"synchronous transactional barrier")
	var committed : Dictionary = Save.read(Host.PATH)
	var backup : Dictionary = Save.read(Host.LAST_PATH)
	check(committed.status=="ok" and committed.world.players[Owner].cash==base_cash+43 and committed.world.players[Owner].seq==10,"latest authoritative commit durable")
	check(backup.status=="ok" and backup.world.players[Owner].cash==base_cash+27 and backup.world.players[Owner].seq==9,"previous verified revision retained")
	check(host.request_autosave(),"begin auto before repeated request")
	for i in 12: host.request_autosave()
	host._join_autosave()
	if host.autosave_pending:
		check(host.request_autosave(),"run coalesced tail")
		host._join_autosave()
	check(host.autosave_diagnostics.queued==0 and host.autosave_diagnostics.completed>=3,"bounded final queue")
	var hot: Array=[]
	var jobs: Array=[]
	for i in 40:
		host.world.seconds += 0.1
		var start := Time.get_ticks_usec()
		check(host.request_autosave(),"ordinary async request")
		hot.append(Time.get_ticks_usec()-start)
		while host.autosave_thread != null and host.autosave_thread.is_alive(): OS.delay_usec(250)
		host._poll_autosave()
		jobs.append(host.autosave_diagnostics.get("save_total",0))
	print("485_SAVE_NEW ",JSON.stringify({"p50_us":percentile(hot,.5),"p95_us":percentile(hot,.95),"max_us":hot.max(),"worker_p95_us":percentile(jobs,.95),"bytes":host.committed_bytes.size(),"samples":hot,"worker_samples":jobs,"last":host.autosave_diagnostics}))
	var worker = load("res://autosave_worker_0485.gd")
	var result: Dictionary = worker.run(host.world.duplicate(true),host.committed_meta,host.committed_bytes,PackedByteArray(),ProjectSettings.globalize_path(Host.PATH),ProjectSettings.globalize_path("user://missing-dir/backup.json"))
	check(not result.ok and Save.read(Host.PATH).bytes==host.committed_bytes,"backup write failure preserves primary bytes")
	# Crash before rename: a partial tmp is not promoted over the valid primary.
	var tmp := FileAccess.open(Host.PATH+".tmp",FileAccess.WRITE)
	tmp.store_string("{incomplete")
	tmp.close()
	var restarted := Host.new()
	check(restarted.start(Owner,false).is_empty(),"restart ignores incomplete temporary write")
	check(Save.read(Host.PATH).bytes==host.committed_bytes,"valid primary never replaced by partial staging")
	check(restarted.request_autosave(),"new host starts pending save")
	var next_revision := int(restarted.committed_meta.revision)+1
	restarted = null
	check(Save.read(Host.PATH).world._save.revision==next_revision,"host disposal joins active writer with no leaked Thread")
	print("485_SAVE_TEST failures=",failures)
	quit(failures)
