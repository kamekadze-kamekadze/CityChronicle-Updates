extends RefCounted

const NORTH = {"linden": -17, "birch": 0, "dawn": 17, "orchard": 27}
const TAXI = {"market": -25, "bakery": -14, "cafe": -6, "square": -1, "home": 6, "bank": 14, "clinic": 25, "gallery": -27, "linden": -17, "birch": 0, "dawn": 17, "orchard": 27}
const LINES = {"west_bus": "east_exit", "east_bus": "west_exit"}
const PLACES = {
	"lilac": ["Сиреневый сквер", Vector2(0, -34), "795395"], 
	"yard": ["Дом соседей", Vector2(-23, -28), "a85745"], 
	"atelier": ["Магазин одежды", Vector2(23, -28), "82509a"], 
	"linden": ["Липовый двор", Vector2(-17, -20), "35795a"], 
	"birch": ["Берёзовая", Vector2(0, -28), "49756a"], 
	"dawn": ["Рассвет", Vector2(17, -20), "c87340"], 
	"orchard": ["Яблоневый сад", Vector2(27, -13), "b85870"], 
	"gallery": ["Галерея", Vector2(-30.5, -13), "ae5e36"], 
	"west_bus": ["Автобус →", Vector2(-10, 12.5), "146788"], 
	"east_bus": ["← Автобус", Vector2(10, 5), "146788"], 
	"east_exit": ["У банка", Vector2(10, 12.5), "146788"], 
	"west_exit": ["У кафе", Vector2(-10, 5), "146788"], 
	"arcade": ["Аркада", Vector2(-48, 24), "bd6843"], 
	"marina": ["Яхт-клуб", Vector2(-56, 46), "277a98"], 
	"roses": ["Розарий", Vector2(-38, 46), "bb5066"], 
	"pines": ["Сосновый бор", Vector2(42, 58), "387961"], 
	"camp": ["Привал", Vector2(66, 54), "c27744"], 
	"peak": ["Вершина", Vector2(90, 60), "647ca5"], 
	"quay": ["Набережная", Vector2(0, 46), "298eae"], 
	"court": ["Садовый двор", Vector2(-16, 60), "609342"], 
	"vista": ["Смотровая", Vector2(16, 60), "cf7042"], 
	"square": ["Площадь", Vector2(0, 2), "f1bb64"], 
	"cafe": ["Кафе «Липа»", Vector2(-6, - 0.5), "de7450"], 
	"home": ["Центральная, 7", Vector2(6, - 0.5), "409f99"], 
	"market": ["Маркет", Vector2(-24, 16), "478453"], 
	"bakery": ["Пекарня", Vector2(-14, 16), "c26945"], 
	"park": ["Парк «Озёрный»", Vector2(0, 15), "49936c"], 
	"bank": ["Банк", Vector2(14, 16), "386891"], 
	"clinic": ["Больница", Vector2(24, 16), "298e8a"]}
const SHOPS = ["market", "bakery", "bank", "clinic"]
const SERVICES = {
	"lilac": {"lilac_rest": "Посидеть у фонтана"}, 
	"linden": {"linden_rest": "Отдохнуть в тени лип"}, 
	"birch": {"birch_walk": "Подышать свежим воздухом"}, 
	"dawn": {"stretch": "Сделать разминку"}, 
	"orchard": {"bloom": "Полюбоваться яблонями"}, 
	"gallery": {"art": "Рассмотреть уличные картины"}, 
	"arcade": {"mosaic": "Рассмотреть мозаику"}, 
	"marina": {"sails": "Понаблюдать за яхтами"}, 
	"roses": {"smell_roses": "Вдохнуть аромат роз"}, 
	"pines": {"breathe": "Подышать лесным воздухом"}, 
	"camp": {"sit_camp": "Отдохнуть на привале"}, 
	"peak": {"summit": "Посмотреть с вершины"}, 
	"quay": {"waves": "Послушать реку"}, 
	"court": {"garden": "Полить цветы"}, 
	"vista": {"view": "Полюбоваться городом"}, 
	"market": {"groceries": "Купить продукты"}, 
	"bakery": {"bread": "Съесть булочку"}, 
	"park": {"walk_park": "Прогуляться", "picnic": "Пикник"}, 
	"bank": {"deposit": "Положить", "withdraw": "Снять со счёта"}, 
	"clinic": {"checkup": "Пройти осмотр", "recover": "Восстановить силы"}}
const CROSSINGS = [-20, 2.25, 20]
const TREES = [Vector2(-7, 13), Vector2(7, 13), Vector2(-7, 19), Vector2(7, 19), Vector2(-4, 23), Vector2(4, 23), Vector2(-7, 24), Vector2(7, 24)]

static func place_at(point):
	if point.y <= -31: return "lilac"
	if point.y < -4.25 or (point.x > 29 and point.y < 6.5):
		for id in NORTH.keys() + ["gallery", "yard", "atelier"]:
			if point.distance_to(PLACES[id][1]) <= 3.5: return id
		return "street"
	for id in ["west_bus", "east_bus", "east_exit", "west_exit"]:
		if point.distance_to(PLACES[id][1]) <= 1.2: return id
	if point.x < -29 and point.y < 7: return "gallery" if point.y <= -8 else "street"
	if point.x < -29:
		if point.y <= 26: return "arcade" if absf(point.x + 48) <= 5 else "street"
		if point.y < 44: return "street"
		if point.x <= -50: return "marina"
		return "roses" if absf(point.x + 38) <= 5 else "street"
	if point.x > 29: return "pines" if point.x < 54 else ("camp" if point.x < 78 else "peak")
	if point.y >= 26:
		if point.y >= 56: return "court" if point.x < 0 else "vista"
		return "quay" if point.y >= 44 else "street"
	if point.y <= 1 and absf(point.x) > 2 and absf(point.x) < 10:
		return "home" if point.x > 0 else "cafe"
	if point.y >= 11.25 and absf(point.x) < 9: return "park"
	for id in SHOPS:
		if absf(point.x - PLACES[id][1].x) < 4 and point.y >= 15 and point.y <= 21: return id
	return "square" if point.y < 6.5 and absf(point.x) < 11.5 else "street"

static func apply(p, a, prices, mobile = false):
	var choices = SERVICES.bank if mobile else SERVICES.get(p.place, {})
	if not choices.has(a): return "Подойдите к нужному зданию"
	var cost = prices.get(a, 0)
	if a == "withdraw":
		if p.get("savings", 0) < cost: return "На счёте недостаточно денег"
		p.savings -= cost
		p.cash += cost
		return "Вы сняли %d ₽" % cost
	if p.cash < cost: return "Недостаточно денег"
	match a:
		"lilac_rest", "linden_rest", "birch_walk":
			p.comfort = min(100, p.comfort + 15)
			return "Свежий воздух • комфорт вырос"
		"stretch", "bloom":
			p.fun = min(100, p.fun + 15)
			return "Прогулка • досуг вырос"
		"art":
			p.fun = min(100, p.fun + 20)
			return "Уличная выставка • досуг вырос"
		"mosaic":
			p.fun = min(100, p.fun + 18)
			return "Цветная мозаика • досуг вырос"
		"sails":
			p.fun = min(100, p.fun + 10)
			p.comfort = min(100, p.comfort + 10)
			return "Паруса на реке • досуг и комфорт выросли"
		"smell_roses":
			p.comfort = min(100, p.comfort + 18)
			return "Аромат роз • комфорт вырос"
		"breathe":
			p.comfort = min(100, p.comfort + 15)
			return "Сосновый воздух • комфорт вырос"
		"sit_camp":
			p.energy = min(100, p.energy + 20)
			return "Привал • силы восстановлены"
		"summit":
			p.fun = min(100, p.fun + 25)
			return "Город с высоты • досуг вырос"
		"waves":
			p.comfort = min(100, p.comfort + 20)
			return "Шум воды успокаивает • комфорт вырос"
		"garden":
			p.fun = min(100, p.fun + 20)
			p.clean = max(0, p.clean - 5)
			return "Цветы политы • досуг вырос"
		"view":
			p.fun = min(100, p.fun + 15)
			p.comfort = min(100, p.comfort + 10)
			return "Панорама города • досуг и комфорт выросли"
		"deposit":
			p.savings = p.get("savings", 0) + cost
		"groceries":
			if p.stock >= 6: return "Продуктов уже достаточно"
			p.stock += 1
		"bread":
			if p.hunger == 0: return "Вы уже сыты"
			p.hunger = max(0, p.hunger - 30)
		"picnic":
			if p.stock < 1: return "Сначала купите продукты в маркете"
			p.stock -= 1
			p.hunger = max(0, p.hunger - 40)
			p.comfort = 100
			p.fun = 100
			return "Пикник у пруда • осталось порций: %d" % p.stock
		"walk_park":
			p.fun = min(100, p.fun + 25)
			p.comfort = min(100, p.comfort + 20)
			return "Прогулка в парке • досуг и комфорт выросли"
		"checkup":
			p.cash -= cost
			return "Осмотр • энергия %d, сытость %d, гигиена %d" % [p.energy, 100 - p.hunger, p.clean]
		"recover":
			if p.energy == 100 and p.comfort == 100: return "Вы уже полны сил"
			p.energy = 100
			p.comfort = 100
	p.cash -= cost
	return {"deposit": "Внесено на счёт", "groceries": "Продукты куплены", "bread": "Свежая булочка", "recover": "Силы восстановлены"}[a] + " • −%d ₽" % cost

static func ridge(x):
	return clampf(x - 30, 0, 24) * 0.25 + clampf(x - 69, 0, 18) * 0.5

static func trail(x):
	return 58 - 4 * clampf((x - 42) / 18.0, 0, 1) + 6 * clampf((x - 66) / 18.0, 0, 1)
