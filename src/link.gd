extends RefCounted
var socket = WebSocketPeer.new()
var sent = false
var room = ""
var ready = false
var limit = 0
var error = ""
var waiting = false
var disconnected = false
const NetworkSession = preload("res://network_session.gd")

func start(url, code):
	room = code
	limit = Time.get_ticks_msec() + 10000
	if not (url.begins_with("wss://") or url == "ws://127.0.0.1:8790"):
		error = "Проверьте адрес сервера связи"
	elif socket.connect_to_url(url) != OK:
		disconnected = true
		error = "Сервер связи пока недоступен"

func poll(game):
	socket.poll()
	var state = socket.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED or ( not ready or waiting) and Time.get_ticks_msec() > limit:
		disconnected = true
		error = "Связь прервана. Подключитесь заново"
		return
	if state != WebSocketPeer.STATE_OPEN: return
	if not sent:
		if socket.send_text(JSON.stringify({"host": true} if game.host_server else {"room": room})) != OK:
			disconnected = true
			error = "Не удалось подключиться к комнате"
			return
		sent = true
		if not game.host_server: ready = true
	for i in range(min(12, socket.get_available_packet_count())):
		var packet = socket.get_packet()
		if packet.size() > NetworkSession.MAX_BODY_BYTES: continue
		var msg = JSON.parse_string(packet.get_string_from_utf8())
		if not msg is Dictionary: continue
		if msg.has("error"):
			if not game.host_server and waiting and msg.error is String:
				waiting = false
				game.receive_network(msg)
				return
			error = str(msg.error)
			return
		if game.host_server:
			if msg.has("room"):
				game.info.text = "Интернет   •   Код для друга   " + str(msg.room)
				ready = true
			elif msg.has("id") and msg.get("data") is Dictionary:
				var q = msg.data
				if q.get("key") == game.host_server.owner: continue
				socket.send_text(JSON.stringify({"id": msg.id, "data": game.host_server.request(q, true)}))
		elif msg.has("me") and waiting:
			waiting = false
			game.receive_network(msg)

func send(q):
	if not ready or waiting or socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return false
	if socket.send_text(JSON.stringify(q)) != OK: return false
	waiting = true
	limit = Time.get_ticks_msec() + 8000
	return true
