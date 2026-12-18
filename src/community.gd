extends RefCounted
const R = preload("res://residents.gd")
const H = preload("res://household.gd")
const COURSES = ["Курсы", "Колледж", "Университет", "Диплом"]
const JOBS = ["Стажёр", "Помощник", "Специалист", "Руководитель"]
const QUESTIONS = [
	["Сколько минут в трёх часах?", ["120", "180", "240"], 1], 
	["Скидка 15 % от 200 ₽ составит…", ["30 ₽", "15 ₽", "45 ₽"], 0], 
	["Какова площадь участка 9 × 12 м?", ["42 м²", "96 м²", "108 м²"], 2]]
var voice = {}
var serial = 0

static func progress(p, steps, minute):
	if not p.has("since"): p.since = minute
	var sick = p.hunger > 85 or p.energy < 15 or p.clean < 15
	p.health = clampi(p.get("health", 100) + steps * (-2 if sick else 1), 1, 100)

static func age(p, m):
	return p.get("age", 24) + maxi(0, int((m - p.get("since", m)) / 1440))

static func talk(p, id, msg, m):
	if not id.is_valid_int() or int(id) not in range(R.COUNT) or p.get("household", {}).get("id", "") == id or msg.is_empty(): return "Проверьте сообщение"
	var r = p.get("friends", {}).get(id, {})
	if not r or ( not r.get("phone", false) and not R.close_by(p, R.status(p, int(id), m))): return "Нужна встреча или номер"
	if not r.get("times") is Dictionary: r.times = {}
	if not r.get("memory") is Array: r.memory = []
	if m - r.times.get("write", -100) < 10: return "Подождите ответа"
	var row = R.citizen(int(id))
	var text = msg.to_lower()
	var answers = ["Мне хочется узнать больше. Как насчёт прогулки?", "Давай обсудим это за кофе.", "Здорово! Как прошёл твой день?", "Понимаю. А как ты к этому относишься?", "Мне интересно! Расскажешь подробнее?", "Вот это история! Надо встретиться.", "Спасибо, что делишься со мной.", "Давай поговорим об этом на прогулке."]
	var response = "Скучаю! Как насчёт прогулки?" if r.love > 0 else answers[int(id) % answers.size()]
	if r.get("offended", false): response = "Я всё ещё сержусь. Давай поговорим лично."
	elif "слух" in text:
		response = "О тебе хорошо отзываются." if p.get("reputation", 50) >= 50 else "Говорят, ты часто ссоришься."
		p.reputation = clampi(p.get("reputation", 50) + (1 if p.get("reputation", 50) >= 50 else -1), 0, 100)
	elif "скуч" in text and r.love > 0: response = "Я тоже скучаю. Давай увидимся!"
	elif "дела" in text: response = "Дела отлично!" if r.bond >= 35 else "Неплохо. А у тебя?"
	elif "работ" in text: response = "Моя профессия • " + row[5]
	elif "увлеч" in text or "любишь" in text: response = "Мне нравится тема «" + R.TOPICS[row[4]] + "»."
	elif "помни" in text and r.memory: response = "Помню нашу встречу в день " + str(1 + int(r.memory[0][0] / 1440)) + "."
	elif "привет" in text: response = "Привет, " + p.name + "! Как проходит день?"
	r.times.write = m
	r.bond = mini(100, r.bond + 2)
	r.memory.append([m, "write", "Вы • " + msg + "\n" + row[0] + " • " + response])
	if r.memory.size() > 12: r.memory.pop_front()
	return response

func act(host, p, a, m):
	var op = a.get_slice(":", 1)
	var arg = a.trim_prefix("community:" + op + ":")
	var level = int(p.get("degree", 0))
	var day = int(m / 1440)
	match op:
		"order": return contract(p, arg, m)
		"study":
			if level >= 3 or arg.get_slice(":", 0) != str(level): return "Обновите задание"
			if p.energy < 10: return "Сначала отдохните"
			p.energy -= 10
			if arg.get_slice(":", 1) != str(QUESTIONS[level][2]): return "Попробуйте ещё раз"
			p.degree = level + 1
			return "Зачёт • " + COURSES[level]
		"job":
			if p.get("worked", -1) == day: return "Смена уже завершена"
			if p.get("health", 100) < 35 or p.energy < 25: return "Сначала восстановите силы"
			var pay = 100 + level * 75
			p.worked = day
			p.energy -= 25
			p.cash += pay
			return JOBS[level] + " • +%d ₽" % pay
		"doctor":
			if p.cash < 50: return "Не хватает 50 ₽"
			if p.get("health", 100) >= 100: return "Вы здоровы"
			p.cash -= 50
			p.health = 100
			return "Лечение завершено"
		"write":
			var id = arg.get_slice(":", 0)
			return talk(p, id, arg.trim_prefix(id + ":").strip_edges().left(80), m)
		"post", "chat":
			var message = arg.replace("\n", " ").replace("\r", " ").strip_edges().left(68)
			if not message: return "Введите текст"
			var feed = host.world.get(op, [])
			feed.push_front([p.name, message, m])
			if feed.size() > 16: feed.pop_back()
			host.world[op] = feed
			return "Отправлено"
		"voice":
			if arg.length() > 6800 or arg.length() < 80 or Marshalls.base64_to_raw(arg).is_empty(): return "Ошибка записи"
			serial += 1
			voice = {"from": p.name, "audio": arg, "number": serial}
			return "Запись доступна игрокам"
		"grant", "assist":
			var target = null
			for k in host.online:
				var candidate = host.world.players[k]
				if candidate.id != p.id and str(int(candidate.id)) == arg.get_slice(":", 0): target = candidate
			if not target: return "Игрок недоступен"
			if op == "grant":
				if not p.has("household"): return "Сначала создайте семью"
				var role = arg.get_slice(":", 1)
				if role not in ["none", "care", "bills"]: return "Нет такого права"
				if not p.has("access"): p.access = {}
				p.access[str(int(target.id))] = role
				return "Доступ изменён"
			var role = target.get("access", {}).get(str(int(p.id)), "none")
			var action = arg.get_slice(":", 1)
			if role == "none" or (action == "pay" and role != "bills") or action not in ["care", "cook", "chores", "pay"]: return "Нет доступа"
			return H.act(target, "family:" + action, m)
	return "Нет действия"


const ORDERS = [
	["Курьер", "bakery", "cafe", 1500, 12, "Доставить свежую выпечку"], 
	["Экспедитор", "market", "clinic", 2500, 20, "Отвезти продукты в больницу"], 
	["Снабженец", "market", "court", 4000, 30, "Доставить материалы во двор"]]

static func contract(p, arg, m):
	if arg == "cancel":
		p.erase("contract")
		return "Заказ отменён"
	if arg not in ["0", "1", "2"]: return "Заказ не найден"
	var id = int(arg)
	var job = ORDERS[id]
	if p.shift: return "Закончите смену в кафе"
	if not p.has("contract"):
		if p.place != job[1]: return "Заберите груз в пункте выдачи"
		if p.energy < job[4]: return "Отдохните на площади"
		p.contract = {"id": id, "start": m}
		return "Груз получен • " + job[5]
	if p.contract.id != id: return "Уже есть заказ"
	if p.place != job[2]: return "Доставьте груз по адресу"
	if m < p.contract.start + 2: return "Ещё в пути • продолжите заказ"
	p.erase("contract")
	p.energy = maxi(0, p.energy - job[4])
	p.cash += job[3]
	p.deliveries = int(p.get("deliveries", 0)) + 1
	return "Заказ сдан • +%d ₽" % job[3]
