extends SceneTree
## Actual loopback HTTP/TCP, real host tick + real guest response handling.
## The semaphore controls ONLY the injected test worker, never game threads.
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Worker = preload("res://autosave_worker_0485.gd")
const Session = preload("res://network_session.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
class GuestReceiver extends "res://main.gd":
	var retries := 0
	var received := {}
	func network_retry(status_text):
		retries += 1
		session.retry(Time.get_ticks_msec(),status_text)
	func show_world(d):
		received = d

var h = Host.new()
var gate := Semaphore.new()
var replies := {}
var nodes := {}
var receiver
var receiver_orphans := PackedInt64Array()

func _initialize():
	run.call_deferred()

func done(code,why):
	if h.autosave_thread != null:
		gate.post()
		h._join_autosave()
	if h.listener.is_listening(): h.listener.stop()
	if is_instance_valid(receiver): receiver.free()
	# main.gd constructs UI nodes in property initializers; this receiver never
	# enters the scene tree. Free only nodes created by its isolated fixture.
	for id in receiver_orphans:
		if is_instance_id_valid(id):
			var orphan = instance_from_id(id)
			if orphan is Node and orphan.get_parent()==null: orphan.free()
	for n in nodes.values(): n.free()
	if code: printerr("FAIL ",why)
	else: print("PASS ",why)
	quit(code)

func profile(k):
	return {"key":k,"invite":h.code,"name":"Гость","look":0,"start":h.prices.start[0]}

func collect(result, code, _headers, bytes, key):
	replies[key] = JSON.parse_string(bytes.get_string_from_utf8()) if result==HTTPRequest.RESULT_SUCCESS and code==200 else {}

func send(key):
	if not nodes.has(key):
		var n := HTTPRequest.new()
		n.timeout = 4
		root.add_child(n)
		n.request_completed.connect(collect.bind(key))
		nodes[key] = n
	replies.erase(key)
	return nodes[key].request("http://127.0.0.1:%d" % h.listener.get_local_port(),[],HTTPClient.METHOD_POST, JSON.stringify(profile(key))) == OK

func await_replies(n):
	var until := Time.get_ticks_msec()+5500
	while replies.size()<n and Time.get_ticks_msec()<until:
		await process_frame
	return replies.size()==n

func run():
	if DisplayServer.get_name()!="headless" or not OS.get_environment("XDG_DATA_HOME").contains("/cc-p1-lan-") or FileAccess.file_exists(Host.PATH):
		done(2,"Fresh isolated directory required");return
	if h.start(OWNER,false)!="" or h.listener.listen(0,"127.0.0.1")!=OK or not Session.valid_snapshot(h.request(profile(OWNER))):
		done(1,"Start");return
	var keys = ["b".repeat(48),"c".repeat(48),"d".repeat(48),"e".repeat(48),"f".repeat(48)]
	# Actual worker fails its backup write in a nonexistent directory, before primary replace.
	var meta = Save.metadata(h.world, {"version":Save.SCHEMA,"_save":h.committed_meta},int(Time.get_unix_time_from_system()))
	var args := [h.world.duplicate(true),meta,h.committed_bytes,PackedByteArray(),ProjectSettings.globalize_path(Host.PATH),ProjectSettings.globalize_path("user://missing-dir/backup")]
	h.autosave_thread = Thread.new()
	h.autosave_requested_at = Time.get_ticks_usec()
	if h.autosave_thread.start(func(): gate.wait(); return Worker.run.callv(args))!=OK:
		h.autosave_thread=null;done(1,"Start worker");return
	process_frame.connect(func(): h.tick(0.0))
	for k in keys:
		if not send(k): done(1,"Submit HTTP");return
	if not await await_replies(5):
		done(1,"Concurrent first replies timed out");return
	var prior_orphans := Node.get_orphan_node_ids()
	receiver=GuestReceiver.new()
	for id in Node.get_orphan_node_ids():
		if not prior_orphans.has(id): receiver_orphans.append(id)
	receiver.running=true
	receiver.session.begin("lan","127.0.0.1")
	receiver.pending=profile(keys[0])
	receiver.receive_network(replies[keys[0]])
	if receiver.retries!=1 or not receiver.received.is_empty() or receiver.pending.has("resume") or receiver.session.attempts!=1:
		done(1,"Actual client accepted/failed rather than retrying");return
	for r in replies.values():
		if not r.get("join_pending",false) or Session.valid_snapshot(r):
			done(1,"Pending not a valid legacy retry");return
	if h.online.size()!=1 or h.world.players.size()!=1:
		done(1,"Pending reservations");return
	gate.post()
	while h.autosave_thread!=null: await process_frame
	if h.primary_uncertain or not h.dirty or h.autosave_diagnostics.errors!=1 or Save.read(Host.PATH).world.players.size()!=1:
		done(1,"Failed worker changed primary or lost dirty state");return
	for k in keys:
		if not send(k): done(1,"Retry HTTP");return
	if not await await_replies(5): done(1,"Timed out retrying");return
	var winners := []
	var ids := {}
	var rejected := 0
	for k in keys:
		var r = replies[k]
		if Session.valid_snapshot(r):
			winners.append(k)
			ids[r.me.id]=true
		elif r.get("error")=="В квартале уже пять игроков": rejected+=1
	if winners.size()!=4 or rejected!=1 or ids.size()!=4 or h.online.size()!=5 or Save.read(Host.PATH).world.players.size()!=5:
		done(1,"Capacity, identities or durability");return
	var chosen=winners[0]
	receiver.pending=profile(chosen)
	receiver.receive_network(replies[chosen])
	if not receiver.pending.get("resume",false) or receiver.received.get("me",{}).is_empty():
		done(1,"Actual client did not accept durable snapshot");return
	var id = replies[chosen].me.id
	if not send(chosen) or not await await_replies(5) or replies[chosen].get("me",{}).get("id")!=id or Save.read(Host.PATH).world.players.size()!=5:
		done(1,"Lost first success response duplicated player");return
	done(0,"LAN_P1_TCP five simultaneous HTTP joins: five pending, real worker backup failure, four durable admissions, one capacity rejection, lost ACK replay, receiver retry/resume")
