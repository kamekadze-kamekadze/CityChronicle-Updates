extends RefCounted
## Commercial premises use the shared ownership register; no residential room is assigned.
const CAP := 9007199254740000
const TERM := 7
const COFFEE := 41
const FINISH := ["Нейтральная штукатурка", "Тёплый кирпич", "Светлое дерево"]
const FINISH_PRICE := [280, 450, 560]
const UNITS := {
	40: ["Павильон Аркады", "Торговое помещение", "Аркада, 1", "arcade", 22, 11200, 200, "bd6843"],
	41: ["Кофейная точка «Липа»", "Кофейня", "Центральная, 5", "cafe", 18, 9800, 170, "de7450"],
	42: ["Офис на Северной", "Офис", "Северная, 4", "dawn", 20, 11400, 210, "c87340"],
	43: ["Склад пекарни", "Склад", "Рыночная, 8", "bakery", 26, 12000, 215, "c26945"],
	44: ["Гараж на Яблоневой", "Гараж", "Яблоневая, 3", "orchard", 16, 8600, 150, "b85870"],
	45: ["Участок у набережной", "Коммерческий участок", "Набережная, 2", "quay", 35, 9300, 165, "298eae"],
}

static func minute(world: Dictionary) -> int:
	return 480 + int(world.get("seconds", 0) * 0.8)

static func record(estate: Dictionary, unit: int) -> Dictionary:
	return estate.get(str(unit), {})

static func integer(value, low: int, high: int = CAP) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high and value == int(value)

static func valid_record(rec: Dictionary, ids: Dictionary) -> bool:
	if not integer(rec.get("commercial_revision"), 1) or not integer(rec.get("finish", 0), 0, FINISH.size() - 1): return false
	if not rec.get("rent_listed", false) is bool or not rec.get("access", []) is Array: return false
	var access: Array = rec.get("access", [])
	if access.size() > 4: return false
	var seen := {}
	for visitor in access:
		if not integer(visitor, 1) or not ids.has(int(visitor)) or seen.has(int(visitor)) or visitor == rec.get("owner"): return false
		seen[int(visitor)] = true
	if rec.has("commercial_lease"):
		var lease = rec.commercial_lease
		if not lease is Dictionary or not integer(lease.get("tenant"), 1) or not ids.has(int(lease.tenant)) or lease.tenant == rec.get("owner"): return false
		if not integer(lease.get("until"), 1) or not integer(lease.get("paid"), 1): return false
		if rec.get("rent_listed", false) or rec.has("sale_asking"): return false
	if not rec.has("owner") and (rec.has("sale_asking") or rec.get("rent_listed", false) or not access.is_empty()): return false
	if rec.has("lease") or rec.get("land", false) or rec.has("tiles"): return false
	return true

static func active_lease(rec: Dictionary, now: int) -> Dictionary:
	var lease: Dictionary = rec.get("commercial_lease", {})
	return lease if int(lease.get("until", 0)) > now else {}

static func offer(rec: Dictionary, unit: int, player_id: int, now: int) -> Dictionary:
	var row: Array = UNITS[unit]
	var mine := int(rec.get("owner", -1)) == player_id
	var lease := active_lease(rec, now)
	var leased := not lease.is_empty()
	var city := not rec.has("owner")
	var sale := rec.has("sale_asking")
	return {
		"buy": not mine and not leased and (city or sale),
		"rent": not mine and not leased and not sale and (city or bool(rec.get("rent_listed", false))),
		"price": int(rec.get("sale_asking", row[5])),
		"fee": int(row[6]) * TERM,
		"status": "Ваша аренда" if int(lease.get("tenant", -2)) == player_id else (
			"Сдано в аренду" if leased else ("Ваш объект" if mine else (
				"Городское предложение" if city else ("Выставлено на продажу" if sale else (
					"Доступно для аренды" if rec.get("rent_listed", false) else "Владелец не разместил объявление"))))),
	}

static func operator(estate: Dictionary, unit: int, player_id: int, now: int) -> bool:
	var rec := record(estate, unit)
	var lease := active_lease(rec, now)
	if player_id < 1: return false
	if not lease.is_empty(): return int(lease.tenant) == player_id
	return int(rec.get("owner", -1)) == player_id

static func may_visit(estate: Dictionary, unit: int, player_id: int, now: int) -> bool:
	var rec := record(estate, unit)
	var lease := active_lease(rec, now)
	if not lease.is_empty(): return int(lease.tenant) == player_id
	return not rec.has("owner") or operator(estate, unit, player_id, now) or player_id in rec.get("access", [])

static func wallet(p: Dictionary, delta: int) -> bool:
	var cash = p.get("cash")
	return (cash is int or cash is float) and is_finite(cash) and cash >= 0 and cash + delta >= 0 and cash + delta <= CAP

static func person(world: Dictionary, id: int) -> Dictionary:
	if id < 1: return {}
	for p in world.players.values():
		if int(p.id) == id: return p
	return {}

static func touch(rec: Dictionary, world: Dictionary) -> void:
	rec.commercial_revision = maxi(int(rec.get("commercial_revision", 0)), int(world.get("_save", {}).get("revision", 0))) + 1

static func safe_id(s: String) -> bool:
	return s.length() <= 16 and s.is_valid_int() and str(int(s)) == s and int(s) >= 0 and int(s) <= CAP

static func view_for(estate: Dictionary, player_id: int) -> Dictionary:
	var visible := estate.duplicate()
	for unit in UNITS:
		var address := str(unit)
		if not estate.has(address): continue
		var src: Dictionary = estate[address]
		if src.get("owner", -1) == player_id: continue
		var exposed := src.duplicate()
		exposed.access = [player_id] if player_id in src.get("access", []) else []
		var lease: Dictionary = src.get("commercial_lease", {})
		if not lease.is_empty() and int(lease.tenant) != player_id:
			exposed.commercial_lease = {"tenant": 0, "until": lease.until}
		visible[address] = exposed
	return visible

static func apply(p: Dictionary, action: String, world: Dictionary) -> String:
	var a := action.split(":")
	if a.size() < 4 or a.size() > 5 or a[0] != "commercial" or not safe_id(a[2]) or not safe_id(a[3]):
		return "Неверная команда недвижимости"
	var unit := int(a[2])
	if not UNITS.has(unit): return "Объект не найден"
	var op := a[1]
	var needs_arg := op in ["grant", "revoke", "finish"]
	if a.size() != (5 if needs_arg else 4) or (needs_arg and not safe_id(a[4])): return "Проверьте параметры объекта"
	var id := int(p.id)
	var row: Array = UNITS[unit]
	var estate: Dictionary = world.estate
	var rec := record(estate, unit)
	var now := minute(world)
	var lease := active_lease(rec, now)
	if int(a[3]) != int(rec.get("commercial_revision", 0)): return "Объявление изменилось. Обновите карточку"
	var owner_id := int(rec.get("owner", -1))
	var mine := id == owner_id
	if op == "leave":
		if int(p.get("commercial_inside", 0)) != unit: return "Вы уже снаружи"
		p.erase("commercial_inside")
		return "Вы снаружи • " + row[0]
	if op == "enter":
		if unit == 45 or p.get("place", "") != row[3] or not may_visit(estate, unit, id, now): return "Вход недоступен"
		p.commercial_inside = unit
		return "Вы вошли • " + row[0]
	if op == "visit":
		if not may_visit(estate, unit, id, now): return "Доступ в помещение закрыт"
		p.erase("commercial_inside")
		p.place = row[3]
		p.erase("tx")
		p.erase("tz")
		return "Вы у объекта • " + row[0]
	var terms := offer(rec, unit, id, now)
	var fee: int = terms.fee
	var sale: int = row[5]
	match op:
		"buy":
			if not terms.buy: return "Покупка недоступна"
			var owner := person(world, owner_id)
			var price: int = terms.price
			if price < 1 or not wallet(p, -price): return "Недостаточно денег"
			if owner_id > 0 and (owner.is_empty() or not wallet(owner, price)): return "Не удалось зачислить оплату"
			p.cash -= price
			if not owner.is_empty(): owner.cash += price
			rec.owner = id
			rec.erase("sale_asking")
			rec.erase("sale_revision")
			rec.erase("commercial_lease")
			rec.rent_listed = false
			rec.access = []
		"sale":
			if not mine or not lease.is_empty() or rec.has("sale_asking"): return "Продажа недоступна"
			rec.rent_listed = false
			rec.sale_asking = floori(sale * 0.8)
			rec.sale_revision = maxi(int(rec.get("commercial_revision", 0)), int(world.get("_save", {}).get("revision", 0))) + 1
		"withdraw":
			if not mine or not rec.has("sale_asking"): return "Нет вашего объявления"
			rec.erase("sale_asking")
			rec.erase("sale_revision")
		"rent_list", "rent_unlist":
			if not mine or not lease.is_empty() or rec.has("sale_asking") or rec.get("rent_listed", false) == (op == "rent_list"): return "Арендное объявление недоступно"
			rec.rent_listed = op == "rent_list"
		"rent":
			if not terms.rent: return "Аренда недоступна"
			var owner := person(world, owner_id)
			if not wallet(p, -fee): return "Недостаточно денег"
			if owner_id > 0 and (owner.is_empty() or not wallet(owner, fee)): return "Не удалось зачислить аренду"
			p.cash -= fee
			if not owner.is_empty(): owner.cash += fee
			rec.commercial_lease = {"tenant": id, "until": now + TERM * 1440, "paid": fee}
			rec.rent_listed = false
		"rent_end":
			if int(lease.get("tenant", -1)) != id: return "У вас нет активной аренды"
			rec.erase("commercial_lease")
		"finish":
			if not operator(estate, unit, id, now) or rec.has("sale_asking") or unit == 45: return "Нет права на отделку"
			var style := int(a[4])
			if style >= FINISH.size() or style == int(rec.get("finish", 0)): return "Выберите другую отделку"
			if not wallet(p, -FINISH_PRICE[style]): return "Недостаточно денег"
			p.cash -= FINISH_PRICE[style]
			rec.finish = style
		"grant", "revoke":
			if not mine or not lease.is_empty(): return "Только собственник свободного помещения"
			var visitor := int(a[4])
			if visitor == id or person(world, visitor).is_empty(): return "Гость не найден"
			var access: Array = rec.get("access", [])
			if op == "grant":
				if access.size() >= 4 or access.has(visitor): return "Гостевой доступ уже выдан или список заполнен"
				access.append(visitor)
			else:
				var idx := access.find(visitor)
				if idx < 0: return "Доступ не был выдан"
				access.remove_at(idx)
			rec.access = access
		_: return "Неизвестное действие"
	if op != "rent" and lease.is_empty(): rec.erase("commercial_lease")
	touch(rec, world)
	estate[str(unit)] = rec
	match op:
		"buy": return "Коммерческий объект куплен"
		"rent": return "Аренда оплачена за 7 игровых дней"
		"rent_end": return "Аренда завершена • ранее уплаченное не возвращается"
		"sale": return "Выставлено на продажу • %d ₽" % int(rec.sale_asking)
		"withdraw": return "Объявление о продаже снято"
		"rent_list": return "Помещение открыто для аренды"
		"rent_unlist": return "Объявление аренды снято"
		"finish": return "Новая отделка • " + FINISH[int(a[4])]
		"grant": return "Гостевой доступ выдан"
		"revoke": return "Гостевой доступ отозван"
	return "Готово"
