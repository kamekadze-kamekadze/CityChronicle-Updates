extends SceneTree
const Host = preload("res://host.gd")
const Session = preload("res://network_session.gd")
const Lots = preload("res://lots.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const A = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const B = "cccccccccccccccccccccccccccccccccccccccccccccccc"
const URL = "http://127.0.0.1:8787"
var failures = 0
var host

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-039" or FileAccess.file_exists(Host.PATH):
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
		print("FAIL: cannot open isolated LAN")
		quit(3)
		return
	host.request(profile(OWNER, "Host"))
	var a = make_client()
	var b = make_client()
	process_frame.connect(pump)
	var pa = profile(A, "Первый")
	var pb = profile(B, "Второй")
	var ra = await request(a, JSON.stringify(pa))
	if ra.is_empty(): ra = await request(a, JSON.stringify(pa))
	var rb = await request(b, JSON.stringify(pb))
	if not Session.valid_snapshot(ra) or not Session.valid_snapshot(rb):
		print("FAIL: two LAN clients did not receive snapshots")
		quit(4)
		return
	var aid = ra.me.id
	var bid = rb.me.id
	check(aid != bid and rb.players.size() == 3, "host and two independent guests")
	check(ra.me.name == "Первый" and rb.me.name == "Второй", "UTF-8 match")
	var invalid = await request(a, "[]")
	check(invalid.get("error") is String and host.world.players.size() == 3, "wrong-shaped input cannot create players")
	var owner_remote = await request(a, JSON.stringify(profile(OWNER, "Host")))
	check(owner_remote.has("error"), "owner's local path is not a guest transport")
	host.world.players[A].cash = 50000
	host.world.players[B].cash = 50000
	host.world.estate["1"] = {"owner": 1, "listed": true}
	var rent = Host.Housing.fee(1, host.prices)
	var transfer = pa.merged({"seq": 1, "action": "estate:rent:1"})
	check(send(a, JSON.stringify(transfer)), "submit rent")
	# Do not count the response as acknowledged. Wait for host execution, then
	# dispose of this transport; the replacement must use the same key and seq.
	var end = Time.get_ticks_msec() + 4000
	while host.world.players[A].seq == 0 and Time.get_ticks_msec() < end:
		await process_frame
	a.cancel_request()
	a.queue_free()
	check(host.world.players[A].cash == 50000 - rent, "server committed rent without client acknowledgement")
	host.online[A] = 0
	var alone = await request(b, JSON.stringify(pb))
	check(alone.get("players", []).size() == 2, "expired guest removed from online list, not from save")
	a = make_client()
	var repeated = await request(a, JSON.stringify(transfer))
	check(repeated.get("me", {}).get("id") == aid and repeated.get("me", {}).get("seq") == 1, "same character and sequence after reconnect")
	check(host.world.players[A].cash == 50000 - rent and host.world.players[OWNER].cash == 1000 + rent, "no second debit or credit")
	var bits = Lots.rect(6, 2)
	var cost = bits.count("1") * Lots.UNIT
	var ta = pa.merged({"seq": 2, "action": "estate:plot:2:" + bits})
	var tb = pb.merged({"seq": 1, "action": "estate:plot:2:" + bits})
	var starts_a = send(a, JSON.stringify(ta))
	var starts_b = send(b, JSON.stringify(tb))
	check(starts_a and starts_b, "requests were started before either response")
	if starts_a: await receive(a)
	# b may have delivered its signal during the previous await; only the
	# server's final state is needed here.
	var until = Time.get_ticks_msec() + 5000
	while host.world.players[B].seq < 1 and Time.get_ticks_msec() < until:
		await process_frame
	check(host.world.players[A].seq == 2 and host.world.players[B].seq == 1, "both purchase attempts resolved")
	var winner = host.world.estate.get("2", {}).get("owner", -1)
	check(winner == aid or winner == bid, "one authoritative owner")
	check(host.world.players[A].cash + host.world.players[B].cash == 100000 - rent - cost, "one charge for contested object")
	check(host.save(), "save before restart")
	host.listener.stop()
	var old_code = host.code
	host = Host.new()
	check(host.start(OWNER).is_empty(), "same saved world starts on fresh listener")
	host.request(profile(OWNER, "Host"))
	pa.invite = old_code
	var stale = await request(a, JSON.stringify(pa))
	check(stale.has("error"), "explicit rejection of stale invite after host restart")
	pa.invite = host.code
	var restored = await request(a, JSON.stringify(pa))
	check(restored.get("me", {}).get("id") == aid and restored.get("me", {}).get("seq") == 2, "saved identity and transaction state restored with new invite")
	check(host.world.players[B].id == bid and host.world.players.size() == 3, "no duplicate character after restart")
	check(host.world.estate.get("2", {}).get("owner") == winner, "persisted property ownership")
	var resume_only = profile("d".repeat(48), "Неизвестный")
	resume_only.resume = true
	var missing_guest = await request(b, JSON.stringify(resume_only))
	check(missing_guest.has("error") and host.world.players.size() == 3, "resume does not recreate a missing player")
	process_frame.disconnect(pump)
	host.listener.stop()
	a.queue_free()
	b.queue_free()
	print("PASS network LAN 0.3.9" if failures == 0 else "FAILURES network LAN %d" % failures)
	quit(int(failures > 0))
