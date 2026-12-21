extends RefCounted
const City = preload("res://city.gd")

const CAST = [
	["Вера", "gallery", "square", "roses", "art", "Художница", "Мечтательная"], 
	["Марк", "bank", "park", "quay", "music", "Экономист", "Сдержанный"], 
	["Алиса", "bakery", "cafe", "park", "food", "Кондитер", "Весёлая"], 
	["Тимур", "clinic", "birch", "pines", "hike", "Врач", "Спокойный"], 
	["Лада", "atelier", "square", "lilac", "music", "Модельер", "Открытая"], 
	["Илья", "market", "linden", "court", "food", "Продавец", "Общительный"], 
	["Нина", "cafe", "roses", "orchard", "hike", "Бариста", "Любознательная"], 
	["Денис", "marina", "quay", "vista", "art", "Архитектор", "Задумчивый"]]
const TOPICS = {"art": "Живопись", "music": "Музыка", "food": "Кулинария", "hike": "Прогулки"}
const REPLIES = ["Я пишу розарий на закате. Хочешь посмотреть?", "Люблю джаз. У воды он звучит иначе.", "Мой секрет — цедра лимона в тесте.", "Лучше гор могут быть только горы!", "Шью под старые пластинки.", "По выходным пеку хлеб с травами.", "Пойдём как-нибудь в яблоневый сад!", "Рисую старые фасады у пристани."]
const OUTFITS = ["Мой костюм", "Мята • кеды", "Вишня • ботинки", "Индиго • кроссовки"]
const COST = [0, 350, 480, 650]
const NAMES = ["Катя", "Олег", "Юля", "Артём", "Ася", "Алексей", "Жанна", "Стас", "Инга", "Саша", "Маша", "Максим", "Рита", "Никита", "Оля", "Егор", "Полина", "Роман", "Света", "Вадим", "Таня", "Виктор", "Лена", "Ян", "Яна", "Антон", "Кира", "Глеб"]
const COUNT = 176
static func citizen(i):
	if i < 8: return CAST[i]
	var n = i - 8
	var info = CAST[(n + 2 * (n / 8)) % 8].duplicate()
	info[0] = NAMES[n % NAMES.size()] + " " + ["А.", "Б.", "К.", "М.", "П.", "С."][n / NAMES.size()]
	info[6] = CAST[(n + 2 * (n / 4)) % 8][6]
	return info

static func age(i): return 19 + (i * 17 + 7) % 42

static func introduce(p, n, m, pos):
	if n < 0 or n >= COUNT - 8 or (p.room and p.place == "home"): return "Нет собеседника"
	var here = Vector2(p.tx, p.tz) / 4 if p.has("tx") else City.PLACES.get(p.place, ["", Vector2.INF])[1]
	if here.distance_to(pos) > 3.5: return "Подойдите ближе"
	var id = str(n + 8)
	for generation in p.get("lineage", []):
		if generation.id == id: return "В памяти семьи"
	if p.get("household", {}).get("id", "") == id: return "Вы уже семья"
	if not p.has("friends"): p.friends = {}
	if not p.friends.has(id):
		p.friends[id] = {"bond": 10, "love": 0, "memory": [[m, "meet", "Познакомились на улице"]], "times": {"meet": m}}
	p.encounter = {"id": id, "until": m + 60, "x": pos.x, "z": pos.y}
	return "Приятно познакомиться!"

static func style(i): return [1 - i % 2, i % 3, (i + 1) % 4, (i / 2) % 4, i % 3, (i + 1) % 3, 1 + i % 3]
static func look(i): return i % 3
static func stage(r):
	if r.get("love", 0) >= 60: return "Любовь"
	if r.get("love", 0) > 0: return "Симпатия"
	return "Дружба" if r.get("bond", 0) >= 35 else ("Знакомство" if r else "Незнакомы")

static func schedule(i, minute):
	var row = citizen(i)
	var weekend = int(minute / 1440) % 7 >= 5
	var shift = i % 4 * 15
	var work = row[3] if weekend else row[1]
	var stops = [[0, "yard", "Дома"], [410 + shift, row[2], "Прогулка"], [550 + shift, work, "Отдых" if weekend else "На работе"], [760 + shift, "cafe" if i % 2 else "park", "Перерыв"], [840 + shift, work, "Отдых" if weekend else "На работе"], [1020 + shift, "market" if i % 2 else "bakery", "Покупки"], [1110 + shift, row[3], "Отдых"], [1280 + shift, "yard", "Дома"]]
	var now = int(minute) % 1440
	for j in range(stops.size() - 1, -1, -1):
		var stop = stops[j]
		if now < stop[0]: continue
		var from = stops[maxi(0, j - 1)][1]
		var fraction = clampf((now - stop[0]) / 35.0, 0, 1) if from != stop[1] else 1.0
		return [stop[1], "В пути" if fraction < 1 else stop[2], from, fraction]

static func meeting(p, i, m):
	var event = p.get("meeting", {})
	return event if event.get("id", "") == str(i) and event.get("until", 0) > m else {}

static func status(p, i, m):
	for generation in p.get("lineage", []):
		if generation.id == str(i): return ["home", "В памяти семьи", "home", 1.0]
	if p.get("household", {}).get("id", "") == str(i): return ["home", "В семье", "home", 1.0]
	var event = meeting(p, i, m)
	if event: return [event.place, event.title, event.place, 1.0]
	var e = p.get("encounter", {})
	if e.get("id", "") == str(i) and m < e.until:
		return ["square", "Разговор на улице", "square", 1.0, Vector2(e.x, e.z)]
	return schedule(i, m)

## Roles are selected from actual profession + schedule, not from a random costume.
static func work_uniform(i: int, state: Array) -> String:
	if i < 0 or i >= COUNT or state.size() < 4 or state[1] != "На работе" or float(state[3]) < 1.0: return ""
	var row = citizen(i)
	if state[0] != row[1]: return ""
	return {"Бариста":"barista", "Курьер":"courier", "Продавец":"clerk", "Экономист":"office", "Бухгалтер":"office", "Уборщик":"cleaner"}.get(row[5], "")

static func close_by(p, state):
	if state.size() > 4:
		var here = Vector2(p.tx, p.tz) / 4 if p.has("tx") else City.PLACES.get(p.place, ["", Vector2.INF])[1]
		return here.distance_to(state[4]) <= 3.5 and not (p.place == "home" and p.room)
	if state[3] < 1: return false
	if state[0] == "home": return p.place == "home" and p.room > 0
	if p.place != state[0]: return false
	if p.has("tx") and Vector2(p.tx, p.tz).distance_to(City.PLACES[state[0]][1] * 4) > 17: return false
	return true

static func outfit(p, id):
	if id not in ["0", "1", "2", "3"]: return "Нет комплекта"
	var i = int(id)
	var owned = p.get("closet", [])
	if i and not owned.has(id):
		if p.place != "atelier": return "Покупка только в ателье"
		if p.cash < COST[i]: return "Недостаточно денег"
		p.cash -= COST[i]
		owned.append(id)
		p.closet = owned
	while p.style.size() < 7: p.style.append(0)
	p.style[6] = i
	if p.style.size() > 7: p.style[7] = 0
	return "Вы надели комплект • " + OUTFITS[i]

static func invitation(p, m):
	var day = int(m / 1440)
	if int(m) % 1440 < 1080 or int(m) % 1440 >= 1260 or p.get("invitation_day", -1) == day: return ""
	if p.get("meeting", {}).get("until", 0) > m: return ""
	for id in p.get("friends", {}):
		if id == p.get("household", {}).get("id", ""): continue
		var r = p.friends[id]
		if r.get("phone", false) and r.get("love", 0) >= 10 and r.get("bond", 0) >= 35 and not r.get("offended", false):
			if schedule(int(id), m)[1] != "На работе": return id
	return ""

static func act(p, cmd, m, authoritative_state: Array = []):
	var parts = cmd.split(":")
	if parts.size() != 3 or not parts[1].is_valid_int(): return "Нет адресата"
	var id = parts[1]
	var i = int(id)
	if i < 0 or i >= COUNT or (i >= 8 and not p.get("friends", {}).has(id)) or id != str(i): return "Нет адресата"
	if p.get("household", {}).get("id", "") == id: return "Откройте раздел «Семья»"
	for generation in p.get("lineage", []):
		if generation.id == id: return "В памяти семьи"
	var op = parts[2]
	var row = citizen(i)
	if op in ["accept", "decline"]:
		if invitation(p, m) != id: return "Приглашение истекло"
		if op == "decline":
			p.invitation_day = int(m / 1440)
			return "Может быть, в другой раз!"
		op = "garden"
	var state = status(p, i, m) if authoritative_state.is_empty() or meeting(p, i, m) else authoritative_state
	var near = close_by(p, state)
	var book = p.get("friends", {})
	var r = book.get(id, {}).duplicate(true)
	var result = ""
	if op == "leave":
		if not meeting(p, i, m): return "Встреча завершена"
		p.erase("meeting")
		return "До встречи!"
	if op == "meet":
		if not near or state[0] == "yard": return "Сначала встретьтесь в городе"
		if r: return "Вы уже знакомы"
		r = {"bond": 10, "love": 0, "memory": [], "times": {}}
		result = "Привет! Давай обменяемся номерами."
	else:
		if not r and op == "knock" and near and state[0] == "yard": return "Кто там? Я не открываю незнакомым."
		if not r: return "Сначала познакомьтесь"
		if m - r.times.get(op, -10000) < 30: return "Повторите через %d мин." % (30 - m + r.times[op])
		if op in TOPICS or op in ["gift", "argue", "flirt", "tea", "kiss", "sorry"]:
			if not near: return "Нужна личная встреча"
		if op in TOPICS:
			r.bond += 14 if op == row[4] else 5
			result = REPLIES[(i if i < 8 else i - 8 + 2 * ((i - 8) / 8)) % 8] if op == row[4] else "Интересно! А я люблю " + TOPICS[row[4]].to_lower() + "."
		else:
			match op:
				"call", "text", "hello", "plan":
					if not r.get("phone", false): return "Обменяйтесь номерами"
					if int(m) % 1440 < 390: return "Абонент спит"
					r.bond += 4
					result = {"call": "Алло! Радуюсь твоему звонку.", "text": "Привет! Я сейчас здесь • " + City.PLACES[state[0]][0], "hello": "Привет! Как хорошо, что ты пишешь.", "plan": "Моё любимое место — " + City.PLACES[row[3]][0]}[op]
				"number":
					if not near or r.get("phone", false): return "Номер недоступен"
					r.phone = true
					r.bond += 6
					result = "Запиши мой номер • %d" % (8101 + i)
				"gift":
					if p.cash < 100: return "Недостаточно денег"
					p.cash -= 100
					r.bond += 12
					result = "Спасибо за цветы! Очень приятно."
				"argue":
					r.bond -= 15
					r.love -= 10
					r.offended = true
					result = "Обидно это слышать."
				"sorry":
					if not r.get("offended", false): return "Вы не в ссоре"
					r.offended = false
					r.bond += 8
					result = "Мир? Давай забудем об этом."
				"flirt", "kiss":
					if r.bond < 35 or r.get("offended", false): return "Давай пока останемся друзьями."
					if op == "kiss" and state[1] != "Свидание": return "Сначала пригласи меня на свидание."
					r.love += 30 if op == "kiss" else 15
					result = "Ты мне тоже нравишься!"
				"date", "garden", "invite", "knock":
					if p.get("meeting", {}).get("until", 0) > m: return "Сначала завершите встречу"
					if r.bond < 35 or r.get("offended", false): return "Лучше познакомимся поближе."
					if not near and not r.get("phone", false): return "Сначала обменяйтесь номерами"
					if state[1] == "На работе" or int(m) % 1440 < 390: return "Сейчас не могу. Давай вечером!"
					if op == "invite" and (p.place != "home" or not p.room): return "Вернитесь в свою квартиру"
					if op == "knock" and (state[0] != "yard" or not near): return "Дверь закрыта"
					if op in ["date", "garden"] and r.love < 10: return "Сначала расскажи о симпатии."
					var place = {"garden": "lilac", "date": "park", "invite": "home", "knock": "yard"}[op]
					var title = {"garden": "Свидание", "date": "Свидание", "invite": "В гостях", "knock": "Визит"}[op]
					p.erase("encounter")
					p.meeting = {"id": id, "place": place, "title": title, "until": m + 120}
					result = {"garden": "Встретимся у фонтана в сквере!", "date": "Жду в Озёрном парке!", "invite": "Спасибо за приглашение!", "knock": "Заходи на чай!"}[op]
				"tea":
					if not meeting(p, i, m): return "Нужна встреча"
					r.bond += 10
					if state[1] == "Свидание": r.love += 15
					p.fun = mini(100, p.fun + 15)
					result = "Как хорошо посидеть вдвоём!"
				_: return "Нет такого действия"
	r.bond = clampi(r.bond, 0, 100)
	r.love = clampi(r.love, 0, 100)
	if op in ["argue", "sorry", "gift", "tea"]:
		p.reputation = clampi(p.get("reputation", 50) + (-4 if op == "argue" else 1), 0, 100)
	if op in ["garden", "date"]: p.invitation_day = int(m / 1440)
	if op == "kiss" and p.has("household") and not p.household.upset:
		var h = p.household
		h.upset = true
		p.reputation = maxi(0, p.get("reputation", 50) - 10)
		h.love = max(0, h.love - 15)
		h.memory.push_front([m, "Ревность • поцелуй с другим человеком"])
		if h.memory.size() > 32: h.memory.pop_back()
	r.times[op] = m
	r.memory.append([m, op, result])
	if r.memory.size() > 12: r.memory.pop_front()
	book[id] = r
	p.friends = book
	p.social = clampi(p.social + (-8 if op == "argue" else 8), 0, 100)
	return result
