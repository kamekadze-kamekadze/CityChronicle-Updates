extends SceneTree
const Link = preload("res://link.gd")
const Session = preload("res://network_session.gd")
const Host = preload("res://host.gd")
const ROOM = "northblock39"
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const URL = "ws://127.0.0.1:8790"
var failures = 0
var listener = TCPServer.new()
var server: WebSocketPeer
var transport
var host = Host.new()
var guest = Harness.new()
var rooms = []
var requests = []
var dropped = false

class Harness:
	var host_server = null
	var state = {}
	func receive_network(snapshot):
		state = snapshot

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-039" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	run.call_deferred()

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func pump():
	if not server and listener.is_connection_available():
		server = WebSocketPeer.new()
		server.accept_stream(listener.take_connection())
	if server:
		server.poll()
		while server.get_available_packet_count() > 0:
			var data = JSON.parse_string(server.get_packet().get_string_from_utf8())
			if not data is Dictionary: continue
			if data.has("room"):
				rooms.append(data.room)
			elif data.has("key"):
				requests.append(data)
				var result = host.request(data)
				if not dropped and data.has("seq"):
					dropped = true
					# The game host sees the command; the guest sees no reply.
					server.close()
				else:
					server.send_text(JSON.stringify(result))
		if server.get_ready_state() == WebSocketPeer.STATE_CLOSED: server = null
	if transport: transport.poll(guest)

func wait_until(predicate):
	var end = Time.get_ticks_msec() + 6000
	while not predicate.call() and Time.get_ticks_msec() < end:
		await process_frame
	return predicate.call()

func connect_guest():
	transport = Link.new()
	transport.start(URL, ROOM)
	return await wait_until(func(): return transport.ready)

func run():
	if listener.listen(8790, "127.0.0.1") != OK or not host.start(OWNER, false).is_empty():
		print("FAIL local relay fixture did not start")
		quit(3)
		return
	host.request({"key": OWNER, "start": 1000.0, "look": 0.0})
	process_frame.connect(pump)
	check(await connect_guest(), "open local WebSocket")
	var join = {"key": GUEST, "name": "Гость", "start": 1000.0, "look": 0.0}
	check(transport.send(join), "send initial snapshot request")
	if not await wait_until(func(): return not guest.state.is_empty()):
		print("FAIL: first snapshot absent")
		quit(4)
		return
	check(Session.valid_snapshot(guest.state), "receive initial state")
	var id = guest.state.me.id
	host.world.estate["1"] = {"owner": 1, "listed": true}
	var rent = Host.Housing.fee(1, host.prices)
	var pending = join.merged({"seq": 1, "action": "estate:rent:1"})
	check(transport.send(pending), "send rent")
	check(await wait_until(func(): return transport.disconnected), "detect closed transport")
	check(dropped and host.world.players[GUEST].seq == 1, "committed before lost reply")
	check(await wait_until(func(): return not server), "old relay socket closed")
	guest.state = {}
	check(await connect_guest(), "reconnect through local relay")
	check(transport.send(pending), "resend same pending action")
	check(await wait_until(func(): return not guest.state.is_empty()), "receive stable state after reconnect")
	check(guest.state.get("me", {}).get("id") == id, "same player and key")
	check(guest.state.get("me", {}).get("cash") == 1000 - rent and host.world.players[OWNER].cash == 1000 + rent, "rent debited and credited once")
	check(rooms == [ROOM, ROOM] and requests.size() == 3 and requests[1] == requests[2], "same room and exact command repeated")
	process_frame.disconnect(pump)
	transport.socket.close()
	if server: server.close()
	listener.stop()
	print("PASS network relay 0.3.9" if failures == 0 else "FAILURES network relay %d" % failures)
	quit(int(failures != 0))
