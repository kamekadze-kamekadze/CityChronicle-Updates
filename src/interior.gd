extends RefCounted
const H = preload("res://housing.gd")
const Life = preload("res://life.gd")
const ROOMS = {"Гостиная": ["chair", "shelf", "tv", "pouf"], "Спальня": ["lamp", "chest", "night"], "Кухня": ["coffee", "bench"], "Ванная": ["washer", "linen"]}
const Dream = preload("res://dream.gd")
const ADDITIONS = {"Гостиная": ["art", "plant", "pendant", "switcher", "vase"], "Спальня": ["office", "pc", "mirror", "runner"], "Кухня": ["counter", "drawer", "oven", "micro", "hood", "kettle"], "Ванная": ["bath", "basin", "vacuum"]}
const ITEMS = {"counter": ["Тумба-стол", 390, "Нарезать овощи"], "drawer": ["Секция ящиков", 485, "Разложить приборы"], "oven": ["Духовка", 990, "Запечь картофель"], "micro": ["Микроволновка", 590, "Разогреть порцию"], "hood": ["Вытяжка", 425, "Проветрить"], "kettle": ["Чайник", 315, "Заварить чай"], "office": ["Офисное кресло", 540, "Откинуться"], "pc": ["Компьютер", 1750, "Играть"], "art": ["Картина", 290, "Рассмотреть"], "plant": ["Фикус", 185, "Полить"], "mirror": ["Зеркало", 350, "Причесаться"], "bath": ["Ванна", 1250, "Принять ванну"], "basin": ["Умывальник", 410, "Умыться"], "pendant": ["Люстра", 630, "Переключить свет"], "switcher": ["Выключатель", 95, "Переключить свет"], "vacuum": ["Робот-пылесос", 670, "Собрать пыль"], "vase": ["Ваза", 230, "Поменять цветы"], "runner": ["Дорожка", 215, "Вытряхнуть"], "pouf": ["Пуф", 210, "Отдохнуть"], "chest": ["Комод", 520, "Разобрать одежду"], "night": ["Тумбочка", 270, "Убрать мелочи"], "bench": ["Скамья", 360, "Присесть"], "linen": ["Пенал", 395, "Сложить полотенца"], "lamp": ["Торшер", 180, "Включить свет"], "chair": ["Кресло", 450, "Посидеть"], "shelf": ["Стеллаж", 340, "Читать"], "tv": ["Телевизор", 850, "Смотреть ТВ"], "washer": ["Стиральная машина", 950, "Постирать"], "coffee": ["Кофемашина", 550, "Выпить кофе"]}
const TASKS = [["cook", "soup", "snack", "wash", "toilet", "tidy"], ["rest", "make"], ["nap", "watch"], ["study", "read"]]
const EXTRA = {"study": "Заниматься", "read": "Читать книгу"}
static func tasks(n, i):
	var list = TASKS[i].duplicate()
	if kind(n) == 0: list.append_array(TASKS[1])
	return list

const BASE = {"stove": "Плита", "fridge": "Холодильник", "wc": "Унитаз", "shower": "Душевая", "sink": "Мойка", "rug": "Ковёр", "mat": "Коврик", "bed": "Кровать", "desk": "Рабочий стол", "sofa": "Диван", "table": "Обеденный стол", "low": "Журнальный стол"}
const SIZES = {"counter": Vector2(1, 0.8), "drawer": Vector2(1, 0.8), "oven": Vector2(1, 0.8), "micro": Vector2(1, 0.8), "hood": Vector2(1, 0.8), "kettle": Vector2(1, 0.8), "office": Vector2(0.85, 0.85), "pc": Vector2(1.6, 0.85), "art": Vector2(1, 0.32), "plant": Vector2(0.72, 0.72), "mirror": Vector2(0.78, 0.42), "bath": Vector2(1.85, 0.95), "basin": Vector2(0.9, 0.72), "pendant": Vector2(0.78, 0.78), "switcher": Vector2(0.38, 0.25), "vacuum": Vector2(0.62, 0.62), "vase": Vector2(0.55, 0.55), "runner": Vector2(1.1, 2), "pouf": Vector2(0.76, 0.76), "chest": Vector2(1.48, 0.78), "night": Vector2(0.74, 0.66), "bench": Vector2(1.68, 0.65), "linen": Vector2(0.69, 0.68), "stove": Vector2(1.24, 1.17), "sink": Vector2(1.22, 1.17), "fridge": Vector2(1.2, 1.2), "wc": Vector2(0.76, 1.04), "shower": Vector2(1.5, 1.49), "rug": Vector2(3.5, 3.5), "mat": Vector2(3.5, 4.5), "bed": Vector2(3, 2.75), "desk": Vector2(3.15, 1.2), "sofa": Vector2(3.3, 1.48), "table": Vector2(1.82, 1.14), "low": Vector2(1.9, 0.92), "lamp": Vector2(0.75, 0.75), "chair": Vector2(0.96, 0.9), "shelf": Vector2(0.95, 0.7), "coffee": Vector2(0.94, 0.8), "tv": Vector2(1.05, 0.6), "washer": Vector2(0.96, 1)}
const FIX = {"fridge": [3.5, -3.25, 0], "sink": [4.75, -3.25, 0], "stove": [6, -3.25, 0], "wc": [1.25, - 0.75, 0], "shower": [1, -3, 0]}
const MATS = ["runner", "pendant", "rug", "mat"]
const USES = {"counter": ["counter"], "drawer": ["drawer"], "oven": ["oven"], "micro": ["micro"], "hood": ["hood"], "kettle": ["kettle"], "office": ["office"], "pc": ["pc"], "art": ["art"], "plant": ["plant"], "mirror": ["mirror"], "bath": ["bath"], "basin": ["basin"], "pendant": ["pendant"], "switcher": ["switcher"], "vacuum": ["vacuum"], "vase": ["vase"], "runner": ["runner"], 
	"pouf": ["pouf", "read"], "chest": ["chest", "sort"], "night": ["night", "read"], "bench": ["bench", "read"], "linen": ["linen", "hands"], 
	"fridge": ["open", "snack"], "sink": ["hands", "dishes"], "stove": ["cook", "soup", "pasta", "scrub"], 
	"wc": ["toilet", "scrub"], "shower": ["wash", "rinse"], "bed": ["rest", "nap", "make"], 
	"sofa": ["nap", "watch", "read"], "desk": ["study", "read"], "table": ["snack", "dishes"], 
	"low": ["read", "game"], "rug": ["tidy", "stretch"], "mat": ["tidy", "stretch"], 
	"lamp": ["lamp", "dim"], "chair": ["chair", "read"], "shelf": ["shelf", "sort"], 
	"tv": ["tv", "news"], "washer": ["washer", "rinse"], "coffee": ["coffee", "espresso"]}
const TITLES = {"pasta": "Сварить пасту", "open": "Проверить запасы", "snack": "Перекусить", "hands": "Вымыть руки", "dishes": "Помыть посуду", "scrub": "Почистить", "rinse": "Ополоснуть", "stretch": "Размяться", "game": "Настольная игра", "dim": "Мягкий свет", "sort": "Разложить книги", "news": "Новости", "espresso": "Эспрессо"}
static func title(key):
	if ITEMS.has(key): return ITEMS[key][2]
	return TITLES.get(key, EXTRA.get(key, Life.VERBS.get(key, key)))

static func interact(p, choice, prices):
	var k = choice.get_slice(".", 0)
	var key = choice.get_slice(".", 1)
	if not key in USES.get(base(k), []) or not layout(p, active_address(p)).has(k): return "Действие недоступно"
	var wear = int(p.get("wear", {}).get(k, 0))
	if wear >= 100: return "Поломка • нужен ремонт"
	var result = execute(p, k, key, prices)
	if result not in ["Недостаточно денег", "Холодильник полон", "Нет еды. Приготовьте ужин", "Нет готовых порций"]:
		if not p.has("wear"): p.wear = {}
		p.wear[k] = mini(100, wear + (5 if base(k) in ["washer", "oven", "micro", "pc", "vacuum", "stove"] else 2))
		var dirt = Dream.dirt(p)
		Dream.soil(p, maxi(0, dirt - 55) if key in ["tidy", "vacuum", "runner"] else mini(100, dirt + (8 if key in ["cook", "soup", "pasta", "oven"] else 2)))
		if p.wear[k] >= 100: result += " • нужен ремонт"
	return result

static func execute(p, k, key, prices):
	if key in Dream.KEYS or key == "pasta": return Dream.use(p, key, prices)
	if key == base(k) and ITEMS.has(base(k)):
		if base(k) == "lamp": p.dim = false
		return basic_use(p, base(k), prices)
	match key:
		"rest":
			p.energy = 100
			p.comfort = 100
			p.made = false
			return "Вы выспались"
		"read", "study", "news":
			p.fun = min(100, p.fun + 25)
			p.comfort = min(100, p.comfort + 10)
		"hands": p.clean = min(100, p.clean + 25)
		"dishes", "scrub", "sort": p.comfort = min(100, p.comfort + 30)
		"rinse": p.clean = min(100, p.clean + 40)
		"stretch":
			p.comfort = min(100, p.comfort + 15)
			p.energy = min(100, p.energy + 10)
		"espresso": p.energy = min(100, p.energy + 35)
		"game": p.fun = min(100, p.fun + 35)
		"dim":
			p.light = true
			p.dim = true
		_: return Life.apply(p, key, prices)
	return title(key) + " • готово"

const L = preload("res://lots.gd")
const PRICES = {"bed": 1400, "desk": 650, "sofa": 1200, "low": 310, "table": 510, "wc": 520, "shower": 980, "fridge": 1590, "stove": 890, "sink": 430, "rug": 280, "mat": 190}
const Styles = preload("res://styles.gd")
static func base(k): return k.get_slice("~", 0).get_slice("@", 0)
static func style(k):
	var sku = k.get_slice("~", 0)
	return int(sku.get_slice("@", 1)) if sku.contains("@") else 0
static func variant(k, index):
	return base(k) + ("@" + str(index) if index > 0 else "")
static func sku_for(p, k, index):
	var sku = variant(k, index)
	if owns_plot(p) and (BASE.has(base(k)) or p.get("furniture", {}).has(sku)): return next_item(p, sku)
	return sku
static func preview_size(k):
	var size = SIZES[base(k)]
	if base(k) == "pendant": return 3.55
	return maxf(2.45, (size.x + 0.55 * size.y) * 1.18)

static func name_of(k):
	var b = base(k)
	var title_text = BASE[b] if BASE.has(b) else ITEMS[b][0]
	return title_text + (" • " + Styles.NAMES[style(k)] if style(k) > 0 else "")
static func price(k):
	var b = base(k)
	var regular = PRICES[b] if PRICES.has(b) else ITEMS[b][1]
	return roundi(regular * Styles.RATES[style(k)] / 100.0)
static func owns_plot(p):
	for plan in p.get("plans", {}).values():
		if plan.has("tiles"): return true
	return false

static func locations(p):
	var result = {}
	var owned = p.get("furniture", {})
	for address in p.get("layouts", {}):
		var placed = p.layouts[address]
		for k in placed:
			if owned.has(k) and not placed[k].is_empty(): result[k] = address
	return result

static func available(p):
	var placed = locations(p)
	var free = []
	for k in p.get("furniture", {}):
		if not placed.has(k): free.append(k)
	return free

static func next_item(p, b):
	for i in range(1, 100):
		var k = b + "~" + str(i)
		if not p.get("furniture", {}).has(k): return k
	return ""
static func product(k):
	var b = base(k)
	if not (PRICES.has(b) or ITEMS.has(b)): return false
	var index = style(k)
	if index < 0 or index >= Styles.NAMES.size(): return false
	var sku = variant(b, index)
	if not k.contains("~"): return ITEMS.has(b) and k == sku
	var number = int(k.get_slice("~", 1))
	return number >= 1 and number <= 99 and k == sku + "~" + str(number)
const FLOOR_HEIGHT := 2.6
const UPPER_OFFSET := 100

## A physical construction never swaps plans. Older two-storey houses
## without a stair route retain their original one-plan-at-a-time behavior.
static func active_floor(p) -> int:
	var n := int(p.get("room", 0))
	var saved = p.get("house_floor_0461", {})
	if not saved is Dictionary or saved.get("room") != n or saved.get("floor") != 1: return 0
	var plans: Dictionary = p.get("plans", {})
	var lower: Dictionary = plans.get(str(n), {})
	var top: Dictionary = plans.get(str(n + UPPER_OFFSET), {})
	return 1 if stair_cells(lower).size() == 5 and top.has("entry_index") else 0

static func active_address(p) -> int:
	return int(p.get("room", 0)) + active_floor(p) * UPPER_OFFSET

static func stair_cells(plan: Dictionary) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var raw = plan.get("stair", "")
	if not raw is String: return path
	var parts: PackedStringArray = raw.split(",")
	if parts.size() != 5: return path
	for part in parts:
		if not part.is_valid_int() or part.length() > 3: return []
		var i := int(part)
		if i < 0 or i >= L.W * L.D: return []
		var cell: Vector2i = L.cell(i)
		if cell in path: return []
		if not path.is_empty():
			var delta: Vector2i = cell - path.back()
			if absi(delta.x) + absi(delta.y) != 1: return []
		path.append(cell)
	return path

static func landing(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)

static func entry(plan):
	if plan.has("entry_index") and int(plan.entry_index) >= 0 and int(plan.entry_index) < L.W * L.D:
		return landing(L.cell(int(plan.entry_index)))
	return L.ENTRY if plan.has("tiles") else ENTRY

static func floor_from_state(p, n: int) -> int:
	return active_floor(p) if int(p.get("room", 0)) == n else 0

const ENTRY = Vector2(5, 3.25)
static func compact(p, n):
	var id = str(int(n))
	if p.get("plans", {}).has(id): return p.plans[id].get("compact", false)
	return not p.get("layouts", {}).has(id)

static func span(n, plan):
	if plan.has("tiles"): return L.W
	return mini(11, width(n)) if plan.get("compact", false) else width(n)

static func depth(n, plan):
	if plan.has("tiles"): return L.D
	return (12 if kind(n) > 0 else 9) if plan.get("compact", false) else 8

static func area(point, n, plan):
	if point.y < 2: return -1 if point.x < 2.65 else zone(point.x, n)
	if plan.get("compact", false) and kind(n) > 0:
		if point.x >= 7 and kind(n) == 3: return 3
		return 2
	return -2

static func layout(p, n):
	if p.get("plans", {}).get(str(int(n)), {}).has("tiles"): return p.get("layouts", {}).get(str(int(n)), {}).duplicate(true)
	var kind = (2 if H.kind(n) == 1 else H.kind(n))
	var d = {"bed": [9, -2.25, 0] if kind else [5.25, - 0.25, 0]}
	if kind: d.table = [4.75, - 0.75, 0]
	if kind >= 2:
		d.sofa = [13, -3, 0]
		d.low = [13, - 0.75, 0]
	if kind == 3: d.desk = [17, -3, 0]
	if compact(p, n) and kind >= 2:
		d.sofa = [1, 5.75, 1]
		d.low = [3.5, 5.75, 1]
		if kind == 3: d.desk = [9, 7, 2]
	d.merge(FIX)
	if kind:
		d.rug = [3, 5.75, 0] if compact(p, n) else [13, -1, 0]
		d.mat = [9, -1, 0]
	for k in p.get("layouts", {}).get(str(int(n)), {}):
		var pos = p.layouts[str(int(n))][k]
		if not pos.is_empty(): d[k] = pos
	return d

static func zone(x, n):
	return clampi(1 + floori((x - 7) / 4), 0, kind(n))


const LOT_SIZES = {
	"bed": Vector2(1.8, 2.1), "sofa": Vector2(2.2, 0.92), "desk": Vector2(1.6, 0.76), 
	"stove": Vector2(0.72, 0.72), "sink": Vector2(0.8, 0.72), "fridge": Vector2(0.76, 0.76), 
	"shower": Vector2(0.92, 0.92), "wc": Vector2(0.55, 0.78), "washer": Vector2(0.68, 0.68), 
	"table": Vector2(1.4, 0.82), "low": Vector2(1.1, 0.6), "bench": Vector2(1.28, 0.52), 
	"mat": Vector2(1.6, 2.3), "rug": Vector2(2.2, 2.2), "chair": Vector2(0.8, 0.76), 
	"chest": Vector2(1.1, 0.56), "night": Vector2(0.52, 0.46), "pouf": Vector2(0.6, 0.6), 
	"coffee": Vector2(0.64, 0.56), "shelf": Vector2(0.86, 0.48), "lamp": Vector2(0.54, 0.54), 
	"linen": Vector2(0.54, 0.48), "tv": Vector2(1.05, 0.46)}
static func footprint(k, plan):
	var b = base(k)
	return LOT_SIZES.get(b, SIZES[b]) if plan.has("tiles") else SIZES[b]

static func bounds(k, v, plan = {}):
	var size = footprint(k, plan)
	if int(v[2]) % 2: size = Vector2(size.y, size.x)
	return Rect2(Vector2(v[0], v[1]) - size * 0.5, size)

static func kind(n):
	return 2 if H.kind(n) == 1 else H.kind(n)

static func width(n):
	return 7 + 4 * kind(n)

const COLORS = ["f6e3bc", "8cb3a4", "81a8cb", "cd8974", "ae97c1", "f0b960", "304358", "b0bc82", "dfb4b6", "eceee8"]
const FLOORS = ["ca9667", "e1c299", "946849", "98bec1", "d7d5cc", "648799", "523b32", "b4794c", "304358", "e3baab"]
static func initial(n, small = false):
	var edges = {}
	var w = mini(width(n), 11) if small else width(n)
	for x in range(w):
		edges["h,%d,2" % x] = "door" if x <= 1 or (x >= 4 and x % 4 in [0, 1]) else "wall"
		edges["h,%d,-4" % x] = "window" if x >= 4 and x % 4 in [0, 1] else "wall"
	for x in range(7, w, 4):
		for z in range(-4, 2): edges["v,%d,%d" % [x, z]] = "wall"
	if small and kind(n) == 3:
		for z in range(2, 8): edges["v,7,%d" % z] = "door" if z == 4 else "wall"
	return edges

static func segment(id):
	var a = id.split(",")
	var x = int(a[1])
	var z = int(a[2])
	return Rect2(x, z - 0.065, 1, 0.13) if a[0] == "h" else Rect2(x - 0.065, z, 0.13, 1)

static func design(p, n):
	var saved = p.get("plans", {}).get(str(int(n)))
	if saved != null: return saved
	var edges = initial(n, compact(p, n))
	var plan = {"compact": compact(p, n), "edges": edges, "paint": {}, "floor": {}}
	if p.get("layouts", {}).has(str(int(n))):
		var d = layout(p, n)
		if accessible(n, d, plan) != "":
			plan.short_bath = true
			for x in range(width(n)):
				var id = "h,%d,2" % x
				for k in d:
					if bounds(k, d[k]).grow(0.85).intersects(segment(id)): edges.erase(id)
			if accessible(n, d, plan) != "":
				for id in edges.keys():
					if id.ends_with(",2"): edges.erase(id)
			if accessible(n, d, plan) != "":
				for id in edges.keys():
					if id.begins_with("v,"): edges.erase(id)
	return plan

static func walls(n, plan = {}):
	var rects = []
	var edges = plan.edges if plan.has("edges") else initial(n)
	if plan.has("tiles"):
		for i in range(L.W * L.D):
			if plan.tiles[i] == "0": rects.append(Rect2(Vector2(L.cell(i)), Vector2.ONE))
		if not plan.has("entry_index"):
			rects.append(Rect2(5, 5.88, 1, 0.12))
			var stairs := stair_cells(plan)
			# Normal ground paths may reach the first landing but may not
			# cross the stair structure at ground height.
			for cell in stairs.slice(1):
				rects.append(Rect2(Vector2(cell) + Vector2(0.2, 0.2), Vector2(0.6, 0.6)))
	for z in range(-4, -4 if plan.has("tiles") else (1 if plan.get("short_bath", false) else 2)):
		if plan.get("bath", {}).get(str(z), "wall") not in ["remove", "door"]: rects.append(Rect2(2.58, z, 0.14, 1))
	for id in edges:
		if edges[id] != "door": rects.append(segment(id))
	return rects

static func section(plan, id):
	if not plan.has("tiles") and id.begins_with("v,3,") and int(id.get_slice(",", 2)) < 2:
		return plan.get("bath", {}).get(id.get_slice(",", 2), "wall")
	return plan.edges.get(id, "remove")

static func put_section(plan, id, value):
	if not plan.has("tiles") and id.begins_with("v,3,") and int(id.get_slice(",", 2)) < 2:
		if not plan.has("bath"): plan.bath = {}
		plan.bath[id.get_slice(",", 2)] = value
	elif value == "remove": plan.edges.erase(id)
	else: plan.edges[id] = value

static func relocate(p, plan, src, dst):
	var n = active_address(p)
	for key in [src, dst]:
		var parts = key.split(",")
		if parts.size() != 3 or parts[0] not in ["v", "h"] or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return "Укажите участок"
		var x = int(parts[1])
		var z = int(parts[2])
		if key != "%s,%d,%d" % [parts[0], x, z] or x < 0 or x >= span(n, plan) or z < -4 or z >= depth(n, plan) - 4: return "За стеной"
		if parts[0] == "v" and x == 0: return "Наружная стена"
	if plan.has("tiles") and (L.edge(plan, src) != 2 or L.edge(plan, dst) != 2): return "Нужна внутренняя секция"
	var what = section(plan, src)
	var prior = section(plan, dst)
	if what == "remove" or src == dst: return "Выберите другую секцию"
	if what == "wall":
		if src.begins_with("h,") and src.ends_with(",-4"): return "Наружная стена"
		if prior != "remove": return "Здесь уже есть стена"
		put_section(plan, src, "remove")
		plan.paint.erase(dst)
		if plan.paint.has(src): plan.paint[dst] = plan.paint[src]
		plan.paint.erase(src)
	else:
		if what == "door" and dst.begins_with("h,") and dst.ends_with(",-4"): return "Наружная стена"
		if prior != "wall": return "Нужно выбрать свободную стену"
		put_section(plan, src, "wall")
	put_section(plan, dst, what)
	if plan.get("trim", {}).has(src):
		plan.trim[dst] = plan.trim[src]
		plan.trim.erase(src)
	var error = accessible(n, layout(p, n), plan)
	if error != "": return error
	if reachable_area(n, plan) < reachable_area(n, design(p, n)): return "Оставьте проём в комнату"
	if not p.has("plans"): p.plans = {}
	p.plans[str(n)] = plan
	return "Перенесено • без расхода материалов"


static func run_wall(p, parts):
	if parts.size() != 7 or parts[2] not in ["v", "h"]: return "Укажите направление"
	for i in range(3, 7):
		if not parts[i].is_valid_int() or parts[i].length() > 3: return "Проверьте размеры"
	var n = active_address(p)
	var plan = design(p, n).duplicate(true)
	var length = int(parts[5])
	var gap = int(parts[6])
	var hinged = parts[1] == "door_run"
	if hinged and gap < 0: return "Укажите дверь"
	if length < 1 or length > 19 or gap < -1 or gap >= length or (length == 1 and gap == 0): return "Проверьте длину"
	for i in range(length):
		var x = int(parts[3]) + (i if parts[2] == "h" else 0)
		var z = int(parts[4]) + (i if parts[2] == "v" else 0)
		if x < 0 or z < -4 or x >= span(n, plan) or z >= depth(n, plan) - 4 or (parts[2] == "v" and x == 0) or (parts[2] == "h" and z == -4): return "За пределами квартиры"
		var id = "%s,%d,%d" % [parts[2], x, z]
		if plan.has("tiles") and L.edge(plan, id) != 2: return "За пределами площади"
		if section(plan, id) != "remove": return "Здесь уже есть стена"
		if i != gap: put_section(plan, id, "wall")
		elif hinged:
			if door_blocked(p, n, id): return "Освободите дверной проём"
			put_section(plan, id, "door")
	var err = accessible(n, layout(p, n), plan)
	if err != "": return err
	if reachable_area(n, plan) < reachable_area(n, design(p, n)): return "Оставьте проём в комнату"
	if not p.has("plans"): p.plans = {}
	p.plans[str(n)] = plan
	return "Перегородка установлена"

static func door_blocked(p, n, id):
	var clear = segment(id).grow(0.08)
	var d = layout(p, n)
	for k in d:
		if base(k) not in MATS and bounds(k, d[k], design(p, n)).intersects(clear): return true
	return false

static func edit(p, parts):
	if parts.size() > 1 and parts[1] in ["run", "door_run"]: return run_wall(p, parts)
	var n = active_address(p)
	var plan = design(p, n).duplicate(true)
	if parts.size() == 4 and parts[1] == "shift": return relocate(p, plan, parts[2], parts[3])
	if parts.size() == 2 and parts[1] == "renew":
		if plan.get("compact", false) or not stair_cells(plan).is_empty(): return "Уже новая планировка"
		var id = str(n)
		if p.has("layouts"): p.layouts.erase(id)
		if not p.has("plans"): p.plans = {}
		p.plans.erase(id)
		p.plans[id] = design(p, n)
		return "Новая планировка • покупки на складе"
	if parts.size() == 4 and parts[1] == "finish":
		if not layout(p, n).has(parts[2]) or not parts[3] in ["0", "1", "2"]: return "Проверьте материал"
		if not plan.has("surface"): plan.surface = {}
		if plan.surface.get(parts[2], 0) == int(parts[3]): return "Материал уже выбран"
		plan.surface[parts[2]] = int(parts[3])
		if not p.has("plans"): p.plans = {}
		p.plans[str(n)] = plan
		return "Покрытие изменено"
	if parts.size() == 4 and parts[1] == "color":
		var k = parts[2]
		if not layout(p, n).has(k) or not parts[3] in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]: return "Нет предмета"
		if not plan.has("colors"): plan.colors = {}
		if plan.colors.get(k, -1) == int(parts[3]): return "Этот цвет уже выбран"
		plan.colors[k] = int(parts[3])
		if not p.has("plans"): p.plans = {}
		p.plans[str(n)] = plan
		return "Предмет перекрашен"
	if parts.size() != 6 or parts[2] not in ["v", "h"]: return "Укажите стену"
	for i in [3, 4, 5]:
		if not parts[i].is_valid_int() or parts[i].length() > 3: return "Укажите точку"
	var x = int(parts[3])
	var z = int(parts[4])
	var color = int(parts[5])
	if color < 0 or color >= COLORS.size() or x < 0 or x >= span(n, plan) + int(plan.has("tiles") and parts[2] == "v") or z < -4 or z >= depth(n, plan) - 4 + int(plan.has("tiles") and parts[2] == "h"): return "За пределами квартиры"
	var id = "%s,%d,%d" % [parts[2], x, z]
	var op = parts[1]
	if op in ["door", "window"]:
		if not plan.has("trim"): plan.trim = {}
		plan.trim[id] = color % 3
	elif op in ["remove", "wall"] and plan.has("trim"): plan.trim.erase(id)
	if plan.has("tiles"):
		if op == "floor":
			if not L.has(plan, x, z): return "За пределами площади"
			var cell = str(L.index(x, z))
			if plan.floor.get(cell, -1) == color: return "Такое покрытие уже есть"
			plan.floor[cell] = color
			p.plans[str(n)] = plan
			return "Уложен 1 м²"
		var sides = L.edge(plan, id)
		if sides == 0 or id == "h,5,6": return "За пределами площади"
		if sides == 1:
			if op == "paint":
				if plan.paint.get(id, -1) == color: return "Такие обои уже есть"
				plan.paint[id] = color
			elif op == "window" and not plan.edges.has(id): plan.edges[id] = "window"
			else: return "Несущая стена"
			p.plans[str(n)] = plan
			return "Ремонт сохранён"
	if op == "door" and door_blocked(p, n, id): return "Освободите дверной проём"
	if op == "paint" and plan.paint.get(id, -1) == color: return "Такие обои уже есть"
	if not plan.has("tiles") and parts[2] == "v" and x == 3 and z < 2 and op != "floor":
		if not plan.has("bath"): plan.bath = {}
		var previous = plan.bath.get(str(z), "wall")
		if op == "paint":
			if previous == "remove": return "Нет стены"
			plan.paint[id] = color
		elif op in ["remove", "wall", "door", "window"]:
			if previous == op or (previous == "remove" and op != "wall"): return "Проверьте стену"
			plan.bath[str(z)] = op
			var err = accessible(n, layout(p, n), plan)
			if err != "": return err
		else: return "Нет инструмента"
	elif op == "floor":
		var room = area(Vector2(x, z), n, plan)
		var zone_key = str(room) if room != -2 else "hall"
		if plan.floor.get(zone_key, -1) == color: return "Такое покрытие уже есть"
		plan.floor[zone_key] = color
	elif op == "paint":
		if not plan.edges.has(id): return "Коснитесь стены"
		plan.paint[id] = color
	else:
		if parts[2] == "v" and x == 0: return "Внешняя стена"
		if parts[2] == "h" and z == -4 and op not in ["window", "wall"]: return "Наружная стена"
		if op == "remove":
			if not plan.edges.has(id): return "Здесь нет стены"
			plan.edges.erase(id)
			plan.paint.erase(id)
		elif op in ["wall", "door", "window"]:
			if op != "wall" and not (op == "door" and plan.has("tiles")) and not plan.edges.has(id): return "Сначала поставьте стену"
			if plan.edges.get(id) == op: return "Уже установлено"
			plan.edges[id] = op
		else: return "Нет инструмента"
		var err = accessible(n, layout(p, n), plan)
		if err != "": return err
	if op in ["window", "wall"] and reachable_area(n, plan) < reachable_area(n, design(p, n)): return "Оставьте проём в комнату"
	if not p.has("plans"): p.plans = {}
	p.plans[str(n)] = plan
	return "Ремонт сохранён"

static func grid(n, d, plan = {}):
	var nav = AStarGrid2D.new()
	nav.set_meta("entry", entry(plan))
	nav.set_meta("plan", plan)
	nav.region = Rect2i(0, -16, span(n, plan) * 4 + 1, depth(n, plan) * 4 + 1)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var rects = walls(n, plan)
	for k in d:
		if base(k) not in MATS: rects.append(bounds(k, d[k], plan))
	var edge = Rect2(0, -4, span(n, plan), depth(n, plan)).grow( - 0.4)
	for x in range(nav.region.size.x):
		for y in range(-16, nav.region.end.y):
			var pt = Vector2(x, y) / 4
			if not edge.has_point(pt): nav.set_point_solid(Vector2i(x, y))
	for r in rects:
		var area = r.grow(0.32)
		for x in range(ceili(area.position.x * 4), floori(area.end.x * 4) + 1):
			for y in range(ceili(area.position.y * 4), floori(area.end.y * 4) + 1):
				if nav.is_in_bounds(x, y): nav.set_point_solid(Vector2i(x, y))
	return nav

static func front(k, v, plan = {}):
	return Vector2(v[0], v[1]) + Vector2(0, footprint(k, plan).y * 0.5 + 0.5).rotated( - int(v[2]) * PI * 0.5)

static func valid(n, d, k, v, plan = {}):
	if plan.is_empty(): plan = design({}, n)
	var r = bounds(k, v, plan)
	if not clear_stairs(plan, r): return "Оставьте лестницу и площадки свободными"
	if not Rect2(0.09, -3.91, span(n, plan) - 0.18, depth(n, plan) - 0.18).encloses(r): return "За стеной"
	for wall in walls(n, plan):
		if wall.intersects(r) or (plan.has("tiles") and wall.intersects(r.grow(0.035))): return "Стена или сантехника"
	for other in d:
		if other != k and (base(other) in MATS) == (base(k) in MATS) and bounds(other, d[other], plan).intersects(r): return "Место занято"
	var test = d.duplicate()
	test[k] = v
	return accessible(n, test, plan)


static func clear_stairs(plan: Dictionary, r: Rect2) -> bool:
	for cell in stair_cells(plan):
		if Rect2(Vector2(cell), Vector2.ONE).intersects(r): return false
	return true

static func reachable_area(n, plan):
	var limits = Rect2i(0, -4, span(n, plan), depth(n, plan))
	var first := Vector2i(Vector2(entry(plan)).floor())
	var todo = [first]
	var seen = {first: true}
	while not todo.is_empty():
		var cell = todo.pop_back()
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other = cell + step
			if plan.has("tiles") and not L.has(plan, other.x, other.y): continue
			if seen.has(other) or not limits.has_point(other): continue
			var edge = "%s,%d,%d" % ["h" if step.x == 0 else "v", maxi(cell.x, other.x), maxi(cell.y, other.y)]
			if edge == "v,3,1" and plan.get("short_bath", false): pass
			elif section(plan, edge) not in ["remove", "door"]: continue
			seen[other] = true
			todo.append(other)
	return seen.size()

static func accessible(n, test, plan):
	for wall in walls(n, plan):
		for k in test:
			if base(k) not in MATS and bounds(k, test[k], plan).intersects(wall): return "Мебель мешает стене"
	var nav = grid(n, test, plan)
	var start = Vector2i(nav.get_meta("entry", ENTRY) * 4)
	if nav.is_point_solid(start): return "Оставьте место у входа"
	var stairs := stair_cells(plan)
	if not stairs.is_empty():
		var step := Vector2i(landing(stairs[-1] if plan.has("entry_index") else stairs[0]) * 4)
		if nav.get_id_path(start, step).is_empty(): return "Оставьте проход к лестнице"
		for i in range(stairs.size() - 1):
			var a := stairs[i]
			var b := stairs[i + 1]
			var section_id := "%s,%d,%d" % ["h" if a.x == b.x else "v", maxi(a.x, b.x), maxi(a.y, b.y)]
			if plan.edges.has(section_id): return "Нельзя перекрывать лестничный марш"
	for item in test:
		if approach(nav, item, test[item]) == null: return "Оставьте проход • " + name_of(item)
	return ""

static func approach(nav, k, v):
	var start = Vector2i(nav.get_meta("entry", ENTRY) * 4)
	var plan = nav.get_meta("plan", {})
	var points = [front(k, v, plan)]
	var center = Vector2(v[0], v[1])
	if base(k) in MATS: points.push_front(center)
	var r = bounds(k, v, plan)
	for dx in [ - 0.25, 0.25, - 0.5, 0, 0.5]:
		for side in [-1, 1]:
			points.append(center + Vector2(dx, side * (r.size.y * 0.5 + 0.5)))
			points.append(center + Vector2(side * (r.size.x * 0.5 + 0.5), dx))
	for point in points:
		var goal = Vector2i((point * 4).round())
		if nav.region.has_point(goal) and not nav.is_point_solid(goal) and not nav.get_id_path(start, goal).is_empty(): return Vector2(goal) / 4
	return null

static func change(p, op, k, value):
	var n = active_address(p)
	var d = layout(p, n)
	var current = design(p, n)
	var bag = p.get("furniture", {})
	if not product(k) and not d.has(k): return "Нет предмета"
	if op == "sell":
		if not product(k) or not bag.has(k): return "Вещь не куплена"
		for addr in p.get("layouts", {}): p.layouts[addr].erase(k)
		bag.erase(k)
		var amount = int(price(k) * 0.8)
		var h = p.get("household", {})
		var division = h.get("division", {})
		if division.has(k) and division[k] != h.partner_active: h.other.cash += amount
		else: p.cash += amount
		division.erase(k)
		return "Продано • +%d ₽" % amount
	if op == "buy":
		if not product(k) or bag.has(k): return "Уже есть"
		if p.cash < price(k): return "Недостаточно денег"
	elif op not in ["place", "store"] or ( not d.has(k) and not bag.has(k)): return "Нет предмета"
	if op != "store":
		if value.size() != 3 or value[2] < 0 or value[2] > 3: return "Неверная точка"
		var error = valid(n, d, k, value, current)
		if error != "": return error
	elif not product(k): return "Встроенная мебель остаётся в квартире"
	elif not d.has(k): return "Предмет не установлен здесь"
	if op == "buy":
		p.cash -= price(k)
		bag[k] = true
		if p.has("wear"): p.wear.erase(k)
		p.furniture = bag
	if not p.has("plans"): p.plans = {}
	p.plans[str(n)] = current
	if not p.has("layouts"): p.layouts = {}
	if not p.layouts.has(str(n)): p.layouts[str(n)] = {}
	if product(k):
		for addr in p.layouts: p.layouts[addr].erase(k)
	if op != "store": p.layouts[str(n)][k] = value
	return "На складе" if op == "store" else "Мебель установлена"

static func apply(p, a, prices):
	var v = a.split(":")
	if v.size() not in [5, 8] or not v[1].is_valid_int() or int(v[1]) != p.room or not p.room or p.place != "home": return "Войдите в свою квартиру"
	if not v[2].is_valid_int(): return "Нет комнаты"
	var room = int(v[2])
	var op = v[3]
	var key = v[4]
	var physical := not stair_cells(p.get("plans", {}).get(str(int(p.room)), {})).is_empty()
	if op == "level":
		if not physical or v.size() != 5 or key != "stairs" or room not in [0, 1]: return "Нет лестницы"
		if not p.get("plans", {}).get(str(int(p.room) + UPPER_OFFSET), {}).has("entry_index"): return "Нет лестницы"
		p.house_floor_0461 = {"room": int(p.room), "floor": room}
		return "Второй этаж" if room == 1 else "Первый этаж"
	if physical and room != active_floor(p): return "Сначала поднимитесь или спуститесь"
	if room < 0 or room > kind(p.room): return "Нет места"
	var address := active_address(p)
	if op in ["buy", "place", "store", "sell", "fine", "finebuy"]:
		var value = []
		if v.size() == 8:
			for i in range(5, 8):
				if not v[i].is_valid_int() or v[i].length() > 5: return "Проверьте координаты"
				value.append(int(v[i]) / (100.0 if op in ["fine", "finebuy"] else 4.0) if i < 7 else int(v[i]))
		if op in ["fine", "finebuy"]: op = "place" if op == "fine" else "buy"
		return change(p, op, key, value)
	if op == "mop": return Dream.clean(p)
	if op == "repair":
		if not layout(p, address).has(key): return "Нет предмета"
		var wear = int(p.get("wear", {}).get(key, 0))
		if wear == 0: return "Ремонт не нужен"
		var cost = repair_cost(key, wear)
		if p.cash < cost: return "Недостаточно денег"
		p.cash -= cost
		p.wear[key] = 0
		return "Отремонтировано • −%d ₽" % cost
	if op == "interact": return interact(p, key, prices)
	if op == "do":
		if design(p, p.room).has("tiles"): return "Выберите установленный предмет"
		if not key in tasks(p.room, room): return "Здесь это недоступно"
		match key:
			"rest":
				p.energy = 100
				p.comfort = 100
				p.made = false
				return "Вы выспались"
			"study", "read":
				p.fun = min(100, p.fun + 25)
				p.comfort = min(100, p.comfort + 10)
				return "Занятие завершено" if key == "study" else "Вы почитали"
		return Life.apply(p, key, prices)
	if not ITEMS.has(base(key)): return "Нет предмета"
	if not layout(p, address).has(key): return "Предмета здесь нет"
	if op != "use": return "Нет действия"
	return interact(p, key + "." + base(key), prices)

static func basic_use(p, key, prices):
	match key:
		"lamp":
			p.light = not p.get("light", false)
			return "Свет включён" if p.light else "Свет выключен"
		"chair", "bench", "pouf": p.comfort = 100
		"chest", "night", "linen": p.comfort = min(100, p.comfort + 25)
		"shelf": p.fun = min(100, p.fun + 30)
		"tv": return Life.apply(p, "watch", prices)
		"washer": p.clean = 100
		"coffee": p.energy = min(100, p.energy + 25)
	return ITEMS[key][2] + " • готово"

static func model(f, k, x, z, lit):
	if is_instance_valid(f.game) and "original_street_049" in f.game and f.game.original_street_049.enabled():
		var quality:Dictionary=f.game.original_street_049.main_quality(f.game.graphics_settings.values)
		var original:Dictionary=preload("res://original_furniture_049.gd").install(f.stage,base(k),SIZES[base(k)],quality,style(k))
		if not original.is_empty():return original
	if style(k) == 0 and base(k) in ["bed","sofa"]:
		var dims := Vector3(3.0,1.58,2.75) if base(k)=="bed" else Vector3(3.3,1.47,1.48)
		if preload("res://city_art_049.gd").furniture(f.stage,base(k),dims): return
	if base(k) in Dream.KEYS:
		Dream.draw(f, base(k), style(k), SIZES[base(k)], lit)
		return
	if style(k) > 0:
		Styles.new().make(f, base(k), style(k), SIZES[base(k)], lit)
		return
	k = base(k)
	match k:
		"bed", "sofa", "low", "desk", "table", "wc", "shower", "fridge", "stove", "sink", "rug", "mat":
			preload("res://decor.gd").furnish(f, k)
		"lamp":
			f.block(x, 0.1, z, 0.6, 0.16, 0.6, "3e505c")
			f.block(x, 0.88, z, 0.09, 1.6, 0.09, "926741")
			f.block(x, 1.64, z, 0.74, 0.55, 0.74, "fff6a1" if lit else "da9860")
			if lit:
				var light = OmniLight3D.new()
				light.position = Vector3(x, 1.95, z)
				light.light_color = Color("ffd685")
				light.light_energy = 0.85 if f.game.me.get("dim", false) else 3
				f.stage.add_child(light)
		"pouf", "bench":
			var w = 0.74 if k == "pouf" else 1.64
			for dx in [-1, 1]:
				for dz in [ - 0.21, 0.21]: f.block(dx * (w * 0.5 - 0.12), 0.19, dz, 0.085, 0.38, 0.085, "71432e")
			f.block(0, 0.36, 0, w, 0.1, 0.61, "c18b52")
			f.block(0, 0.49, 0, w, 0.19, 0.63, "c66e52" if k == "pouf" else "477978")
			f.block(0, 0.56, 0, w + 0.01, 0.024, 0.64, "f2c593")
		"night", "chest", "linen":
			var size = SIZES[base(k)]
			var rows = {"night": 2, "chest": 3, "linen": 6}[k]
			var w = size.x - 0.05
			f.block(0, 0.06, 0, w - 0.12, 0.12, 0.45, "48392e")
			f.block(0, 0.12 + 0.15 * rows, 0, w, 0.3 * rows, 0.52, "945d42")
			f.block(0, 0.15 + 0.3 * rows, 0, w + 0.04, 0.06, 0.61, "deaf78")
			for j in range(rows):
				f.block(0, 0.27 + 0.3 * j, 0.276, w - 0.04, 0.276, 0.04, "99bcae" if k == "linen" else "eac89d")
				f.block(0, 0.3 + 0.3 * j, 0.31, 0.17, 0.038, 0.036, "634334")
		"chair":
			f.block(x, 0.33, z, 0.94, 0.66, 0.86, "287379")
			f.block(x, 0.88, z - 0.35, 0.94, 0.75, 0.2, "409698")
			for dx in [ - 0.42, 0.42]: f.block(x + dx, 0.7, z, 0.12, 0.25, 0.82, "409698")
		"shelf":
			f.block(x, 0.93, z, 0.92, 1.86, 0.38, "956044")
			for i in range(3):
				for j in range(4): f.block(x - 0.3 + j * 0.2, 0.4 + i * 0.56, z + 0.24, 0.16, 0.4, 0.22, ["e3a84c", "58748a", "9bc8ad", "d47961"][(i + j) % 4])
		"tv":
			f.block(x, 0.4, z, 0.91, 0.8, 0.55, "986249")
			f.block(x, 1.25, z, 1.02, 0.78, 0.12, "23394c")
			f.block(x, 1.25, z + 0.07, 0.89, 0.65, 0.02, "6096be")
		"washer":
			f.block(x, 0.55, z, 0.95, 1.1, 0.8, "edf1f2")
			f.block(x, 0.5, z + 0.41, 0.65, 0.65, 0.1, "476477")
			f.block(x, 0.92, z + 0.42, 0.6, 0.1, 0.05, "223743")
		"coffee":
			f.block(x, 0.49, z, 0.92, 0.98, 0.73, "926146")
			f.block(x, 1.29, z, 0.67, 0.64, 0.49, "293c49")
			f.block(x, 1.12, z + 0.29, 0.25, 0.27, 0.2, "fff1db")

static func repair_cost(k, wear): return maxi(1, ceili(price(k) * wear * 0.0015))
