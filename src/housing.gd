extends RefCounted
const Market = preload("res://property_market.gd")
const X = [-27, -22, -11, -5, 5, 11, 22, 27]
const FINISH = ["Морской", "Терракота", "Лесной", "Лавандовый"]
const PAINT = ["6196ab", "cb7959", "548877", "8579aa"]
const BOARDS = ["b38b67", "d6af80", "9e795d", "bfa697"]

static func building(room):
	if room >= 30: return int(room) - 21
	return 0 if room <= 5 else 1 + int((room - 6) / 3)

static func floor_no(room):
	return int(room) if room <= 5 else 1 + int(room - 6) % 3

static func address(b):
	if b >= 9: return "Садовая, %d" % (b - 8)
	return "Центральная, 7" if b == 0 else "Северная, %d" % b

static func unit(room):
	if room >= 30: return address(building(room)) + " • дом"
	return "%s • этаж %d" % [address(building(room)), floor_no(room)]

static func porch(p, b):
	if b >= 9 and b <= 12:
		p.place = "porch"
		p.porch = b
		p.tx = Market.X[b - 9] * 4
		p.tz = 240
		return address(b)
	if b < 1 or b > X.size(): return "Адрес не найден"
	p.place = "porch"
	p.porch = b
	p.tx = X[b - 1] * 4
	p.tz = -80
	return address(b)

static func enter(p):
	p.erase("tx")
	p.erase("tz")
	p.place = "home"
	return "Вход • " + unit(p.room)

const TYPES = ["Студия", "Однокомнатная", "Двухкомнатная", "Трёхкомнатная"]

static func kind(n):
	if n >= 30: return 3
	return [0, 1, 2, 3, 3][int(n) - 1] if n <= 5 else (building(n) + floor_no(n) - 2) % 4

static func fee(n, prices):
	if n >= 30: return 1200
	var e = prices.estate
	return int(e.center[int(n) - 1]) if n <= 5 else int(e.north[kind(n)] + (floor_no(n) - 1) * e.floor_step)

static func cost(n, prices):
	return int(fee(n, prices) * prices.estate.months)

static func resale(n, prices):
	return int(cost(n, prices) * prices.estate.resale / 100)

static func vacate(p):
	p.room = 0
	p.finish = 0
	if p.place == "home":
		p.place = "lobby"
		p.tx = 24
		p.tz = 9

const Lots = preload("res://lots.gd")
static func transfer_sale(p: Dictionary, seller, rec: Dictionary, n: int, world: Dictionary, quote: String, revision: String) -> String:
	var amount := int(rec.get("sale_asking", 0))
	if seller == null or seller.id == p.id or amount <= 0 or quote != str(amount) or revision != str(int(rec.get("sale_revision", 0))): return "Объявление неактуально"
	if p.cash < amount: return "Недостаточно денег"
	if seller.cash > 9007199254740991 - amount: return "Не удалось зачислить оплату"
	var addresses := [str(n), str(n + 100)]
	for address in addresses:
		if not seller.get("layouts", {}).get(address, {}).is_empty(): return "Мебель продавца не убрана на склад"
		if not p.get("layouts", {}).get(address, {}).is_empty(): return "Сначала уберите собственную мебель в этом объекте"
	if not p.has("plans"): p.plans = {}
	for address in addresses:
		p.plans.erase(address)
		var plans: Dictionary = seller.get("plans", {})
		if plans.has(address):
			p.plans[address] = plans[address].duplicate(true)
			plans.erase(address)
		seller.get("layouts", {}).erase(address)
	rec.owner = p.id
	rec.erase("sale_asking")
	rec.erase("sale_revision")
	rec.listed = false
	if n >= 30: Market.advance_construction(rec, world)
	p.cash -= amount
	seller.cash += amount
	return "Объект куплен • −%d ₽" % amount

static func trade(p, a, world, prices, local_only = false):
	var parts = a.split(":")
	if parts.size() not in [3, 4, 5, 6] or not parts[2].is_valid_int(): return "Неверный адрес"
	var n = int(parts[2])
	if n < 1 or n > 33: return "Нет квартиры"
	var b = building(n)
	var id = str(n)
	var rec = world.estate.get(id, {})
	var owner = rec.get("owner", -1)
	var mine = owner == p.get("id", -2)
	var resident = null
	var seller = null
	for u in world.players.values():
		if u.room == n or u.get("return_room", 0) == n: resident = u
		if u.id == owner: seller = u
	var op = parts[1]
	var checked_project = op in ["plot_checked", "expand_checked", "upper_checked"]
	if checked_project:
		if n < 30 or parts.size() != (6 if op == "upper_checked" else 5) or not parts[3].is_valid_int() or parts[3].length() > 16:
			return "Проверьте проект"
	elif parts.size() > 4 and op != "buy_offer":
		return "Неверная операция"
	if op in ["offer_sale", "withdraw_sale", "buy_offer"]:
		if op == "withdraw_sale":
			if not mine or not rec.has("sale_asking"): return "Нет объявления о продаже"
			rec.erase("sale_asking")
			rec.erase("sale_revision")
			return "Объявление о продаже снято"
		if resident != null or rec.has("lease") or rec.get("listed", false): return "Сначала освободите объект и снимите аренду"
		if rec.has("mortgage"): return "Заложенный объект нельзя продать"
		if op == "offer_sale":
			if not mine or rec.has("sale_asking") or parts.size() != 3: return "Проверьте право собственности"
			for address in [id, str(n + 100)]:
				if not p.get("layouts", {}).get(address, {}).is_empty(): return "Сначала уберите мебель на склад"
			var price: int = Market.sale(rec, 0 if n >= 30 else resale(n, prices), prices, Market.minute(world))
			if price <= 0: return "Нет доступной цены"
			rec.sale_asking = price
			rec.sale_revision = int(world.get("_save", {}).get("revision", 0)) + 1
			return "Выставлено на продажу • %d ₽" % price
		if parts.size() != 5: return "Подтвердите цену и объявление"
		return transfer_sale(p, seller, rec, n, world, parts[3], parts[4])
	if rec.has("sale_asking") and op != "leave": return "Сначала снимите объявление о продаже"
	if rec.has("lease") and op != "stop": return "Сначала завершите аренду жителю"
	if op in ["npc", "stop"]:
		if resident != null: return "Жильё занято"
		return Market.lease(p, rec, op, Market.rent(rec, fee(n, prices)), Market.minute(world))
	if n >= 30:
		if checked_project:
			if not mine or not rec.get("land", false): return "Сначала купите участок"
			if resident != null and resident.id != p.id: return "Жильё занято"
			if int(parts[3]) != int(rec.get("construction_revision", 0)):
				return "Участок изменился. Откройте план заново"
			if op == "upper_checked": return Market.build_upper(p, n, world, parts[4], parts[5])
			return Market.build(p, n, world, "expand" if op == "expand_checked" else "plot", parts[4])
		if op in ["land", "upper", "plot", "expand"] or Market.PRICES.has(op):
			if resident != null and resident.id != p.id: return "Жильё занято"
			return Market.build(p, n, world, op, parts[3] if parts.size() == 4 else "")
		if not rec.has("tiles") and op != "sell": return "На участке ещё нет дома"
	if op in ["plot", "expand"] and parts.size() == 4:
		return Lots.purchase(p, n, world, parts[3], op == "expand")
	if op == "visit":
		if n >= 30 and p.room == n:
			return enter(p)
		if n < 30 or not mine or resident != null or p.has("return_room"): return "Дом недоступен"
		if p.get("upstairs", false): Market.switch_level(p)
		if p.room:
			p.return_room = p.room
			p.return_finish = p.get("finish", 0)
		p.room = n
		p.finish = rec.get("finish", 0)
		return enter(p)
	if p.has("return_room") and op in ["leave", "move", "rent"]: return "Сначала выйдите из дома во двор"
	if op == "leave":
		if p.room != n: return "Вы здесь не живёте"
		if p.get("upstairs", false): Market.switch_level(p)
		vacate(p)
		if b: porch(p, b)
		return "Квартира освобождена"
	if op == "buy":
		if not rec.is_empty(): return "У квартиры уже есть собственник"
		if resident != null and p.room != n: return "Квартира уже занята"
		return "Обновите игру и выберите площадь"
	if op in ["sell", "list", "unlist"]:
		if not mine: return "Только для собственника"
		if resident != null: return "Сначала освободите квартиру"
		if op == "sell":
			if rec.has("mortgage"): return "Заложенный объект нельзя продать"
			var amount = Market.sale(rec, 0 if n >= 30 else resale(n, prices), prices, Market.minute(world))
			if parts.size() == 4 and parts[3] != str(amount): return "Цена изменилась. Обновите предложение"
			for key in [id, str(n + 100)]:
				p.get("plans", {}).erase(key)
				p.get("layouts", {}).erase(key)
			world.estate.erase(id)
			p.cash += amount
			return "Продано городу • +%d ₽" % amount
		rec.listed = op == "list"
		return "Жильё доступно для аренды" if rec.listed else "Объявление снято"
	if op not in ["rent", "move"]: return "Неизвестная операция"
	if local_only:
		if b == 0 and not p.place in ["home", "lobby"]: return "Подойдите к дому №7"
		if b != 0 and (p.place != "porch" or p.get("porch", 0) != b): return "Подойдите к подъезду"
	if p.room == n: return enter(p)
	if resident != null: return "Квартира уже занята"
	if op == "move" and not mine: return "Только для собственника"
	if not mine and not rec.is_empty() and ( not rec.listed or seller == null): return "Квартира не сдаётся"
	var rent_price = 0 if mine else Market.rent(rec, fee(n, prices))
	if p.cash < rent_price: return "Недостаточно денег"
	if p.get("upstairs", false): Market.switch_level(p)
	p.cash -= rent_price
	if seller != null:
		seller.cash += rent_price
		rec.listed = false
	if not mine and rec.has("tiles"):
		if not p.has("plans"): p.plans = {}
		if not p.has("layouts"): p.layouts = {}
		if p.plans.get(id, {}).get("tiles", "") != rec.tiles:
			p.plans[id] = Lots.plan(rec.tiles)
			p.layouts[id] = {}
	elif not rec.has("tiles") and p.get("plans", {}).get(id, {}).has("tiles"):
		p.plans.erase(id)
		p.layouts.erase(id)
	if not mine and rec.get("upper", false):
		var second = str(n + 100)
		var second_tiles: String = rec.get("upper_tiles", rec.tiles)
		var stair: String = rec.get("stair", "")
		var plan: Dictionary = p.plans.get(second, {})
		# A stale layout must not be reused across distinct structural plans,
		# but a matching rental plan keeps already placed belongings.
		if plan.get("tiles", "") != second_tiles or plan.get("stair", "") != stair:
			p.plans[second] = Market.Construction.plan_upper(second_tiles, stair)
			p.layouts[second] = {}
		if not stair.is_empty(): p.plans[id].stair = stair
		else: p.plans[id].erase("stair")
	p.room = n
	p.finish = rec.get("finish", b % 4)
	enter(p)
	return "Ключи получены • " + unit(n)
