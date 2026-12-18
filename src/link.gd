extends RefCounted
var socket = WebSocketPeer.new()
var sent = false
var room = ""
var ready = false
var limit = 0
var error = ""
var waiting = false
var disconnected = false

func start(url, code):
	room = code
	limit = Time.get_ticks_msec() + 10000
	if not (url.begins_with("wss://") or url == "ws://127.0.0.1:8790") or socket.connect_to_url(url) != OK:
		error = "Проверьте адрес сервера связи"

func poll(game):
	socket.poll()
	var state = socket.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED or ( not ready or waiting) and Time.get_ticks_msec() > limit:
		disconnected = true
		error = "Связь прервана. Подключитесь заново"
		return
	if state != WebSocketPeer.STATE_OPEN: return
	if not sent:
		socket.send_text(JSON.stringify({"host": true} if game.host_server else {"room": room}))
		sent = true
		if not game.host_server: ready = true
	for i in range(min(12, socket.get_available_packet_count())):
		var msg = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if not msg is Dictionary: continue
		if msg.has("error"):
			error = str(msg.error)
			return
		if game.host_server:
			if msg.has("room"):
				game.info.text = "Интернет   •   Код для друга   " + str(msg.room)
				ready = true
			elif msg.get("data") is Dictionary:
				var q = msg.data
				if q.get("key") == game.host_server.owner: continue
				socket.send_text(JSON.stringify({"id": msg.id, "data": game.host_server.request(q)}))
		elif msg.has("me"):
			waiting = false
			game.show_world(msg)

func send(q):
	if ready and not waiting:
		waiting = true
		limit = Time.get_ticks_msec() + 8000
		socket.send_text(JSON.stringify(q))
