extends RefCounted
const Banking = preload("res://bank_045.gd")
const Lots = preload("res://lots.gd")
const Construction = preload("res://construction_0461.gd")
const Residents = preload("res://residents.gd")
const LAND = 8000
const X = [-26, -16, 16, 26]
const PRICES = {"roof": 2500, "roof_shed": 2100, "fence": 1500, "garage": 5000, "garden": 1200, "patio": 1800,
	"facade_brick": 1150, "facade_wood": 950, "facade_plaster": 700, "facade_stone": 1400, "facade_mixed": 1250}
const LABELS = {"roof": "Двускатная крыша", "roof_shed": "Односкатная крыша", "fence": "Забор и ворота", "garage": "Гараж", "garden": "Сад", "patio": "Терраса",
	"facade_brick": "Кирпичный фасад", "facade_wood": "Деревянный фасад", "facade_plaster": "Штукатурный фасад",
	"facade_stone": "Каменный фасад", "facade_mixed": "Комбинированный фасад"}
const ROOFS := ["roof", "roof_shed"]
const FACADES := ["facade_brick", "facade_wood", "facade_plaster", "facade_stone", "facade_mixed"]

static func available_extra(record: Dictionary, op: String) -> bool:
	if op == "roof_shed" or op in FACADES:
		return not record.get("upper", false) or record.has("upper_tiles")
	return PRICES.has(op)

static func replace_extra(extras: Dictionary, op: String) -> int:
	var removed := 0
	var choices: Array = FACADES if op in FACADES else ROOFS if op in ROOFS else []
	for key in choices:
		if key != op and extras.has(key):
			extras.erase(key)
			removed += int(PRICES[key])
	extras[op] = true
	return removed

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

static func rent_due(world: Dictionary, minute_: int) -> bool:
	for rec in world.get("estate",{}).values():
		var lease: Dictionary = rec.get("lease",{})
		if not lease.is_empty() and int(lease.get("next",minute_+1)) <= minute_: return true
	return false

static func settle(world) -> bool:
	var m = minute(world)
	var used = {}
	var protected := {}
	var owners = {}
	var living = world.get("npc_047",{}).get("agents",{})
	var real_tenants: bool = world.has("npc_047")
	var changed := false
	for p in world.players.values():
		owners[int(p.id)] = p
		protected[str(p.get("household",{}).get("id",""))] = true
		for ancestor in p.get("lineage", []): protected[str(ancestor.id)] = true
	used = protected.duplicate()
	for rec in world.get("estate", {}).values():
		if rec.has("lease") and rec.lease.has("tenant"): used[rec.lease.tenant] = true
	for address in world.get("estate", {}):
		var rec = world.estate[address]
		if not rec.has("lease") or not owners.has(int(rec.owner)): continue
		var contract = rec.lease
		if m < contract.next: continue
		var days := mini(TERM - int(contract.paid), 1 + int((m - contract.next) / 1440))
		if days <= 0:
			rec.erase("lease")
			changed = true
			continue
		var rate := int(contract.rate)
		if rate <= 0: continue
		var tenant := str(contract.get("tenant",""))
		if tenant.is_empty():
			for j in range(Residents.COUNT):
				var id = str((int(address) * 17 + int(contract.next / 1440) + j) % Residents.COUNT)
				if used.has(id) or (real_tenants and int(living.get(id,{}).get("cash",0)) < rate): continue
				tenant = id
				break
			if tenant.is_empty(): continue
		var renter: Dictionary = living.get(tenant,{})
		if real_tenants:
			if renter.is_empty() or protected.has(tenant): continue
			days = mini(days,int(renter.cash)/rate)
			if days <= 0: continue # no sink, debt, new fees or forced eviction
		var amount := days * rate
		var landlord: Dictionary = owners[int(rec.owner)]
		if landlord.cash + amount > 9007199254740000: continue
		if real_tenants:
			renter.cash = int(renter.cash) - amount
			Banking.record(landlord,int(m/1440),"income:housing",amount,"npc:"+tenant,"cash","Аренда жилья","rent:%s:%s:%d" % [address,tenant,int(contract.next)])
		landlord.cash += amount
		rec.income = rec.get("income", 0) + amount
		contract.tenant = tenant
		used[tenant] = true
		contract.paid += days
		contract.next += days * 1440
		if contract.paid == TERM and m >= contract.next: rec.erase("lease")
		changed = true
	return changed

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

## Upper plans use a separate address; legacy stairs keep their rotated
## plan at the room address. Do not infer active level from clients' UI state.
static func active_address(p: Dictionary) -> int:
	var room := int(p.get("room", 0))
	var pos: Variant = p.get("house_floor_0461", {})
	if pos is Dictionary and pos.get("room") == room and pos.get("floor") == 1:
		var plans: Dictionary = p.get("plans", {})
		if not Construction.route(plans.get(str(room), {}).get("stair")).is_empty() and plans.get(str(room + 100), {}).has("entry_index"):
			return room + 100
	return room

## Mirror only exterior windows in the shared estate record; interiors stay private.
static func sync_facade(p: Dictionary, world: Dictionary) -> void:
	var room := int(p.get("room", 0))
	if room < 30 or room > 33 or p.get("upstairs", false): return
	var rec: Dictionary = world.get("estate", {}).get(str(room), {})
	if rec.get("owner", -1) != p.id or not rec.get("land", false) or not rec.has("tiles"): return
	var active := active_address(p)
	var upper := active != room
	var address := str(active)
	var plan: Dictionary = p.get("plans", {}).get(address, {})
	if plan.get("tiles", "") != rec.get("upper_tiles" if upper else "tiles", ""): return
	var facade := {}
	var stair_void := []
	if upper: stair_void = Construction.route(rec.get("stair")).slice(1, Construction.STEPS - 1)
	for id in Lots.outline(plan):
		if plan.edges.get(id) != "window" or Lots.edge(plan, id) != 1: continue
		var coords: PackedStringArray = id.split(",")
		var cell := Vector2i(int(coords[1]), int(coords[2]))
		var previous := cell + (Vector2i.LEFT if coords[0] == "v" else Vector2i.UP)
		if cell in stair_void or previous in stair_void: continue
		facade[id] = "window"
	var field := "upper_facade_openings" if upper else "facade_openings"
	if facade == rec.get(field, {}): return
	rec[field] = facade
	advance_construction(rec, world)

static func walkable_ground(nav: AStarGrid2D) -> Dictionary:
	var start := Vector2i(nav.get_meta("entry", Lots.ENTRY) * 4)
	if not nav.region.has_point(start) or nav.is_point_solid(start): return {}
	var seen := {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var point: Vector2i = open.pop_back()
		# Interior allows diagonals only when both side cells are open, so
		# cardinal flood fill has the same reachability as its paths.
		for delta in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = point + delta
			if seen.has(next) or not nav.region.has_point(next) or nav.is_point_solid(next): continue
			seen[next] = true
			open.append(next)
	return seen

static func build_upper(p: Dictionary, n: int, world: Dictionary, bits: String, stair_csv: String) -> String:
	var id := str(n)
	var second := str(n + 100)
	var rec: Dictionary = world.estate.get(id, {})
	if rec.get("owner", -1) != p.id or not rec.get("land", false): return "Сначала купите участок"
	if rec.get("listed", false) or rec.has("lease") or rec.has("sale_asking"): return "Сначала снимите объявление"
	if not rec.has("tiles"): return "Сначала постройте первый этаж"
	var old: String = rec.get("upper_tiles", "")
	if rec.get("upper", false) and old.is_empty(): return "Сохранён старый второй этаж"
	var lower: Dictionary = p.get("plans", {}).get(id, {})
	var upper: Dictionary = p.get("plans", {}).get(second, {})
	var ground_layout: Dictionary = p.get("layouts", {}).get(id, {})
	var upper_layout: Dictionary = p.get("layouts", {}).get(second, {})
	if lower.get("tiles", "") != rec.tiles: return "Проверьте план первого этажа"
	if old.is_empty():
		if not upper.is_empty() or not upper_layout.is_empty(): return "Проверьте сохранённый план второго этажа"
	else:
		if upper.get("tiles", "") != old: return "Проверьте сохранённый план второго этажа"
		if rec.get("stair") != stair_csv: return "Нельзя менять установленную лестницу при расширении"
		if bits == old: return "Добавьте площадь"
		if not Construction.mask_valid(bits): return "Проверьте план этажей"
		for i in old.length():
			if old[i] == "1" and bits[i] != "1": return "Нельзя убрать купленную площадь"
	var err := Construction.check(lower, bits, stair_csv, ground_layout, upper_layout)
	if not err.is_empty(): return err
	var cost := Construction.price(bits, old)
	if p.cash < cost: return "Недостаточно денег"
	# Validate the exact post-purchase grid, not its pre-stairs geometry.
	# Keep the stored ground plan unmodified until all checks have passed.
	var interior = load("res://interior.gd")
	var lower_after: Dictionary = lower.duplicate(true)
	lower_after.stair = stair_csv
	err = interior.accessible(n, ground_layout, lower_after)
	if not err.is_empty(): return err
	if old.is_empty():
		var before := walkable_ground(interior.grid(n, ground_layout, lower))
		var after := walkable_ground(interior.grid(n, ground_layout, lower_after))
		var stairs := Construction.route(stair_csv)
		for i in rec.tiles.length():
			if rec.tiles[i] != "1": continue
			var cell: Vector2i = Lots.cell(i)
			if cell in stairs: continue
			var center := cell * 4 + Vector2i(2, 2)
			if before.has(center) and not after.has(center): return "Лестница перекрывает проход в помещение первого этажа"
	var updated: Dictionary = Construction.plan_upper(bits, stair_csv) if old.is_empty() else upper.duplicate(true)
	updated.tiles = bits
	if not old.is_empty():
		for edge in updated.edges:
			if Lots.edge(upper, edge) == 1 and Lots.edge(updated, edge) == 2: return "Не расширяйте через окно или перегородку"
	p.plans[id] = lower_after
	p.plans[second] = updated
	if not p.has("layouts"): p.layouts = {}
	if not p.layouts.has(second): p.layouts[second] = {}
	rec.upper = true
	rec.upper_tiles = bits
	rec.stair = stair_csv
	advance_construction(rec, world)
	p.cash -= cost
	return ("Второй этаж с лестницей" if old.is_empty() else "Второй этаж расширен") + (" • −%d ₽" % cost)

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
		if rec.get("upper", false) and not rec.has("upper_tiles"): return "Нельзя расширить старый двухэтажный проект"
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
	if not available_extra(rec, op) or rec.extras.has(op): return "Недоступно"
	if p.cash < PRICES[op]: return "Недостаточно денег"
	p.cash -= PRICES[op]
	rec.spent = maxi(0, int(rec.spent) - replace_extra(rec.extras, op)) + PRICES[op]
	advance_construction(rec, world)
	return LABELS[op] + " • готово"
