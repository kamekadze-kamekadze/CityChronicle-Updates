extends SceneTree
const Host = preload("res://host.gd")
const Session = preload("res://network_session.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const A = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const B = "cccccccccccccccccccccccccccccccccccccccccccccccc"
const URL = "http://127.0.0.1:8787"
var failures = 0
var host

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Network-Economy-045" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	run.call_deferred()

func check(ok, label):
	if not ok:
		print("FAIL ", label)
		failures += 1

func make_client():
	var http = HTTPRequest.new()
	http.timeout = 3
	root.add_child(http)
	return http

func send(http, body):
	return http.request(URL, [], HTTPClient.METHOD_POST, body) == OK

func receive(http):
	var reply = await http.request_completed
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200: return {}
	var value = JSON.parse_string(reply[3].get_string_from_utf8())
	return value if value is Dictionary else {}

func request(http, body):
	if not send(http, body): return {}
	return await receive(http)

func pump():
	if host: host.tick(0.0)

func profile(key, label):
	return {"key": key, "name": label, "invite": host.code, "start": 1000.0, "look": 0.0}


func run():
	host = Host.new()
	if not host.start(OWNER).is_empty():
		print("FAIL isolated LAN listener")
		quit(2)
		return
	process_frame.connect(pump)
	host.request(profile(OWNER, "Owner"))
	var a = make_client()
	var pa = profile(A, "Guest")
	var ra = await request(a, JSON.stringify(pa))
	if ra.is_empty(): ra = await request(a, JSON.stringify(pa))
	if not Session.valid_snapshot(ra):
		print("FAIL missing guest snapshot")
		host.listener.stop()
		quit(3)
		return
	var aid = ra.me.id
	var epoch = ra.world_epoch
	var guest_seq = 0
	var owner_seq = 0
	var owner_actions = ["career:hire:barista", "cafe", "career:start", "career:task:0", "career:task:1"]
	var guest_actions = ["career:hire:courier", "bakery", "career:start", "career:task:0", "cafe", "career:task:1"]
	for i in range(guest_actions.size()):
		if i == 4: host.world.seconds += 30
		guest_seq += 1
		var pending = pa.merged({"seq":guest_seq, "action":guest_actions[i], "world_epoch":epoch})
		var submitted = send(a, JSON.stringify(pending))
		check(submitted, "guest starts TCP career action")
		if i < owner_actions.size():
			owner_seq += 1
			host.request({"key":OWNER, "seq":owner_seq, "action":owner_actions[i], "world_epoch":epoch})
		if submitted:
			var result = await receive(a)
			check(result.get("me", {}).get("seq") == guest_seq, "guest career command acknowledged")
	check(host.world.players[OWNER].cash == 2200 and host.world.players[A].cash == 2500, "parallel career shifts award both independently")
	check(host.world.players[OWNER].career_045.xp.barista == 8 and host.world.players[A].career_045.xp.courier == 8, "career experience replicated in authority")
	guest_seq += 1
	var transfer = pa.merged({"seq":guest_seq, "action":"finance:transfer:1:250", "world_epoch":epoch})
	check(send(a, JSON.stringify(transfer)), "submit guest transfer")
	var end = Time.get_ticks_msec() + 4000
	while host.world.players[A].seq < guest_seq and Time.get_ticks_msec() < end:
		await process_frame
	a.cancel_request()
	a.queue_free()
	check(host.world.players[A].cash == 2250 and host.world.players[OWNER].cash == 2450, "transfer committed before acknowledgement")
	host.online[A] = 0
	a = make_client()
	var retry = await request(a, JSON.stringify(transfer))
	check(retry.get("me", {}).get("id") == aid and retry.get("me", {}).get("seq") == guest_seq, "same guest reconnects with same sequence")
	check(host.world.players[A].cash == 2250 and host.world.players[OWNER].cash == 2450, "both balances unchanged on duplicate")
	for view in retry.get("players", []):
		check(not view.has("finance_045") and not view.has("career_045"), "private records absent from LAN public snapshots")
	host.listener.stop()
	host = Host.new()
	check(host.start(OWNER).is_empty(), "host restarts on saved world")
	host.request(profile(OWNER, "Owner"))
	transfer.invite = host.code
	var restarted = await request(a, JSON.stringify(transfer))
	check(restarted.get("me", {}).get("seq") == guest_seq and restarted.get("me", {}).get("id") == aid, "same guest and sequence after server restart")
	check(host.world.players[A].cash == 2250 and host.world.players[OWNER].cash == 2450, "no duplicate transfer after restart")
	process_frame.disconnect(pump)
	host.listener.stop()
	a.queue_free()
	print("PASS network economy 0.4.5" if failures == 0 else "FAILURES network economy %d" % failures)
	quit(int(failures > 0))
