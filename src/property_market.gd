extends RefCounted
const Lots = preload("res://lots.gd")
const Construction = preload("res://construction_0461.gd")
const Residents = preload("res://residents.gd")
const LAND = 8000
const X = [-26, -16, 16, 26]
const PRICES = {"roof": 2500, "fence": 1500, "garage": 5000, "garden": 1200, "patio": 1800}
const LABELS = {"roof": "Скатная крыша", "fence": "Забор и ворота", "garage": "Гараж", "garden": "Сад", "patio": "Терраса"}
const TERM = 7

static func minute(world):
	return 480 + int(world.get("seconds", 0) * 0.8)

static func rent(rec, base):
	if not rec.has("land"): return base
	var lower: String = rec.get("tiles", "")
	var upper: String = rec.get("upper_tiles", lower if rec.get("upper", false) else "")
	return 450 + (lower.count("1") + upper.count("1")) * 12 + rec.get("extras", {}).size() * 100

static func sale(rec, base, prices, m):
	var value = base
	if rec.has("tiles"): value = int(rec.tiles.count("1") * Lots.UNIT * prices.estate.resale / 100)
	if rec.has("land"):
		if rec.has("upper_tiles"):
			value += int(rec.upper_tiles.count("1") * Lots.UNIT * prices.estate.resale / 100)
		elif rec.get("upper", false): value *= 2
		value += int((LAND + rec.get("spent", 0)) * prices.estate.resale / 100)
	return int(value * [100, 103, 107, 102, 98, 95, 99][int(m / 1440) % 7] / 100)

static func lease(p, rec, op, fee, m):
	if rec.get("owner", -1) != p.id: return "Только для собственника"
	if op == "stop":
		if not rec.has("lease"): return "Нет объявления"
		rec.erase("lease")
		return "Аренда завершена. Уже полученная плата остаётся у вас"
	if rec.has("lease") or rec.get("listed", false): return "Сначала снимите объявление"
	if rec.has("land") and not rec.has("tiles"): return "Сначала постройте дом"
	rec.lease = {"next": m + 60, "rate": fee, "paid": 0}
	return "Поиск жильца • %d ₽ в день" % fee

static func settle(world):
	var m = minute(world)
	var used = {}
	var owners = {}
	for p in world.players.values():
		owners[int(p.id)] = p
		used[p.get("household", {}).get("id", "")] = true
		for ancestor in p.get("lineage", []): used[ancestor.id] = true
	for rec in world.get("estate", {}).values():
		if rec.has("lease") and rec.lease.has("tenant"): used[rec.lease.tenant] = true
	for address in world.get("estate", {}):
		var rec = world.estate[address]
		if not rec.has("lease") or not owners.has(int(rec.owner)): continue
		var contract = rec.lease
		if m < contract.next: continue
		if not contract.has("tenant"):
			for j in range(Residents.COUNT):
				var id = str((int(address) * 17 + int(contract.next / 1440) + j) % Residents.COUNT)
				if not used.has(id):
					used[id] = true
					contract.tenant = id
					break
			if not contract.has("tenant"): continue
		var days = mini(TERM - int(contract.paid), 1 + int((m - contract.next) / 1440))
		var amount = days * contract.rate
		owners[int(rec.owner)].cash += amount
		rec.income = rec.get("income", 0) + amount
		contract.paid += days
		contract.next += days * 1440
		if contract.paid == TERM and m >= contract.next: rec.erase("lease")

static func switch_level(p):
	var id = str(int(p.room))
	var second = str(int(p.room) + 100)
	for bag in [p.plans, p.layouts]:
		var current = bag[id]
		bag[id] = bag[second]
		bag[second] = current
	p.upstairs = not p.get("upstairs", false)
	return "Второй этаж" if p.upstairs else "Первый этаж"

static func advance_construction(rec: Dictionary, world: Dictionary) -> void:
	# The world revision prevents an older draft matching a repurchased lot.
	rec.construction_revision = maxi(int(rec.get("construction_revision", 0)), int(world.get("_save", {}).get("revision", 0))) + 1

## Mirror only exterior windows in the shared estate record; room plans stay with the owner.
static func sync_facade(p: Dictionary, world: Dictionary) -> void:
	var room := int(p.get("room", 0))
	if room < 30 or room > 33 or p.get("upstairs", false): return
	var address := str(room)
	var rec: Dictionary = world.get("estate", {}).get(address, {})
	if rec.get("owner", -1) != p.id or not rec.get("land", false) or not rec.has("tiles"): return
	var plan: Dictionary = p.get("plans", {}).get(address, {})
	if plan.get("tiles", "") != rec.tiles: return
	var facade := {}
	for id in Lots.outline(plan):
		if plan.edges.get(id) == "window" and Lots.edge(plan, id) == 1:
			facade[id] = "window"
	if facade == rec.get("facade_openings", {}): return
	rec.facade_openings = facade
	advance_construction(rec, world)

static func build_upper(p: Dictionary, n: int, world: Dictionary, bits: String, stair_csv: String) -> String:
	var id := str(n)
	var second := str(n + 100)
	var rec: Dictionary = world.estate.get(id, {})
	if rec.get("owner", -1) != p.id or not rec.get("land", false): return "Сначала купите участок"
	if rec.get("listed", false) or rec.has("lease") or rec.has("sale_asking"): return "Сначала снимите объявление"
	if not rec.has("tiles"): return "Сначала постройте первый этаж"
	if rec.get("upper", false): return "Второй этаж уже есть"
	var lower: Dictionary = p.get("plans", {}).get(id, {})
	var ground_layout: Dictionary = p.get("layouts", {}).get(id, {})
	if lower.get("tiles", "") != rec.tiles: return "Проверьте план первого этажа"
	if p.get("plans", {}).has(second) or not p.get("layouts", {}).get(second, {}).is_empty():
		return "Проверьте сохранённый план второго этажа"
	var err := Construction.check(lower, bits, stair_csv, ground_layout)
	if not err.is_empty(): return err
	var cost := Construction.price(bits)
	if p.cash < cost: return "Недостаточно денег"
	# Validate continuous ground approach at the same resolution as the room actor.
	var interior = load("res://interior.gd")
	var nav: AStarGrid2D = interior.grid(n, ground_layout, lower)
	var landing: Vector2 = Vector2(Construction.route(stair_csv).front()) + Vector2(0.5, 0.5)
	var at := Vector2i(landing * 4)
	var origin := Vector2i(nav.get_meta("entry", Lots.ENTRY) * 4)
	if not nav.region.has_point(at) or nav.is_point_solid(at) or nav.get_id_path(origin, at).is_empty():
		return "Оставьте проход от входа к лестнице"
	lower.stair = stair_csv
	p.plans[second] = Construction.plan_upper(bits, stair_csv)
	if not p.has("layouts"): p.layouts = {}
	p.layouts[second] = {}
	rec.upper = true
	rec.upper_tiles = bits
	rec.stair = stair_csv
	advance_construction(rec, world)
	p.cash -= cost
	return "Второй этаж с лестницей • −%d ₽" % cost

static func build(p, n, world, op, arg):
	var id = str(n)
	var rec = world.estate.get(id, {})
	if op == "land":
		if rec: return "Участок уже куплен"
		if p.cash < LAND: return "Недостаточно денег"
		p.cash -= LAND
		world.estate[id] = {"land": true, "owner": p.id, "listed": false, "finish": 0, "extras": {}, "spent": 0}
		advance_construction(world.estate[id], world)
		return "Участок куплен • выберите площадь дома"
	if rec.get("owner", -1) != p.id: return "Сначала купите участок"
	if rec.listed or rec.has("lease"): return "Сначала снимите объявление"
	if op == "plot" or op == "expand":
		if rec.has("tiles") != (op == "expand"): return "Проверьте план дома"
		if rec.get("upper", false): return "Расширяйте первый этаж до постройки второго"
		var old = rec.get("tiles", "")
		var error = Lots.check(arg, old)
		if error != "": return error
		var cost = (arg.count("1") - old.count("1")) * Lots.UNIT
		if p.cash < cost: return "Недостаточно денег"
		if not p.has("plans"): p.plans = {}
		if not p.has("layouts"): p.layouts = {}
		if old == "":
			p.plans[id] = Lots.plan(arg)
			p.layouts[id] = {}
		else:
			var updated = p.plans[id].duplicate(true)
			updated.tiles = arg
			for k in updated.edges:
				if Lots.edge(p.plans[id], k) == 1 and Lots.edge(updated, k) == 2: return "Не расширяйте через окно"
			p.plans[id] = updated
		rec.tiles = arg
		advance_construction(rec, world)
		p.cash -= cost
		return "Дом • %d м²" % arg.count("1")
	if not rec.has("tiles"): return "Сначала постройте дом"
	if op == "upper": return "Выберите план второго этажа и лестницу"
	if not PRICES.has(op) or rec.extras.has(op): return "Недоступно"
	if p.cash < PRICES[op]: return "Недостаточно денег"
	p.cash -= PRICES[op]
	rec.spent += PRICES[op]
	rec.extras[op] = true
	advance_construction(rec, world)
	return LABELS[op] + " • готово"
