extends RefCounted
const R = preload("res://residents.gd")
const C = preload("res://community.gd")
const TITLES = {"call": "Позвонить", "hello": "Как дела?", "text": "Где ты сейчас?", "plan": "Куда любишь ходить?", "date": "Встретимся в парке?", "garden": "Прогуляемся в сквере?", "invite": "Зайдёшь в гости?", "number": "Обменяемся номерами?", "flowers": "Цветы для тебя", "heart": "Ты мне нравишься", "miss": "Скучаю по тебе", "love": "Я тебя люблю", "accept": "Давай встретимся!", "decline": "В другой раз"}
const LIMIT = 48

static func family(p, id):
	return p.get("household", {}).get("id", "") == id

static func contact(p, id):
	if family(p, id):
		var h = p.household
		if h.partner_active: return h.get("reverse", {})
	return p.get("friends", {}).get(id, {})

static func title(p, id):
	return p.household.other.name if family(p, id) else R.citizen(int(id))[0]

static func ids(p):
	var list = p.get("friends", {}).keys()
	if p.has("household") and not list.has(p.household.id): list.append(p.household.id)
	return list

static func online(p, id, m):
	if int(m) % 1440 < 390: return false
	return family(p, id) or R.status(p, int(id), m)[1] != "На работе"

static func mood(p, id, m):
	var r = contact(p, id)
	if family(p, id):
		var h = p.household
		if h.upset: return "Обида"
		if h.other.energy < 25: return "Усталость"
		if h.love >= 60: return "Влюблённость"
	elif r.get("offended", false): return "Обида"
	if int(m) % 1440 < 390: return "Сонное настроение"
	if r.get("love", 0) >= 60: return "Влюблённость"
	if r.get("bond", 0) >= 30: return "Хорошее настроение"
	return "Спокойное настроение"

static func history(r):
	if r.has("messages"): return r.messages
	var log = []
	for entry in r.get("memory", []):
		var op = entry[1]
		if op == "write":
			var parts = entry[2].split("\n", true, 1)
			log.append([entry[0], true, parts[0].trim_prefix("Вы • ")])
			if parts.size() > 1: log.append([entry[0], false, parts[1].substr(parts[1].find(" • ") + 3) if " • " in parts[1] else parts[1]])
		elif TITLES.has(op):
			log.append([entry[0], true, TITLES[op]])
			log.append([entry[0], false, entry[2]])
	return log

static func append(r, m, mine, text):
	if not r.has("messages"): r.messages = history(r)
	r.messages.append([m, mine, text])
	while r.messages.size() > LIMIT: r.messages.pop_front()

static func incoming(p, m):
	var day = int(m / 1440)
	if int(m) % 1440 < 1080 or int(m) % 1440 >= 1260 or p.get("mail_day", -1) == day: return
	var id = R.invitation(p, m)
	var invitation = id != ""
	if not invitation:
		for key in p.get("friends", {}):
			if not family(p, key) and p.friends[key].get("phone", false) and online(p, key, m):
				id = key
				break
	if id == "": return
	var r = p.friends[id]
	var text = "Есть время? Давай встретимся у фонтана в Сиреневом сквере!" if invitation else "Привет! Как прошёл день?"
	if r.get("offended", false): text = "Я всё ещё переживаю из-за нашей ссоры. Поговорим при встрече?"
	elif not invitation and day % 2: text = R.REPLIES[int(id) % 8]
	append(r, m, false, text)
	r.unread = r.get("unread", 0) + 1
	p.mail_day = day

static func act(p, a, m):
	var id = a.get_slice(":", 1)
	var op = a.get_slice(":", 2)
	if not id.is_valid_int() or int(id) < 0 or int(id) >= R.COUNT or str(int(id)) != id: return "Нет адресата"
	var partner = family(p, id)
	if partner and p.household.partner_active and not p.household.has("reverse"): p.household.reverse = {}
	var r = contact(p, id)
	if not partner and not r: return "Сначала познакомьтесь"
	if op == "read":
		r.unread = 0
		return p.get("msg", "")
	var msg = a.trim_prefix("mail:" + id + ":write:").strip_edges().replace("\n", " ").left(80) if op == "write" else TITLES.get(op, "")
	if msg.is_empty(): return "Введите сообщение"
	if not partner and not r.get("phone", false) and op not in ["number", "write"]: return "Сначала обменяйтесь номерами"
	if op == "write" and not a.begins_with("mail:" + id + ":write:"): return "Введите сообщение"
	if not r.has("messages"): r.messages = history(r)
	var reply = ""
	if partner:
		var h = p.household
		if op not in ["flowers", "write", "text", "miss", "love", "hello", "call"]: return "Нет такого действия"
		if op == "flowers":
			if m - h.last.get("flowers", -100) < 30: return "Попробуйте позже"
			if p.cash < 100: return "Недостаточно денег"
			p.cash -= 100
			h.last.flowers = m
			h.love = mini(100, h.love + 5)
			reply = "Спасибо за цветы!"
		elif op == "call": reply = "Алло! Как ты? Я дома."
		elif op == "text": reply = "Я дома. " + h.activity
		else: reply = "Нам надо помириться." if h.upset else ("И я тебя люблю!" if op == "love" else "Мне приятно, что ты пишешь. Жду тебя дома!")
	elif op == "write":
		var before = r.get("times", {}).get("write", -100)
		reply = C.talk(p, id, msg, m)
		if before == r.times.get("write", -100): return reply
	elif op in ["flowers", "heart", "love", "miss"]:
		if m - r.times.get(op, -100) < 30: return "Попробуйте позже"
		if r.get("offended", false): reply = "Давай сначала помиримся."
		elif op == "flowers":
			if p.cash < 100: return "Недостаточно денег"
			p.cash -= 100
			r.bond = mini(100, r.bond + 12)
			reply = "Спасибо за цветы! Очень приятно."
		elif r.bond < 35: reply = "Давай пока останемся друзьями."
		elif op == "love" and r.love < 60: reply = "Мне нужно ещё немного времени."
		else:
			r.love = mini(100, r.love + 10)
			reply = "Я тоже скучаю!" if op == "miss" else ("Я тоже тебя люблю!" if op == "love" else "Это взаимно!")
		r.times[op] = m
	else:
		reply = R.act(p, "social:" + id + ":" + op, m)
		r = contact(p, id)
	append(r, m, true, msg)
	append(r, m, false, reply)
	r.unread = 0
	return reply
