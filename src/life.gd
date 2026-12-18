extends RefCounted

const NEEDS = {"hunger": "Сытость", "energy": "Энергия", "clean": "Гигиена", "social": "Общение", "fun": "Досуг", "comfort": "Комфорт", "wc": "Туалет"}
const RATE = {"hunger": -2, "energy": 1, "clean": 1.5, "social": 1, "fun": 1.2, "comfort": 0.8, "wc": 2}
const HOUSE_ITEMS = ["bed", "fridge", "stove", "bath", "wc", "tv", "rug"]
const SPOTS = {
	"stove": ["Плита", Vector3(2.73, 1, - 0.65), Vector2(3.75, - 0.65), ["cook", "soup"]], 
	"wc": ["Туалет", Vector3(5.17, 0.7, -4), Vector2(5, -2.5), ["toilet"]], 
	"rug": ["Ковёр", Vector3(6, 0.14, - 0.45), Vector2(6, - 0.5), ["tidy"]], 
	"anna": ["Анна", Vector3(-7, 1.6, -3.45), Vector2(-7, -1.25), ["talk", "shift"]], 
	"table": ["Столик №3", Vector3(-3.5, 1, -1.8), Vector2(-4, - 0.5), ["serve", "food"]], 
	"bench": ["Скамейка", Vector3(0, 0.65, 4), Vector2(0, 3), ["bench"]], 
	"bed": ["Кровать", Vector3(7, 1, -3), Vector2(7, -1.25), ["rest", "nap", "make"]], 
	"fridge": ["Холодильник", Vector3(3, 1, -3.9), Vector2(3, -2.5), ["open", "snack"]], 
	"bath": ["Душевая", Vector3(4.26, 1, -3.95), Vector2(4.25, -2.5), ["wash"]], 
	"tv": ["Телевизор", Vector3(9.25, 1.25, -1.65), Vector2(9, - 0.5), ["watch"]]}
const VERBS = {"tidy": "Пропылесосить", "soup": "Сварить суп", "talk": "Поговорить", "shift": "Взять смену", "food": "Обед", "serve": "Подать кофе", "bench": "Присесть", "rest": "Лечь спать", "nap": "Отдохнуть", "make": "Заправить кровать", "open": "Открыть", "snack": "Взять еду", "cook": "Приготовить ужин", "wash": "Принять душ", "toilet": "В туалет", "watch": "Смотреть ТВ", "square": "Площадь", "home": "Дом", "cafe": "Кафе", "fast": "Ускорить", "normal": "Замедлить"}
const HAIR = ["49332e", "ce8c4e", "252635", "e7c491"]
const SKIN = ["efba8f", "bc7954", "80513d", "f7d2ac"]

static func safe_index(value, count):
	if typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 0 and value < count and value == int(value):
		return int(value)
	return 0

# Render a copy so reading a legacy appearance never changes the save.
static func safe_style(raw):
	var result = [0, 0, 0, 0, 0, 0, 0, 0]
	if raw is Array:
		const LIMITS = [2, 3, 4, 4, 3, 3, 4, 256]
		for i in range(mini(raw.size(), result.size())):
			result[i] = safe_index(raw[i], LIMITS[i])
	return result

static func prepare(p):
	for k in RATE:
		if not p.has(k): p[k] = 85
	if not p.has("finish"): p.finish = 0
	if not p.has("stock"): p.stock = 2
	if not p.has("style"): p.style = [0, 0, 0, 0]

static func advance(p, steps):
	prepare(p)
	for k in RATE: p[k] = clamp(p[k] - RATE[k] * steps, 0, 100)

static func apply(p, a, prices):
	if a.begins_with("style:"):
		var parts = a.split(":")
		if parts.size() not in [6, 8]: return "Проверьте внешность"
		var values = []
		for i in range(1, parts.size()):
			if not parts[i].is_valid_int() or int(parts[i]) < 0 or int(parts[i]) > [0, 1, 2, 3, 3, 2, 2, 2][i]: return "Проверьте внешность"
			values.append(int(parts[i]))
		p.look = values[4]
		values.remove_at(4)
		if values.size() > 4: values.append(p.style[6] if p.style.size() > 6 else 0)
		if p.style.size() > 7:
			if values.size() == 4: values.append_array(p.style.slice(4, 7))
			values.append(p.style[7])
		p.style = values
		return "Внешность сохранена"
	if a == "talk" and p.place == "cafe":
		p.social = 100
		p.fun = min(100, p.fun + 15)
		return "Анна: Заходи на кофе после смены!"
	if p.place != "home" or not p.room: return "Сначала снимите квартиру"
	match a:
		"open": return "В холодильнике порций: %d" % p.stock
		"snack":
			if p.stock < 1: return "Нет еды. Приготовьте ужин"
			p.stock -= 1
			p.hunger = max(0, p.hunger - 40)
			p.wc = max(0, p.wc - 8)
			return "Вы перекусили"
		"tidy":
			p.comfort = 100
			return "В квартире чисто"
		"soup":
			if p.stock >= 6: return "Холодильник полон"
			if p.cash < prices.soup: return "Недостаточно денег"
			p.cash -= prices.soup
			p.stock += 1
			p.hunger = max(0, p.hunger - 25)
			return "Суп готов • осталось порций: %d" % p.stock
		"cook":
			if p.stock >= 6: return "Холодильник полон"
			if p.cash < prices.cook: return "Недостаточно денег"
			p.cash -= prices.cook
			p.stock = min(6, p.stock + 2)
			p.hunger = max(0, p.hunger - 35)
			return "Ужин готов • осталось порций: %d" % p.stock
		"wash":
			p.clean = 100
			return "Вы приняли душ"
		"toilet":
			p.wc = 100
			return "Вы посетили туалет"
		"watch":
			p.fun = 100
			p.comfort = min(100, p.comfort + 20)
			return "Вы посмотрели фильм"
		"nap":
			p.energy = min(100, p.energy + 35)
			p.comfort = 100
			return "Вы отдохнули"
		"make":
			p.comfort = 100
			p.made = true
			return "Кровать заправлена"
	return "Действие недоступно"
