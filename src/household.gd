extends RefCounted

const Interior = preload("res://interior.gd")
static func furnished(p, item):
	if not p.room: return false
	for k in Interior.layout(p, p.room):
		if Interior.base(k) == item: return true
	return false

const Bank = preload("res://bank_045.gd")
const Career = preload("res://career_045.gd")
const Life = preload("res://life.gd")
const R = preload("res://residents.gd")


const PERSONAL = ["name", "age", "since", "health", "degree", "worked", "contract", "deliveries", "reputation", "first_name", "look", "style", "closet", "cash", "savings", "shift", "friends", "street_talk", "invitation_day", "mail_day", "energy", "hunger", "clean", "social", "fun", "comfort", "wc", "career_045", "finance_045"]

static func exchange(p, h):
	var old = {}
	for field in PERSONAL:
		if p.has(field): old[field] = p[field]
		p.erase(field)
	p.merge(h.other, true)
	h.other = old
	h.partner_active = not h.partner_active
	p.erase("meeting")
	p.erase("encounter")
	p.erase("pose")

static func advance(p, steps, minute):
	if not p.has("household"): return
	var h = p.household
	var other = h.other
	Life.advance(other, steps)
	if not other.has("since"): other.since = minute
	other.health = clampi(other.get("health", 100) + steps * (-1 if other.hunger > 90 else 1), 1, 100)
	var day = int(minute / 1440)
	if not p.room: h.day = day
	if day > h.day:
		h.due += 100 * (day - h.day)
		h.day = day
	h.activity = "Отдыхает"
	if int(minute) % 1440 < 390 or other.energy < 35:
		h.activity = "Спит"
		other.energy = min(100, other.energy + steps * 6)
	elif other.hunger > 65 and p.stock > 0 and furnished(p, "stove"):
		h.activity = "Готовит еду"
		p.stock -= 1
		other.hunger = max(0, other.hunger - 60)
	elif other.clean < 55:
		h.activity = "Умывается"
		other.clean = 95
	elif h.chore and other.comfort < 65:
		h.activity = "Убирает квартиру"
		other.comfort = 100
		p.comfort = min(100, p.comfort + 15)
	child_tick(h, p, steps, minute)
	if h.get("due_birth", 0) > 0 and minute >= h.due_birth:
		h.activity = "Пора выбрать имя ребёнку"

static func act(p, cmd, m):
	var op = cmd.get_slice(":", 1)
	if op == "join":
		var id = cmd.get_slice(":", 2)
		if p.has("household") or not id.is_valid_int() or int(id) < 0 or int(id) >= R.COUNT or str(int(id)) != id: return "Переезд недоступен"
		var i = int(id)
		var event = R.meeting(p, i, m)
		if not p.room or p.place != "home" or event.get("place", "") != "home": return "Пригласите домой"
		var r = p.get("friends", {}).get(id, {})
		if r.get("love", 0) < 60 or r.get("offended", false): return "Пока рано • нужна любовь и мир"
		var other = {"age": R.age(i), "since": m, "name": R.citizen(i)[0], "look": R.look(i), "style": R.style(i), "cash": 0, "shift": false, "energy": 80, "hunger": 40}
		Life.prepare(other)
		other.erase("stock")
		other.erase("finish")
		p.household = {"id": id, "other": other, "partner_active": false, "fund": 0, "due": 0, "day": int(m / 1440), "activity": "Обживает дом", "chore": true, "stage": 0, "children": [], "memory": [], "love": r.love, "bond": r.bond, "upset": false, "last": {}}
		p.erase("meeting")
		p.erase("encounter")
		return remember(p.household, m, "Теперь живём вместе!")
	if not p.has("household"): return "Сначала предложите съехаться"
	var h = p.household
	match op:
		"goal":
			var raw = cmd.get_slice(":", 2)
			if cmd.count(":") != 2 or raw not in ["0", "5000", "10000"]: return "Выберите цель"
			h.goal_045 = int(raw)
			return "Цель бюджета обновлена"
		"deposit":
			if p.cash < 100: return "Нужно 100 ₽"
			p.cash -= 100
			h.fund += 100
			budget_log(h, m, "Взнос", 100)
			return "Внесено 100 ₽"
		"withdraw":
			if h.fund < 100: return "В кассе меньше 100 ₽"
			h.fund -= 100
			budget_log(h, m, "Изъятие", -100)
			p.cash += 100
			return "Получено 100 ₽"
		"pay":
			if h.due <= 0 or h.fund < h.due: return "Проверьте счёт и кассу"
			h.fund -= h.due
			budget_log(h, m, "Коммунальные услуги", -int(h.due))
			h.due = 0
			return "Коммунальные услуги оплачены"
	if p.place != "home" or not p.room: return "Вернитесь домой"
	if op == "successor":
		var index = cmd.get_slice(":", 2)
		if not index.is_valid_int(): return "Выберите наследника"
		return succession(p, int(index), m)
	if op == "child":
		var index = cmd.get_slice(":", 2)
		if not index.is_valid_int(): return "Нет ребёнка"
		return child_action(p, h, int(index), cmd.get_slice(":", 3), m)
	if op == "guest":
		var guest = cmd.get_slice(":", 2)
		var friend = p.get("friends", {}).get(guest, {})
		if h.stage != 2 or guest == h.id or not friend.get("phone", false): return "Нет приглашения"
		h.witness = guest
		return "Приглашение принято"
	if op == "surname":
		if h.stage != 3: return "Сначала зарегистрируйте брак"
		var surname = cmd.substr("family:surname:".length()).strip_edges().left(14)
		if surname.is_empty(): return "Введите фамилию"
		for actor in [p, h.other]:
			if not actor.has("first_name"): actor.first_name = actor.name
			actor.name = actor.first_name + " " + surname
		return remember(h, m, "Наша фамилия • " + surname)
	if op == "divorce":
		if h.stage != 3 or h.due > 0: return "Проверьте брак и погасите счета"
		var part = int(h.fund / 2)
		p.cash += h.fund - part
		h.other.cash += part
		h.fund = 0
		h.stage = 0
		h.division = {}
		var share = false
		for item in p.get("furniture", {}):
			if item not in h.get("before_wedding", []):
				h.division[item] = share
				share = not share
		h.love = 0
		h.upset = true
		for actor in [p, h.other]:
			if actor.has("first_name"): actor.name = actor.first_name
		return remember(h, m, "Развод • разделили сбережения")
	if op == "switch":
		if p.get("meeting", {}).get("until", 0) > m: return "Сначала завершите встречу"
		exchange(p, h)
		h.activity = "Дома"
		return "Управление • " + p.name
	if op == "chores":
		h.chore = not h.chore
		return "Обязанности изменены"
	if m - h.last.get(op, -1000) < 30: return "Повторите позже"
	var result = ""
	match op:
		"argue":
			if h.upset: return "Вы уже в ссоре"
			h.upset = true
			h.love = max(0, h.love - 10)
			result = "Мы поссорились"
		"sorry":
			if not h.upset: return "Вы в мире"
			h.upset = false
			result = "Мы помирились"
		"hug", "kiss":
			if h.upset or (op == "kiss" and h.love < 35): return "Давай сначала поговорим"
			h.love = min(100, h.love + 5)
			p.social = 100
			h.other.social = 100
			result = "Тёплые объятия" if op == "hug" else "Поцелуй"
		"cook":
			if not furnished(p, "stove"): return "Поставьте плиту"
			if p.stock < 2: return "Нужны две порции продуктов"
			p.stock -= 2
			p.hunger = 0
			h.other.hunger = 0
			result = "Вместе приготовили ужин"
		"sleep":
			if not furnished(p, "bed"): return "Поставьте кровать"
			p.energy = 100
			h.other.energy = 100
			result = "Отдохнули вместе"
		"rings", "propose", "wedding":
			var step = ["rings", "propose", "wedding"].find(op)
			if h.stage != step or h.upset or h.love < 60: return "Нужна любовь и мир"
			var cost = [500, 0, 1000][step]
			if h.fund < cost: return "Не хватает в общей кассе"
			h.fund -= cost
			h.stage += 1
			if op == "wedding": h.before_wedding = p.get("furniture", {}).keys()
			if op == "wedding" and h.has("witness"):
				p.meeting = {"id": h.witness, "place": "home", "title": "Свадьба", "until": m + 180}
				h.erase("witness")
			result = ["Кольца куплены", "Да! Мы помолвлены", "Сегодня наша свадьба!"][step]
		"plan":
			if h.upset or h.love < 60 or h.children.size() >= 2 or h.has("due_birth"): return "Сейчас не получится"
			h.due_birth = m + 4320
			result = "Ждём ребёнка!"
		"birth":
			if not h.has("due_birth") or m < h.due_birth: return "Ещё рано"
			var title = cmd.substr("family:birth:".length()).strip_edges().left(16)
			if title.is_empty(): return "Введите имя"
			var style = Life.safe_style(p.get("style"))
			var other_style = Life.safe_style(h.other.get("style"))
			style[1] = other_style[1]
			style[2] = other_style[2]
			h.children.append({"name": title, "born": m, "style": style, "look": h.other.look, "care": m, "parents": [p.name, h.other.name]})
			h.erase("due_birth")
			result = "Родился ребёнок • " + title
		"care":
			if not h.children: return "Нет детей"
			for child in h.children:
				child.care = m
				child.joy = 100
				child.clean = 100
			result = "Провели время с детьми"
		_: return "Неизвестное действие"
	h.last[op] = m
	return remember(h, m, result)

static func remember(h, m, result):
	h.memory.push_front([m, result])
	if h.memory.size() > 32: h.memory.pop_back()
	return result

static func child_action(p, h, index, op, m):
	if index < 0 or index >= h.children.size(): return "Выберите ребёнка"
	var c = h.children[index]
	var age = int((m - c.born) / 1440)
	var last = c.get("actions", {})
	if m - last.get(op, -1440) < 60: return "Дайте немного времени"
	match op:
		"meal":
			if p.stock < 1: return "Нужны продукты"
			p.stock -= 1
			c.food = 100
		"play": c.joy = 100
		"wash": c.clean = 100
		"lesson":
			if age < 3: return "Пока рано"
			c.grade = mini(5, c.get("grade", 0) + 1)
			c.joy = maxi(0, c.get("joy", 80) - 10)
		"treat":
			if p.cash < 50: return "Нужно 50 ₽"
			if c.get("health", 100) >= 100: return "Лечение не требуется"
			p.cash -= 50
			c.health = 100
		_: return "Нет действия"
	c.care = m
	last[op] = m
	c.actions = last
	return remember(h, m, c.name + " • " + {"meal": "Обед", "play": "Игра", "wash": "Купание", "lesson": "Занятие", "treat": "Лечение"}[op])

static func child_tick(h, p, steps, m):
	for child in h.children:
		child.food = maxi(0, child.get("food", 90) - steps)
		child.clean = maxi(0, child.get("clean", 90) - steps)
		child.joy = maxi(0, child.get("joy", 90) - steps)
		if child.food < 25 and p.stock > 0:
			p.stock -= 1
			child.food = 90
			child.care = m
			h.activity = "Кормит детей"
		var poorly = child.food < 15 or child.clean < 15
		child.health = clampi(child.get("health", 100) + steps * (-1 if poorly else 1), 1, 100)
		if child.joy < 20 or child.clean < 20:
			child.joy = 90
			child.clean = 90
			child.care = m
			h.activity = "Занимается детьми"

static func budget_log(h: Dictionary, m: int, title: String, amount: int):
	var rows = h.get("cash_history_045", [])
	if not rows is Array: rows = []
	rows.push_front({"day":int(m / 1440), "title":title, "amount":amount})
	if rows.size() > 24: rows.resize(24)
	h.cash_history_045 = rows


static func generation_ready(p, m):
	if not p.has("household"): return false
	var h = p.household
	if h.has("due_birth") or h.children.is_empty() or h.due > 0: return false
	for adult in [p, h.other]:
		if adult.get("age", 24) + int((m - adult.get("since", m)) / 1440) < 80: return false
	for child in h.children:
		if m - child.born < 18 * 1440: return false
	return true

static func succession(p, index, m):
	if not generation_ready(p, m) or index < 0 or index >= p.household.children.size(): return "Поколение ещё не готово"
	var h = p.household
	var child = h.children[index]
	var inherited_book := {}
	var old_career_day := maxi(int(Career.profile(p).paid_day), int(Career.profile(h.other).paid_day))
	var money = p.cash + h.other.cash + h.fund
	var previous_book = p.get("finance_045", {})
	var partner_book = h.other.get("finance_045", {})
	if not Bank.usable(previous_book) or not Bank.usable(partner_book): return "Сначала проверьте счета в банке"
	# Choose lossless behaviour: liquidate each product voluntarily before succession.
	# Ordinary savings still transfer through the existing inheritance path.
	for book in [previous_book, partner_book]:
		if book.has("deposit") or book.has("loan"): return "Перед сменой поколения закройте вклады и погасите займы обоих супругов"
	if not previous_book.is_empty(): inherited_book = previous_book
	if not p.has("lineage"): p.lineage = []
	var family = {"parents": [p.name, h.other.name], "children": [], "next": child.name, "time": m, "memory": h.memory, "contacts": [p.get("friends", {}), h.other.get("friends", {})], "id": h.id}
	for member in h.children: family.children.append(member.name)
	p.lineage.append(family)
	var bank = p.get("savings", 0) + h.other.get("savings", 0)
	for field in PERSONAL: p.erase(field)
	for field in ["meeting", "encounter", "household", "access", "pose"]: p.erase(field)
	p.merge({"name": child.name, "look": child.look, "style": child.style, "age": int((m - child.born) / 1440), "since": m, "health": child.get("health", 100), "degree": mini(2, int(child.get("grade", 0) / 2)), "cash": money, "savings": bank, "shift": false, "energy": 85, "hunger": 30})
	if not inherited_book.is_empty(): p.finance_045 = inherited_book
	if old_career_day >= 0:
		var new_career := Career.profile(p)
		new_career.paid_day = old_career_day
		p.career_045 = new_career
	Life.prepare(p)
	return "Продолжение рода • " + child.name
