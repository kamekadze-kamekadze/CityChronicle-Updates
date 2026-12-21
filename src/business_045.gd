extends RefCounted

const Commercial = preload("res://commercial_0461.gd")
const LICENSE := 4000
const STOCK_COST := 500
const STAFF_PAY := 250
const SOLO_SALES := 750
const STAFFED_SALES := 950
const CASH_CAP := 9007199254740000
const STAFF_CAP := 1
const HISTORY_CAP := 30

static func book(p: Dictionary) -> Dictionary:
	var data = p.get("business_045")
	if not data is Dictionary or not data.get("stock") is bool or not data.get("history") is Array: return {}
	for key in ["staff","sale_day","income","expenses"]:
		var v = data.get(key)
		if not (v is int or v is float) or not is_finite(v) or v < -1 or v > CASH_CAP or v != int(v): return {}
	if data.has("commercial_unit") and data.commercial_unit != Commercial.COFFEE: return {}
	if data.has("closed") and not data.closed is bool: return {}
	return data

static func wallet_ok(p: Dictionary, delta: int) -> bool:
	var cash = p.get("cash")
	return (cash is int or cash is float) and is_finite(cash) and cash + delta >= 0 and cash + delta <= CASH_CAP

static func log_event(b: Dictionary, day: int, label: String, amount: int) -> void:
	b.history.push_front({"day":day, "label":label, "amount":amount})
	if b.history.size() > HISTORY_CAP: b.history.resize(HISTORY_CAP)
	if amount > 0: b.income += amount
	else: b.expenses -= amount

static func find_player(players: Dictionary, id: String) -> Dictionary:
	for candidate in players.values():
		if str(int(candidate.get("id", -1))) == id: return candidate
	return {}

static func price(staffed: bool, modifier: int) -> int:
	return int((STAFFED_SALES if staffed else SOLO_SALES) * (100 + clampi(modifier, -10, 10)) / 100)

static func can_operate(p: Dictionary, estate, now: int) -> bool:
	var b := book(p)
	if b.is_empty() or b.get("closed", false): return false
	# Existing street licenses remain usable. A premises-linked stand cannot
	# operate once a lease ends or its owner sells it.
	if not b.has("commercial_unit"): return true
	return estate is Dictionary and Commercial.operator(estate, Commercial.COFFEE, int(p.id), now)

static func apply(p: Dictionary, action: String, m: int, players: Dictionary, modifier: int = 0, estate = null) -> String:
	var parts := action.split(":")
	if parts.size() < 2: return "Нет действия"
	var op := parts[1]
	if parts.size() != (3 if op in ["hire","work"] else 2): return "Неверное действие"
	if p.get("place") != "cafe" and (not estate is Dictionary or op not in ["open", "bind", "close"]): return "Подойдите к кафе «Липа»"
	var day := int(m / 1440.0)
	var b := book(p)
	if op == "close":
		if b.is_empty() or b.get("closed", false): return "Кофейная стойка уже закрыта"
		b.closed = true
		b.staff = 0
		return "Стойка закрыта • лицензия и запасы сохранены"
	if op in ["bind", "open"]:
		if not b.is_empty() and not b.get("closed", false) and op == "open": return "Кофейная стойка уже открыта"
		if estate is Dictionary and not Commercial.operator(estate, Commercial.COFFEE, int(p.id), m): return "Купите или арендуйте кофейную точку в приложении «Недвижимость»"
		if not b.is_empty():
			if estate is Dictionary: b.commercial_unit = Commercial.COFFEE
			b.closed = false
			return "Стойка открыта в помещении"
		if op == "bind" or p.has("business_045"): return "Лицензия недоступна"
		if not wallet_ok(p, -LICENSE): return "Лицензия стоит %d ₽" % LICENSE
		p.cash -= LICENSE
		b = {"stock":false,"staff":0,"sale_day":-1,"income":0,"expenses":0,"history":[]}
		if estate is Dictionary: b.commercial_unit = Commercial.COFFEE
		log_event(b, day, "Лицензия", -LICENSE)
		p.business_045 = b
		return "Кофейная стойка открыта"
	if op == "work":
		var owner := find_player(players, parts[2])
		var owned := book(owner)
		if owned.is_empty() or owner.is_empty() or owner.id == p.id or owner.get("place") != "cafe" or owned.get("staff") != p.id or not can_operate(owner, estate, m):
			return "Нет предложения о работе у этой стойки"
		if int(p.get("cafe_staff_day_045", -1)) == day: return "Сегодня рабочая партия уже обслужена"
		return sell(owner, owned, day, p, modifier)
	if b.is_empty(): return "Откройте кофейную стойку"
	if not can_operate(p, estate, m): return "Стойка закрыта или право на помещение закончилось"
	match op:
		"hire":
			if parts[2] == "0":
				b.staff = 0
				return "Предложение снято"
			var candidate := find_player(players, parts[2])
			if candidate.is_empty() or candidate.id == p.id: return "Работник не найден"
			b.staff = int(candidate.id)
			return "Предложена работа • %d ₽ за партию" % STAFF_PAY
		"stock":
			if b.stock: return "Припасы уже закуплены"
			if not wallet_ok(p, -STOCK_COST): return "Партия припасов стоит %d ₽" % STOCK_COST
			p.cash -= STOCK_COST
			b.stock = true
			log_event(b, day, "Запас для партии", -STOCK_COST)
			return "Запас для партии куплен"
		"run":
			return sell(p, b, day, {}, modifier)
	return "Нет действия"

static func sell(owner: Dictionary, b: Dictionary, day: int, employee: Dictionary, modifier: int) -> String:
	if int(b.get("sale_day", -1)) >= day: return "Сегодня партия уже продана"
	if not b.get("stock", false): return "Сначала закупите припасы"
	var revenue := price(not employee.is_empty(), modifier)
	var wage := STAFF_PAY if not employee.is_empty() else 0
	if not wallet_ok(owner, revenue - wage) or (wage and not wallet_ok(employee, wage)): return "Баланс недоступен"
	owner.cash += revenue - wage
	b.stock = false
	b.sale_day = day
	log_event(b, day, "Выручка за партию", revenue)
	if wage:
		employee.cash += wage
		employee.cafe_staff_day_045 = day
		log_event(b, day, "Оплата работнику", -wage)
	return "Партия продана • %d ₽ выручки" % revenue
