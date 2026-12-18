extends RefCounted
const Fashion = preload("res://fashion.gd")
const Housing = preload("res://housing.gd")
const City = preload("res://city.gd")
const Life = preload("res://life.gd")

var community = preload("res://community.gd").new()
var listener = TCPServer.new()
var clients = []
var online = {}
var votes = {}
var prices = JSON.parse_string(FileAccess.get_file_as_string("res://prices.json"))
var world = {"players": {}, "seconds": 0.0, "version": 1}
var code = Crypto.new().generate_random_bytes(4).hex_encode()
var owner = ""
var interval = 0.0
var snapshot = 0.0
var dirty = false
const PATH = "user://quarter.json"
const BACKUP_COUNT = 6
const BEFORE_PATH = "user://before.json"

static func backup_path(slot):
	return "user://backup%d.json" % slot if slot < BACKUP_COUNT else BEFORE_PATH

static func valid_world(data):
	if not data is Dictionary or data.get("version") != 1: return false
	if not data.get("players") is Dictionary or not data.get("estate", {}) is Dictionary: return false
	if typeof(data.get("seconds")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(data.seconds) or data.seconds < 0: return false
	if data.has("fashion") or data.has("fashion_day") or data.has("boutique"):
		if not data.get("fashion") is Array or not data.get("boutique") is Array: return false
		if data.fashion.size() < Residents.COUNT or data.boutique.size() < Residents.COUNT: return false
		for i in range(Residents.COUNT):
			var wallet = data.boutique[i]
			if not wallet is Array or wallet.size() < 2: return false
			for value in [wallet[0], wallet[1], data.fashion[i]]:
				if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value): return false
	for player in data.players.values():
		if not player is Dictionary or not player.has_all(["id", "name", "place", "shift"]): return false
		for field in ["id", "cash", "room", "seq"]:
			if typeof(player.get(field)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(player[field]): return false
	for rec in data.get("estate", {}).values():
		if not rec is Dictionary or not rec.get("lease", {}) is Dictionary: return false
	return true

static func parse_save(bytes):
	var json = JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK: return null
	return json.data

func start(key, lan = true):
	owner = key
	if FileAccess.file_exists(PATH):
		var saved = parse_save(FileAccess.get_file_as_bytes(PATH))
		if not valid_world(saved): return "Ошибка чтения сохранения"
		world = saved
	else:
		for slot in range(BACKUP_COUNT + 1):
			if FileAccess.file_exists(backup_path(slot)):
				return "Файл мира отсутствует. Проверьте резервные копии в меню"
	if not world.has("estate"): world.estate = {}
	if lan and listener.listen(8787, "0.0.0.0") != OK: return "Не удалось открыть порт 8787"
	return ""

func restore_backup(data, key):
	if key.is_empty() or not valid_world(data) or not data.players.has(key):
		return "Копия мира недоступна"
	var restored = data.duplicate(true)
	if FileAccess.file_exists(PATH):
		var source = FileAccess.open(PATH, FileAccess.READ)
		if not source: return "Не удалось прочитать текущий файл мира"
		var bytes = source.get_buffer(source.get_length())
		if bytes.size() != source.get_length(): return "Не удалось прочитать текущий файл мира"
		source.close()
		var current = parse_save(bytes)
		if valid_world(current) and current.players.has(key):
			for player_key in restored.players:
				if current.players.has(player_key):
					var player = restored.players[player_key]
					player.seq = max(player.seq, current.players[player_key].seq)
			current.created = Time.get_unix_time_from_system()
			if not write_world_file(BEFORE_PATH, JSON.stringify(current).to_utf8_buffer()):
				return "Не удалось сохранить текущий мир"
		else:
			var archive = "user://quarter-recovery-%s.json" % Crypto.new().generate_random_bytes(12).hex_encode()
			if not write_world_file(archive, bytes): return "Не удалось сохранить исходный файл мира"
	if not write_world_file(PATH, JSON.stringify(restored).to_utf8_buffer()):
		return "Ошибка восстановления"
	return ""

func save(path = PATH):
	return write_world_file(path, JSON.stringify(world).to_utf8_buffer())

func write_world_file(path, bytes):
	var f = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not f: return false
	f.store_buffer(bytes)
	f.flush()
	var ok = f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK

func tick(dt):
	var rental_minute = Housing.Market.minute(world)
	var prev = int(world.seconds / 30)
	world.seconds += dt * (3 if accelerated() else 1)
	var steps = int(world.seconds / 30) - prev
	if Housing.Market.minute(world) != rental_minute: Housing.Market.settle(world)
	if steps > 0:
		for id in online:
			if id == owner or online[id] >= Time.get_ticks_msec():
				Life.advance(world.players[id], steps)
				community.progress(world.players[id], steps, 480 + int(world.seconds * 0.8))
				Messages.incoming(world.players[id], 480 + int(world.seconds * 0.8))
				Household.advance(world.players[id], steps, 480 + int(world.seconds * 0.8))
	if steps > 0 and not online.is_empty():
		for id in world.players:
			if not online.has(id) and world.players[id].has("household"):
				Household.advance(world.players[id], steps, 480 + int(world.seconds * 0.8))
	interval += dt
	snapshot += dt
	if interval >= 5:
		dirty = not save()
		interval = 0
	if snapshot >= 300:
		world.created = Time.get_unix_time_from_system()
		world.slot = (int(world.get("slot", 0)) + 1) % BACKUP_COUNT
		save(backup_path(world.slot))
		snapshot -= 300
	var now = Time.get_ticks_msec()
	if listener.is_listening() and listener.is_connection_available() and clients.size() < 16:
		clients.append({"peer": listener.take_connection(), "buf": PackedByteArray(), "until": now + 4000})
	for c in clients.duplicate():
		var peer = c.peer
		peer.poll()
		if now > c.until or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			clients.erase(c)
			continue
		var n = peer.get_available_bytes()
		if n <= 0: continue
		if c.buf.size() + n > 12288:
			clients.erase(c)
			continue
		var packet = peer.get_data(n)
		if packet[0] != OK:
			clients.erase(c)
			continue
		c.buf.append_array(packet[1])
		# Locate the ASCII HTTP header without decoding an incomplete UTF-8 body.
		var raw = c.buf.get_string_from_ascii()
		var boundary = raw.find("\r\n\r\n")
		if boundary < 0: continue
		var length = -1
		for line in raw.left(boundary).split("\r\n"):
			if line.to_lower().begins_with("content-length:"): length = int(line.get_slice(":", 1).strip_edges())
		if length < 0 or c.buf.size() < boundary + 4 + length: continue
		var q = JSON.parse_string(c.buf.slice(boundary + 4, boundary + 4 + length).get_string_from_utf8())
		var result = {"error": "Ошибка запроса"}
		if q is Dictionary and q.get("key") != owner and q.get("invite") == code:
			result = request(q)
		else: result.error = "Проверьте код приглашения"
		var body = JSON.stringify(result)
		var headers = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.to_utf8_buffer().size()
		peer.put_data((headers + body).to_utf8_buffer())
		clients.erase(c)

func accelerated():
	return not online.is_empty() and online.size() == votes.size()

func request(q):
	var now = Time.get_ticks_msec()
	for k in online.keys():
		if online[k] < now and k != owner:
			online.erase(k)
			votes.clear()
	var key = q.get("key", "")
	if not key is String or key.length() != 48: return {"error": "Ошибка ключа"}
	if not online.has(key) and online.size() >= 5: return {"error": "В квартале уже пять игроков"}
	if not online.has(key): votes.clear()
	online[key] = now + 6000
	var users = world.players
	if not users.has(key):
		if q.has("seq") or q.get("resume", false) == true:
			online.erase(key)
			return {"error": "Персонаж отсутствует в сохранённом мире. Проверьте копию у хозяина"}
		var name_text = str(q.get("name", "")).strip_edges().left(18)
		if name_text == "": name_text = "Игрок %d" % (users.size() + 1)
		if not q.get("start") in prices.start or not q.get("look") in [0.0, 1.0, 2.0]:
			online.erase(key)
			return {"error": "Проверьте параметры"}
		users[key] = {"id": users.size() + 1, "name": name_text, "look": q.look, "cash": q.start, "place": "square", "energy": 80, "hunger": 45, "room": 0, "shift": false, "seq": 0, "msg": "Вы на площади"}
		dirty = true
	if Fashion.shop(world, Residents.COUNT, int((480 + world.seconds * 0.8) / 1440)): dirty = true
	var p = users[key]
	Life.prepare(p)
	var rejected_seq = null
	if q.get("seq") == p.seq + 1:
		var action = str(q.get("action", ""))
		# World commands can change money, inventory and more than one player.
		# Ordinary coordinate updates and session votes keep the lightweight path.
		# Leaving a visited home can change occupancy even on a movement command.
		var transactional = action not in ["fast", "normal"] and (not action.begins_with("go:") or p.has("return_room"))
		var previous = world.duplicate(true) if transactional else {}
		var previous_history = history.duplicate(true) if transactional else {}
		var previous_voice = community.voice
		var previous_voice_serial = community.serial
		var was_dirty = dirty
		if action == "test_cash_30":
			if key != owner:
				p.msg = "Только для владельца мира"
			elif p.get("test_cash_30", false):
				p.msg = "Тестовые деньги уже получены"
			else:
				p.cash += 1000000
				p.test_cash_30 = true
				p.msg = "Тест квартиры • +1 000 000 ₽ наличными"
		elif action == "fast":
			votes[key] = true
			p.msg = "Голос за ускорение принят"
		elif action == "normal":
			votes.clear()
			p.msg = "Обычная скорость"
		else:
			p.erase("pose")
			p.msg = act(p, action)
		p.seq += 1
		dirty = true
		if transactional and not save():
			rejected_seq = q.seq
			world = previous
			history = previous_history
			community.voice = previous_voice
			community.serial = previous_voice_serial
			users = world.players
			p = users[key]
			dirty = was_dirty
		elif transactional:
			dirty = false
	if dirty and rejected_seq == null: dirty = not save()
	var players = []
	var occupied = []
	for k in online:
		var view = users[k].duplicate()
		for field in ["friends", "lineage", "street_talk", "encounter"]: view.erase(field)
		if view.has("household"): view.erase("household")
		players.append(view)
	for address in world.get("estate", {}):
		if world.estate[address].get("lease", {}).has("tenant"): occupied.append(float(address))
	for u in users.values():
		if u.room: occupied.append(float(u.room))
		if u.has("return_room"): occupied.append(float(u.return_room))
	var response = {"fashion": world.fashion, "voice": community.voice, "chat": world.get("chat", []), "post": world.get("post", []), "estate": world.get("estate", {}), "fast": accelerated(), "votes": votes.size(), "voted": votes.has(key), "me": p, "players": players, "occupied": occupied, "minutes": 480 + int(world.seconds * 0.8), "prices": prices}
	if rejected_seq != null:
		response.rejected_seq = rejected_seq
		response.me = p.duplicate()
		response.me.msg = "Не удалось сохранить мир. Операция отменена"
	return response

var roads = preload("res://paths.gd").new()
const Supplies = preload("res://supplies.gd")
const Interior = preload("res://interior.gd")
var history = {}

func snapshot_decor(p):
	return [p.get("plans", {}).duplicate(true), p.get("layouts", {}).duplicate(true), p.get("furniture", {}).duplicate(true)]

func renovate(p, a):
	if p.place != "home" or not p.room: return "Войдите в квартиру"
	var id = str(int(p.id))
	if not history.has(id) or history[id].room != p.room:
		history[id] = {"room": p.room, "undo": [], "redo": []}
	var h = history[id]
	if a in ["build:undo", "build:redo"]:
		var undo = a == "build:undo"
		var stack = h.undo if undo else h.redo
		if stack.is_empty(): return "История пуста"
		var entry = stack.back()
		var diff = entry[1]
		if p.cash + diff < 0: return "Недостаточно денег"
		var doors = entry[4]
		if Supplies.count(p, "door") + doors < 0: return "Нужен дверной блок"
		var material = entry[2]
		if material != "":
			var balance = Supplies.count(p, material) + entry[3]
			if balance < 0: return "Нужны материалы"
			p.supplies[material] = balance
		if doors: p.supplies.door = Supplies.count(p, "door") + doors
		var opposite = h.redo if undo else h.undo
		opposite.append([snapshot_decor(p), - diff, material, - entry[3], - doors])
		stack.pop_back()
		p.plans = entry[0][0]
		p.layouts = entry[0][1]
		p.furniture = entry[0][2]
		p.cash += diff
		return "Отменено" if undo else "Повторено"
	var material = Supplies.need(a) if a.begins_with("build:") else ""
	var units = 1
	var parts = a.split(":")
	var doors = int(a.begins_with("build:door_run:"))
	if doors and Supplies.count(p, "door") < 1: return "Телефон → Строймагазин • нужен дверной блок"
	if (a.begins_with("build:run:") or doors) and parts.size() == 7:
		material = "wall"
		units = int(parts[5]) - int(int(parts[6]) >= 0)
	if a.begins_with("build:remove:") and parts.size() == 6:
		var old = Interior.section(Interior.design(p, p.room), "%s,%d,%d" % [parts[2], int(parts[3]), int(parts[4])])
		if old in ["wall", "door", "window"]:
			material = old
			units = -1
	if material != "" and Supplies.count(p, material) < units: return "Телефон → Строймагазин • нужно купить " + Supplies.GOODS[material][0]
	var before = snapshot_decor(p)
	var cash = p.cash
	var result = Interior.edit(p, a.split(":")) if a.begins_with("build:") else Interior.apply(p, a, prices)
	if before != snapshot_decor(p):
		if material != "":
			if not p.has("supplies"): p.supplies = {}
			p.supplies[material] = Supplies.count(p, material) - units
			if units < 0: result += " • возвращено 1"
			result += " • остаток %d" % p.supplies[material]
		if doors: p.supplies.door = Supplies.count(p, "door") - doors
		h.undo.append([before, cash - p.cash, material, units, doors])
		if h.undo.size() > 12: h.undo.pop_front()
		h.redo.clear()
	return result

const Residents = preload("res://residents.gd")
const Household = preload("res://household.gd")
const Messages = preload("res://messages.gd")
func act(p, a):
	var result = apply_action(p, a)
	if p.has("return_room") and p.place != "home":
		if p.get("upstairs", false): Housing.Market.switch_level(p)
		p.room = p.return_room
		p.finish = p.return_finish
		p.erase("return_room")
		p.erase("return_finish")
		history.erase(str(int(p.id)))
	return result

func apply_action(p, a):
	if a.begins_with("mail:"): return Messages.act(p, a, 480 + int(world.seconds * 0.8))
	if a.begins_with("community:"): return community.act(self, p, a, 480 + int(world.seconds * 0.8))
	if a.begins_with("family:successor:") and Household.generation_ready(p, 480 + int(world.seconds * 0.8)):
		if not save("user://before.json"): return "Не удалось сохранить копию"
	if a.begins_with("family:"):
		var joining = a.begins_with("family:join:") and not p.has("household")
		var response = Household.act(p, a, 480 + int(world.seconds * 0.8))
		if joining and p.has("household"):
			var idx = int(p.household.id)
			if world.has("fashion"):
				var partner = p.household.other
				partner.style = Fashion.dressed(partner.style, world.fashion[idx])
				partner.closet = []
				for bit in range(12):
					if int(world.boutique[idx][1]) & (1 << bit):
						partner.closet.append("wear%d%d" % [bit / 3, bit % 3 + 1])
			for rec in world.get("estate", {}).values():
				if rec.get("lease", {}).get("tenant", "") == p.household.id: rec.erase("lease")
		return response
	if a.begins_with("introduce:"):
		var args = a.split(":")
		if args.size() != 4: return "Нет собеседника"
		for part in args.slice(1):
			if not part.is_valid_int() or part.length() > 5: return "Нет собеседника"
		return Residents.introduce(p, int(args[1]), 480 + int(world.seconds * 0.8), Vector2(int(args[2]), int(args[3])) / 4)
	if a.begins_with("smalltalk:"): return preload("res://street_chat.gd").reply(p, a.split(":"), 480 + int(world.seconds * 0.8))
	if a.begins_with("social:"): return Residents.act(p, a, 480 + int(world.seconds * 0.8))
	if a.begins_with("wear:"): return Fashion.wear(p, a.trim_prefix("wear:"))
	if a.begins_with("outfit:"): return Residents.outfit(p, a.trim_prefix("outfit:"))
	if a == "home_light" and p.place == "home" and p.room:
		p.lighting = (int(p.get("lighting", 0)) + 1) % 3
		return ["Свет выключен", "Включены бра", "Бра и потолочный свет"][p.lighting]
	if a.begins_with("order_decor:"):
		var k = a.trim_prefix("order_decor:")
		if not Interior.product(k) or p.get("furniture", {}).has(k): return "Проверьте заказ"
		if k.contains("~") and not Interior.owns_plot(p): return "Нужна квартира со свободным планом"
		var price = Interior.price(k)
		if p.cash < price: return "Недостаточно денег"
		if not p.has("furniture"): p.furniture = {}
		p.furniture[k] = true
		if p.has("wear"): p.wear.erase(k)
		p.cash -= price
		history.erase(str(int(p.id)))
		return Interior.name_of(k) + " • на складе"
	if a.begins_with("supply:") or a.begins_with("delivery:"): return Supplies.buy(p, a)
	if a.begins_with("build:") or (a.begins_with("flat:") and a.get_slice(":", 3) in ["place", "buy", "sell", "store", "fine", "finebuy"]): return renovate(p, a)
	if a.begins_with("estate:") or a.begins_with("rent"): history.erase(str(int(p.get("id", -1))))
	if a.begins_with("flat:"): return preload("res://interior.gd").apply(p, a, prices)
	if not world.has("estate"): world.estate = {}
	if a == "house_stairs":
		if p.place != "home" or p.room < 30 or not world.estate.get(str(int(p.room)), {}).get("upper", false): return "Нет лестницы"
		history.erase(str(int(p.id)))
		return Housing.Market.switch_level(p)
	if a.begins_with("estate:"):
		return Housing.trade(p, a, world, prices)
	if a == "old_lobby":
		p.place = "lobby"
		p.tx = 24
		p.tz = 9
		return "Дом №7 • выберите этаж"
	if a.begins_with("porch:") and a.get_slice(":", 1).is_valid_int():
		return Housing.porch(p, int(a.get_slice(":", 1)))
	if a == "leave_flat" and p.place == "home" and p.room > 5:
		return Housing.porch(p, Housing.building(p.room))
	if a == "enter_flat" and p.place == "porch" and p.room > 5 and Housing.building(p.room) == p.porch:
		return Housing.enter(p)
	if a.begins_with("rent") and a.substr(4).is_valid_int():
		return Housing.trade(p, "estate:rent:" + a.substr(4), world, prices, true)
	if a.begins_with("finish:") and p.place == "home" and p.room and a.get_slice(":", 1) in ["0", "1", "2", "3"]:
		p.finish = int(a.get_slice(":", 1))
		var estate = world.estate.get(str(int(p.room)), {})
		if estate.get("owner", -1) == p.id: estate.finish = p.finish
		return "Интерьер • " + Housing.FINISH[p.finish]
	if a in ["mobile:deposit", "mobile:withdraw"]:
		return City.apply(p, a.get_slice(":", 1), prices, true)
	if a.begins_with("taxi:"):
		var id = a.get_slice(":", 1)
		if not City.TAXI.has(id) or not p.has("tx") or not p.has("tz"): return "Нет заказа"
		var x = City.TAXI[id]
		if not (int(p.tx / 4.0) in City.TAXI.values() and int(p.tx) % 4 == 0): return "Нет заказа"
		if id in City.NORTH or id == "gallery":
			if p.tz != 20: return "Нет заказа"
			p.tx = -122 if id == "gallery" else x * 4
			p.tz = -52 if id == "gallery" else -80
		else:
			if p.tx == x * 4 or p.tz != (50 if x * 4 > p.tx else 20): return "Нет заказа"
			p.tx = x * 4
		p.place = City.place_at(Vector2(p.tx / 4.0, p.tz / 4.0))
		return "Такси прибыло • " + City.PLACES[id][0]
	if a == "ride":
		if not City.LINES.has(p.place): return "Сначала подойдите к остановке"
		p.erase("tx")
		p.erase("tz")
		p.place = City.LINES[p.place]
		return "Вы вышли • " + City.PLACES[p.place][0]
	if a.begins_with("go:") and a.count(":") == 2:
		var cell = Vector2i(int(a.get_slice(":", 1)), int(a.get_slice(":", 2)))
		if not roads.grid.region.has_point(cell) or roads.grid.is_point_solid(cell): return "Путь закрыт"
		p.tx = cell.x
		p.tz = cell.y
		p.place = City.place_at(Vector2(cell) / 4)
		return City.PLACES[p.place][0] if City.PLACES.has(p.place) else "Улица"
	if City.PLACES.has(a):
		p.erase("tx")
		p.erase("tz")
		p.place = a
		return City.PLACES[a][0]
	if City.SERVICES.get(p.place, {}).has(a): return City.apply(p, a, prices)
	if p.place == "square" and a == "bench":
		p.pose = "sit"
		p.comfort = 95
		p.energy = max(p.energy, 80)
		return "Отдых на скамейке"
	if p.place == "cafe":
		if a == "shift" and not p.shift:
			if p.hunger >= 95 and p.cash >= prices.food: return "Сначала пообедайте в кафе"
			if p.energy < 20: return "Отдохните на площади"
			p.shift = true
			return "Анна: Подайте кофе за третий столик"
		if a == "serve" and p.shift:
			p.shift = false
			p.cash += prices.pay
			p.energy -= 20
			p.clean = max(0, p.clean - 15)
			p.fun = max(0, p.fun - 10)
			p.hunger = min(100, p.hunger + 15)
			return "Смена завершена • +%d ₽" % prices.pay
		if a == "food":
			if p.cash < prices.food: return "Недостаточно денег"
			p.cash -= prices.food
			p.hunger = max(0, p.hunger - 45)
			return "Обед в кафе"
	if p.place == "home":
		if p.get("plans", {}).get(str(int(p.room)), {}).has("tiles") and a in ["rest", "nap", "wash", "toilet", "make", "watch", "cook", "soup", "snack", "tidy"]: return "Коснитесь предмета в квартире"
		if a == "rest" and p.room:
			p.pose = "sleep"
			p.made = false
			p.comfort = 100
			p.energy = 100
			return "Вы отдохнули дома"
	return Life.apply(p, a, prices)
