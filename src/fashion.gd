extends RefCounted

const GROUPS = ["Верх", "Брюки", "Обувь", "Головные уборы"]
const ITEMS = [
	["Поло «Коралл»", "Худи «Океан»", "Куртка «Шафран»"], 
	["Синие джинсы", "Карго хаки", "Брюки «Песок»"], 
	["Белые кеды", "Рыжие ботинки", "Алые кроссовки"], 
	["Кепка «Лагуна»", "Шапка «Ягода»", "Панама «Лён»"]]
const PRICE = [[250, 420, 650], [300, 480, 370], [290, 520, 450], [160, 190, 240]]
const COLORS = [["eb6159", "18899c", "eca32f"], ["386da8", "64734b", "d6b888"], ["fffaf1", "a55731", "e44749"], ["16acbc", "bc3160", "f8dca0"]]

static func code(style):
	return int(style[7]) if style.size() > 7 else 0

static func slot(value, k):
	return (int(value) >> (k * 2)) & 3

static func change(value, k, v):
	return (int(value) & ~ (3 << (2 * k))) | (v << (2 * k))

static func tint(value, k, base):
	var v = slot(value, k)
	return COLORS[k][v - 1] if v else base

static func dressed(style, value):
	var result = style.duplicate()
	while result.size() < 8: result.append(0)
	result[7] = value
	return result

static func owned(p, k, v):
	return v == 0 or ("wear%d%d" % [k, v]) in p.get("closet", [])

static func wear(p, s):
	if s.length() != 2 or s[0] not in ["0", "1", "2", "3"] or s[1] not in ["0", "1", "2", "3"]: return "Нет такой вещи"
	var k = int(s[0])
	var v = int(s[1])
	if not owned(p, k, v):
		var cost = PRICE[k][v - 1]
		if p.cash < cost: return "Не хватает денег"
		p.cash -= cost
		if not p.has("closet"): p.closet = []
		p.closet.append("wear" + s)
	p.style = dressed(p.style, change(code(p.style), k, v))
	return "Надето • " + ITEMS[k][v - 1] if v else "Вещь снята"


static func shop(world, count, day):
	if world.get("fashion_day", -1) == day: return false
	if not world.has("fashion"):
		world.fashion = []
		world.boutique = []
		for i in range(count):
			world.fashion.append(0)
			world.boutique.append([850 + i * 137 % 700, 0])
	var rng = RandomNumberGenerator.new()
	rng.seed = 7193 + day
	for i in range(count):
		var wallet = world.boutique[i]
		var outfit = int(world.fashion[i])
		wallet[0] = mini(2200, int(wallet[0]) + 180)
		for k in range(4):
			var v = rng.randi_range(1, 3)
			var bit = 1 << (k * 3 + v - 1)
			if world.has("fashion_day") and rng.randi_range(0, 3) != 0: continue
			if not (int(wallet[1]) & bit):
				var cost = PRICE[k][v - 1]
				if wallet[0] < cost: continue
				wallet[0] -= cost
				wallet[1] = int(wallet[1]) | bit
			outfit = change(outfit, k, v)
		world.fashion[i] = outfit
	world.fashion_day = day
	return true
