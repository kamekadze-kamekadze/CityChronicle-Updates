extends RefCounted
## Authority for the existing coffee stand. The nested company never owns a second license.
const Legacy = preload("res://business_045.gd")
const Commercial = preload("res://commercial_0461.gd")
const Residents = preload("res://residents.gd")
const Workforce = preload("res://workforce_0463.gd")
const Money = preload("res://company_money_0464.gd")
const Buyers = preload("res://npc_business_047.gd")
const Career = preload("res://career_045.gd")
const CAP := 1000000000
const HISTORY := 64
const PERIODS := 365
const UNIT := Commercial.COFFEE
const TAXES_ENABLED := false
const KINDS := ["sales", "supplies", "wage", "rent", "fund", "withdraw", "license", "transfer"]

static func initial(b: Dictionary, tenure := "owned") -> Dictionary:
	var w = Workforce
	var c := {"version":1, "balance":0, "units":int(b.get("stock", false)), "opening":480, "closing":1080, "days":127, "history":[], "periods":{}, "serial":0, "staffing":w.initial() if w else {}, "notifications":[], "tenure":tenure,
		"tax":{"enabled":TAXES_ENABLED,"base":0,"rate_bps":0,"period_days":30,"assessed":0,"paid":0,"due":0,"payments":[]}}
	# Historical operations are additive display data, never balance credits.
	var history: Array = b.get("history", []).duplicate()
	history.reverse()
	for row in history:
		if not row is Dictionary or not Commercial.integer(row.get("day"), 0, 60000000) or not Commercial.integer(row.get("amount"), -CAP, CAP): continue
		var kind := ""
		match row.get("label"):
			"Выручка за партию": kind = "sales"
			"Запас для партии": kind = "supplies"
			"Оплата работнику": kind = "wage"
			"Лицензия": kind = "license"
		if not kind.is_empty(): ledger(c, int(row.day), kind, int(row.amount), str(row.label), Legacy.STOCK_COST if kind == "sales" else 0, true)
	return c

static func read_company(b: Dictionary) -> Dictionary:
	var c = b.get("company", {})
	return c if c is Dictionary else {}

static func valid(c, b: Dictionary, owner_id := 0) -> bool:
	if not c is Dictionary or c.get("version") != 1 or c.get("tenure") not in ["owned","rented","legacy"]: return false
	if not Money.valid(c,owner_id): return false
	if c.has("customer_047") and not Buyers.valid_analytics(c.customer_047): return false
	for field in ["balance"]:
		if not Commercial.integer(c.get(field), 0, CAP): return false
	if not Commercial.integer(c.get("serial"),0,9007199254740000): return false
	if not Commercial.integer(c.get("units"), 0, 1) or bool(c.units) != b.get("stock"): return false
	if not Commercial.integer(c.get("opening"), 0, 1439) or not Commercial.integer(c.get("closing"), int(c.opening) + 1, 1440) or not Commercial.integer(c.get("days"), 1, 127): return false
	if not c.get("periods") is Dictionary or c.periods.size() > PERIODS or not c.get("history") is Array or c.history.size() > HISTORY: return false
	if not c.get("notifications") is Array or c.notifications.size() > 12 or not c.get("staffing") is Dictionary or not c.get("tax") is Dictionary: return false
	for row in c.history:
		if not row is Dictionary or not Commercial.integer(row.get("day"), 0) or not Commercial.integer(row.get("amount"), -CAP, CAP) or row.get("kind") not in KINDS: return false
		for field in ["minute","balance","cashbox"]:
			if row.get(field) != null and not Commercial.integer(row[field],0): return false
		for field in ["source","target","status"]:
			if row.has(field) and (not row[field] is String or row[field].length() > 40): return false
	for key in c.periods:
		if not key is String or not Commercial.safe_id(key) or not c.periods[key] is Dictionary: return false
		for property in c.periods[key]:
			if property not in KINDS + ["balance","cashbox","sales_count","cogs"] or not Commercial.integer(c.periods[key][property], -Legacy.CASH_CAP, Legacy.CASH_CAP): return false
	for notice in c.notifications:
		if not notice is String or notice.length() > 140: return false
	var w = Workforce
	return not w or w.valid(c.staffing)

static func ledger(c: Dictionary, day: int, kind: String, amount: int, label: String, cogs := 0, historic := false, minute := -1, source := "", target := "") -> void:
	c.serial = int(c.serial) + 1
	if source.is_empty():
		match kind:
			"sales": source = "customers"
			"license","fund": source = "personal_cash"
			_: source = "account"
	if target.is_empty():
		match kind:
			"license": target = "city"
			"supplies": target = "supplier"
			"rent": target = "landlord"
			"wage": target = "employee"
			"withdraw": target = "personal_cash"
			_: target = "account"
	c.history.push_front({"id":c.serial,"day":day,"minute":null if minute < 0 else minute,"kind":kind,"amount":amount,"label":label,"source":source,"target":target,"status":"ok","transaction_id":"%s/%d" % [c.get("account_id","legacy"),c.serial],"balance":null if historic else c.balance,"cashbox":null if historic else c.get("cashbox",0)})
	if c.history.size() > HISTORY: c.history.resize(HISTORY)
	var key := str(day)
	var row: Dictionary = c.periods.get(key, {})
	row[kind] = clampi(int(row.get(kind, 0)) + amount,-Legacy.CASH_CAP,Legacy.CASH_CAP)
	if not historic:
		row.balance = c.balance
		row.cashbox = c.get("cashbox",0)
	if kind == "sales":
		row.sales_count = int(row.get("sales_count",0)) + 1
		row.cogs = int(row.get("cogs",0)) + cogs
	c.periods[key] = row
	if c.periods.size() > PERIODS:
		var oldest := day
		for existing in c.periods: oldest = mini(oldest, int(existing))
		c.periods.erase(str(oldest))

static func notify(c: Dictionary, msg: String) -> void:
	if not c.notifications.is_empty() and c.notifications[0] == msg: return
	c.notifications.push_front(msg)
	if c.notifications.size() > 12: c.notifications.resize(12)

static func market(p: Dictionary, world: Dictionary, m: int) -> Dictionary:
	var id := int(p.id)
	var rec := Commercial.record(world.estate, UNIT)
	var offer := Commercial.offer(rec, UNIT, id, m)
	var b := Legacy.book(p)
	var owns_license: bool = not b.is_empty() and read_company(b).get("tenure", "") != "rented"
	var premises := Commercial.operator(world.estate, UNIT, id, m)
	var lease := Commercial.active_lease(rec, m)
	var mine := int(rec.get("owner", -1)) == id and lease.is_empty()
	var permitted: bool = b.is_empty() or b.get("closed",false) or not premises or not b.has("commercial_unit") or (mine and read_company(b).get("tenure") == "rented")
	var property_price := 0 if mine else int(offer.price)
	var license_price := 0 if owns_license else Legacy.LICENSE
	return {"buy":permitted and (offer.buy or mine), "rent":permitted and (offer.rent or (not mine and premises)), "premises":premises, "bound":b.has("commercial_unit"),
		"buy_price":property_price + license_price, "buy_premises":property_price, "buy_license":license_price,
		"rent_price":0 if premises and not mine else int(offer.fee), "status":offer.status,
		"finish":int(rec.get("finish", 0)), "first_stock":0 if b.get("stock", false) else Legacy.STOCK_COST,
		"revision":int(rec.get("commercial_revision",0)), "lease_until":int(lease.get("until",0)) if int(lease.get("tenant",-1)) == id else 0}

static func materialize(p: Dictionary, b: Dictionary) -> Dictionary:
	var old := read_company(b)
	if not old.is_empty(): return old
	var c := initial(b, "owned" if b.has("commercial_unit") else "legacy")
	b.company = c
	if b.has("customer_047") and Buyers.valid_analytics(b.customer_047):
		c.customer_047 = b.customer_047
	b.erase("customer_047")
	# Prior one-shot offers are not silently promoted to persistent agreements.
	b.staff = 0
	return c

static func acquire(p: Dictionary, b: Dictionary, fields: PackedStringArray, m: int, world: Dictionary) -> String:
	var choice := fields[1]
	var terms := market(p, world, m)
	if fields.size() not in [3, 4] or not Commercial.safe_id(fields[2]) or int(fields[2]) != terms.revision: return "Предложение изменилось. Обновите карточку"
	if not bool(terms[choice]): return "Предложение недоступно"
	if b.is_empty() and p.has("business_045"): return "Прежняя лицензия повреждена. Покупка остановлена"
	var total: int = terms.buy_price if choice == "buy" else terms.rent_price
	# New catalog commands bind the button's quoted total as well as the estate revision.
	# Lease expiry can modify the total without changing the record revision.
	if fields.size() == 4 and (not Commercial.safe_id(fields[3]) or int(fields[3]) != total):
		return "Стоимость изменилась. Обновите карточку"
	# The existing property owner is the only recipient of a sale/rental. Its preflight
	# occurs before any business wallet or license mutation.
	if not Commercial.wallet(p, -total): return "Недостаточно личных средств"
	var rec := Commercial.record(world.estate, UNIT)
	var old_revision: int = terms.revision
	var existed := not b.is_empty()
	var changed_premises := false
	var property_price := 0
	if not terms.premises:
		var offer := Commercial.offer(rec, UNIT, int(p.id), m)
		property_price = int(offer.price) if choice == "buy" else int(offer.fee)
		var result := Commercial.apply(p, "commercial:%s:%d:%d" % [choice, UNIT, old_revision], world)
		if int(Commercial.record(world.estate, UNIT).get("commercial_revision", 0)) == old_revision: return result
		changed_premises = true
	if b.is_empty():
		b = {"stock":false,"staff":0,"sale_day":-1,"income":0,"expenses":0,"history":[]}
		p.business_045 = b
	var c := materialize(p, b)
	Money.hydrate(c,int(p.id),m if not existed else -1)
	b.closed = false
	b.commercial_unit = UNIT
	var day := int(m / 1440)
	# Never downgrade a permanent license simply because its holder leased premises.
	if choice == "buy":
		c.tenure = "owned"
		var license := total - property_price
		if license > 0:
			p.cash -= license
			ledger(c, day, "license", -license, "Лицензия оплачена владельцем",0,false,m)
			Legacy.log_event(b, day, "Лицензия", -license)
	elif not existed:
		c.tenure = "rented"
	if choice == "rent" and not existed and not changed_premises:
		property_price = int(Commercial.active_lease(Commercial.record(world.estate,UNIT),m).get("paid",0))
	if choice == "rent" and property_price > 0:
		ledger(c, day, "rent", -property_price, "Первый период аренды оплачен владельцем",0,false,m,"personal_cash","landlord")
		Legacy.log_event(b, day, "Аренда помещения", -property_price)
	notify(c, "Кофейная точка готова к работе")
	return "Кофейная точка открыта" if choice == "buy" else "Кофейная точка арендована"

static func is_open(c: Dictionary, m: int) -> bool:
	var minute := posmod(m, 1440)
	return (int(c.days) & (1 << (int(m / 1440) % 7))) != 0 and minute >= int(c.opening) and minute < int(c.closing)

static func customers(m: int, cap := 2) -> int:
	var count := 0
	for id in range(Residents.COUNT):
		var slot: Array = Residents.schedule(id, m)
		if slot[0] == "cafe":
			count += 1
			if count == cap: break
	return count

static func demand_count(world: Dictionary, m: int, cap := 2) -> int:
	return mini(cap,Buyers.candidates(world,m).size()) if Buyers.enabled(world) else customers(m,cap)

## Project only today's actionable offer to the utility evaluator; no money or
## staffing contract data leaves the authoritative simulation.
static func npc_context(world: Dictionary, m: int, online_ids: Array = []) -> Dictionary:
	var unavailable := {"cafe_available":false,"cafe_owner":0,"cafe_price":350,"cafe_reason":"closed"}
	for operator in world.get("players",{}).values():
		var b := Legacy.book(operator)
		if b.is_empty(): continue
		var c := read_company(b)
		var ow := int(operator.id)
		if not Buyers.may_sell(world,ow,m): continue
		var owner_at_shop: bool = operator.get("place") == "cafe" and ow in online_ids
		if not Legacy.can_operate(operator,world.estate,m) or (not c.is_empty() and not is_open(c,m)):
			if unavailable.cafe_owner == 0: unavailable.cafe_owner = ow
			continue
		unavailable.cafe_owner = ow
		if not b.get("stock",false) or int(b.sale_day) >= int(m / 1440):
			unavailable.cafe_reason = "stockout"
			continue
		var contract: Dictionary = c.get("staffing",{}).get("contract",{})
		var working := false
		if Workforce.on_shift(contract,m) and int(c.get("balance",0)) >= int(contract.get("wage",CAP)):
			if contract.get("kind") == "npc":
				var attendance := int(Workforce.skills_effects(contract).attendance)
				var local_start := maxi(int(contract.start),int(c.opening)) + Workforce.clock_in_delay(contract,int(m/1440),attendance)
				working = int(m % 1440) >= local_start
			elif contract.get("kind") == "resident":
				working = Workforce.resident_present(world,ow,contract)
			elif contract.get("kind") == "player":
				var employee := Commercial.person(world,int(contract.id))
				working = employee.get("place") == "cafe" and int(contract.id) in online_ids
		if not (working or owner_at_shop):
			unavailable.cafe_reason = "no_staff"
			continue
		return {"cafe_available":true,"cafe_owner":ow,"cafe_price":350 if working else 275,"cafe_reason":""}
	return unavailable

## Earlier licenses can retain personal cash accounting. A real order still
## funds all such sales; old command strings have no synthetic-income bypass.
static func legacy_checkout(p: Dictionary, action: String, world: Dictionary, minute: int, modifier: int) -> String:
	var op := action.get_slice(":",1)
	if op not in ["run","work"] or not Buyers.enabled(world):
		return Legacy.apply(p,action,minute,world.players,modifier,world.estate)
	var operator := Legacy.find_player(world.players,action.get_slice(":",2)) if op == "work" else p
	var b := Legacy.book(operator)
	if b.is_empty(): return "Кофейная точка недоступна"
	var previous := int(b.sale_day)
	var price := Legacy.price(op=="work",modifier)
	if not Buyers.may_sell(world,int(operator.id),minute): return "Кофейную точку обслуживает другой оператор"
	var orders := Buyers.quote(world,minute,price,int(operator.id))
	if orders.is_empty(): return "Нет ожидающих покупателей, готовых оплатить заказ"
	var result := Legacy.apply(p,action,minute,world.players,modifier,world.estate)
	if int(b.sale_day) != previous:
		Buyers.complete(world,int(operator.id),b,minute,orders,55)
	return result

static func status(p: Dictionary, b: Dictionary, c: Dictionary, world: Dictionary, m: int) -> String:
	if b.is_empty(): return "У вас пока нет бизнеса"
	if b.get("closed",false): return "Предприятие закрыто"
	if not Legacy.can_operate(p, world.estate, m): return "Право на помещение закончилось"
	if not is_open(c, m): return "Вне рабочего времени"
	if int(b.get("sale_day",-1)) >= int(m / 1440): return "Сегодня партия уже обслужена"
	if int(c.units) == 0: return "Закончились ингредиенты"
	var w = Workforce
	var contract: Dictionary = c.staffing.get("contract", {})
	if not contract.is_empty() and w and w.on_shift(contract, m):
		if int(c.balance) < int(contract.wage): return "Недостаточно средств для зарплаты"
		return "Сотрудник на смене"
	return "Ожидает владельца или сотрудника"

static func reserve(p: Dictionary, b: Dictionary, c: Dictionary, world: Dictionary, m: int) -> int:
	var contract: Dictionary = c.staffing.get("contract",{})
	if Legacy.can_operate(p,world.estate,m) and int(b.sale_day) < int(m / 1440) and not contract.is_empty() and Workforce.on_shift(contract,m):
		return mini(int(c.balance), int(contract.wage))
	return 0

static func view(p: Dictionary, world: Dictionary, m: int, online_players: Array) -> Dictionary:
	var b := Legacy.book(p)
	var c := read_company(b)
	if c.is_empty() and not b.is_empty():
		c = initial(b, "owned" if b.has("commercial_unit") else "legacy")
		if b.has("customer_047") and Buyers.valid_analytics(b.customer_047): c.customer_047 = b.customer_047
	var w = Workforce
	var people: Dictionary = w.view(world, int(p.id), m) if w else {}
	if not c.is_empty():
		# Snapshots must be own-only; per-user staffing projection below carries cross-player data.
		c = c.duplicate()
		Money.hydrate(c,int(p.id),-1)
		c.notifications = c.notifications.duplicate()
		c.closed = b.get("closed",false)
		c.reserved = reserve(p,b,c,world,m)
		c.available = int(c.balance) - int(c.reserved)
		c.account_status = "inactive" if b.get("closed",false) else "active"
		c.customer_analytics_047 = Buyers.analytics(c)
		c.resident_applications_047 = Workforce.resident_applications(world,c)
		c.staffing = c.staffing.duplicate()
		c.staffing.erase("resident_applicants")
		c.erase("customer_047")
		var lease_until := int(market(p, world, m).lease_until)
		if lease_until > m and lease_until - m <= 1440: c.notifications.push_front("Аренда заканчивается в течение игровых суток")
	return {"market":market(p, world, m),"company":c,"personal_bank":p.get("savings",0),"status":status(p,b,c,world,m),"candidates":w.candidates() if w else [],
		"employment":people.get("employment",[]),"offers":people.get("offers",[]),"vacancies":people.get("vacancies",[]),"busy_npcs":people.get("busy_npcs",[]),"players":online_players,"taxes_enabled":TAXES_ENABLED}

## Returns the authoritative outcome, not an inference from a generic sequence acknowledgement.
static func transfer_money(p: Dictionary, action: String, world: Dictionary) -> Dictionary:
	var outcome := {"state":"declined", "detail":"Некорректная сумма или направление перевода", "transaction_id":""}
	if not action.begins_with("business3:transfer:") or action.length() > 100: return outcome
	var fields := action.split(":", true, 5)
	if fields.size() != 4 or not Money.ROUTES.has(fields[2]) or not Commercial.safe_id(fields[3]): return outcome
	var amount := int(fields[3])
	var info: Array = Money.ROUTES[fields[2]]
	var b := Legacy.book(p)
	if b.is_empty():
		outcome.detail = "Перевод не выполнен: у вас нет счёта предприятия"
		return outcome
	var c := read_company(b)
	# Validate inadmissible commands without changing the old business or its staffing.
	var check := c if not c.is_empty() else initial(b, "owned" if b.has("commercial_unit") else "legacy")
	var m := Commercial.minute(world)
	var reserved := reserve(p,b,check,world,m)
	var error := Money.transfer_error(p,check,info,amount,reserved)
	if not error.is_empty():
		outcome.detail = error
		return outcome
	if c.is_empty(): c = materialize(p,b)
	if not Money.transfer(p,c,info,amount,reserved): return outcome
	Money.hydrate(c,int(p.id),-1)
	var signed := -amount if info[2] == "withdraw" else amount
	ledger(c,int(m / 1440),info[2],signed,"Перевод между счетами",0,false,m,info[0],info[1])
	return {"state":"success","detail":"Перевод выполнен • %d ₽" % amount,"transaction_id":c.history[0].transaction_id}

static func apply(p: Dictionary, action: String, world: Dictionary, modifier: int, online_ids: Array) -> String:
	var fields := action.split(":", true, 6)
	if fields.size() < 2 or fields[0] != "business3" or action.length() > 100: return "Неверная команда бизнеса"
	var op := fields[1]
	if op == "transfer": return str(transfer_money(p,action,world).detail)
	var m := Commercial.minute(world)
	var day := int(m / 1440)
	var b := Legacy.book(p)
	if op in ["buy", "rent"]: return acquire(p, b, fields, m, world)
	var c := read_company(b)
	var w = Workforce
	if op in ["accept","reject","apply","resign"]:
		return w.apply(p,c,fields,m,world) if w else "Найм недоступен"
	if op in ["pickup","work"]:
		if fields.size() != 3 or not Commercial.safe_id(fields[2]): return "Укажите предприятие"
		var regular: Dictionary = Career.profile(p).active
		if p.get("place") != "cafe" or p.get("shift",false) or int(regular.get("day",-1)) == day: return "Завершите другую смену и придите в кафе"
		if int(p.get("cafe_staff_day_045",-1)) >= day: return "Сегодня вы уже обслуживали партию"
		var employer := Commercial.person(world,int(fields[2]))
		if employer.is_empty() or int(employer.id) == int(p.id): return "Предприятие не найдено"
		var eb := Legacy.book(employer)
		var ec := read_company(eb)
		var contract: Dictionary = ec.get("staffing",{}).get("contract",{})
		if contract.get("kind") != "player" or int(contract.get("id",-1)) != int(p.id) or not w or not w.on_shift(contract,m): return "Нет подтверждённой смены"
		if not eb.has("commercial_unit") or not Legacy.can_operate(employer,world.estate,m) or not is_open(ec,m): return "Предприятие сейчас не работает"
		var here := Vector2(float(p.get("tx",1000)),float(p.get("tz",1000)))
		if op == "pickup":
			if here.distance_to(Vector2(-22,-6)) > 2.0: return "Подойдите к стойке за заказом"
			if int(eb.sale_day) >= day or int(ec.units) < 1 or int(ec.balance) < int(contract.wage): return "Нет заказа, пригодного для выдачи"
			if Buyers.enabled(world) and Buyers.quote(world,m,Legacy.price(true,modifier),int(employer.id)).is_empty(): return "Нет ожидающих покупателей, готовых оплатить заказ"
			p.company_pickup_0463 = {"employer":int(employer.id),"hired":int(contract.hired),"minute":m}
			return "Заказ принят у стойки"
		if here.distance_to(Vector2(-16,-2)) > 2.0: return "Сначала доставьте заказ на столик кафе"
		var receipt: Dictionary = p.get("company_pickup_0463",{})
		if int(receipt.get("employer",0)) != int(employer.id) or int(receipt.get("hired",-1)) != int(contract.hired) or not Commercial.integer(m - int(receipt.get("minute",-1)),0,90) or int(int(receipt.minute) / 1440) != day:
			return "Сначала получите заказ у стойки"
		var result := sell(employer,eb,ec,world,m,modifier,contract,p)
		if int(eb.sale_day) == day: p.erase("company_pickup_0463")
		return result
	if b.is_empty(): return "Купите или арендуйте кофейную точку"
	if c.is_empty(): c = materialize(p,b)
	if op in ["hire_npc","fire","staff_schedule","offer","vacancy","accept_applicant","reject_applicant","offer_resident","reject_resident"]:
		if not w: return "Найм недоступен"
		if op == "offer" and (fields.size() < 3 or not Commercial.safe_id(fields[2]) or int(fields[2]) not in online_ids): return "Игрок сейчас недоступен"
		if op in ["hire_npc","offer","vacancy","accept_applicant","offer_resident"] and not Workforce.available(p,world,m): return "Сначала возобновите работу точки"
		return w.apply(p,c,fields,m,world)
	if op == "sale_destination":
		if fields.size() != 3 or fields[2] not in Money.MODES: return "Неизвестный способ оплаты"
		Money.hydrate(c,int(p.id),-1)
		c.sale_destination = fields[2]
		return "Способ оплаты сохранён"
	if op in ["fund","withdraw"]:
		if fields.size() != 3 or not Commercial.safe_id(fields[2]): return "Введите целую положительную сумму"
		var amount := int(fields[2])
		var sign_ := 1 if op == "fund" else -1
		var after := int(c.balance) + amount * sign_
		var reserved := reserve(p,b,c,world,m) if op == "withdraw" else 0
		if amount <= 0 or amount > CAP or after < reserved or after > CAP or not Commercial.wallet(p, -amount * sign_): return "Недоступная сумма с учётом резерва"
		p.cash -= amount * sign_
		c.balance = after
		ledger(c,day,op,amount*sign_,"Пополнение владельцем" if sign_ > 0 else "Вывод владельцем",0,false,m)
		return "Счёт пополнен" if sign_ > 0 else "Средства выведены"
	if op == "renew":
		var terms := market(p,world,m)
		if fields.size() != 3 or not Commercial.safe_id(fields[2]) or int(fields[2]) != terms.revision: return "Условия аренды изменились"
		if not b.has("commercial_unit") or terms.premises or not terms.rent: return "Продление сейчас недоступно"
		var rec := Commercial.record(world.estate,UNIT)
		var fee: int = terms.rent_price
		if fee <= 0 or int(c.balance) - reserve(p,b,c,world,m) < fee: return "Недостаточно средств предприятия на аренду"
		var lessor := Commercial.person(world,int(rec.get("owner",-1)))
		if rec.has("owner") and (lessor.is_empty() or not Commercial.wallet(lessor,fee)): return "Не удалось зачислить аренду"
		# Same estate record, terms and revision as the commercial market; only source of money differs.
		if not lessor.is_empty(): lessor.cash += fee
		rec.commercial_lease = {"tenant":int(p.id),"until":m + Commercial.TERM * 1440,"paid":fee}
		rec.rent_listed = false
		Commercial.touch(rec,world)
		world.estate[str(UNIT)] = rec
		c.balance = int(c.balance) - fee
		ledger(c,day,"rent",-fee,"Новый период аренды",0,false,m)
		Legacy.log_event(b,day,"Аренда помещения",-fee)
		notify(c,"Аренда продлена на 7 игровых дней")
		return "Аренда продлена на 7 игровых дней"
	if op == "schedule":
		if fields.size() != 5 or not Commercial.safe_id(fields[2]) or not Commercial.safe_id(fields[3]) or not Commercial.safe_id(fields[4]): return "Проверьте рабочие часы"
		var start := int(fields[2])
		var stop := int(fields[3])
		var days := int(fields[4])
		if start >= stop or stop > 1440 or days < 1 or days > 127: return "Проверьте рабочие часы"
		c.opening = start
		c.closing = stop
		c.days = days
		return "Расписание предприятия сохранено"
	if fields.size() != 2: return "Неверные параметры"
	match op:
		"close":
			b.closed = true
			return "Точка закрыта, счёт и договоры сохранены"
		"resume":
			if b.has("commercial_unit") and not Commercial.operator(world.estate,UNIT,int(p.id),m): return "Право на помещение закончилось"
			b.closed = false
			return "Предприятие снова открыто"
		"stock":
			if not Legacy.can_operate(p,world.estate,m): return "Сначала возобновите работу точки"
			if p.get("place") != "cafe": return "Закупка доступна в кафе «Липа»"
			if c.units: return "Ингредиенты уже на складе"
			if int(c.balance) - reserve(p,b,c,world,m) < Legacy.STOCK_COST: return "Недостаточно доступных средств на закупку"
			c.balance = int(c.balance) - Legacy.STOCK_COST
			c.units = 1
			b.stock = true
			ledger(c,day,"supplies",-Legacy.STOCK_COST,"Ингредиенты для партии",0,false,m)
			Legacy.log_event(b,day,"Запас для партии",-Legacy.STOCK_COST)
			return "Ингредиенты на складе"
		"run":
			if p.get("place") != "cafe": return "Подойдите к кафе «Липа»"
			return sell(p,b,c,world,m,modifier,{})
	return "Действие бизнеса не найдено"

static func sell(p: Dictionary, b: Dictionary, c: Dictionary, world: Dictionary, m: int, modifier: int, contract: Dictionary, employee := {}, known_clients := -1) -> String:
	var day := int(m / 1440)
	if c.is_empty() or not Legacy.can_operate(p,world.estate,m): return "Предприятие закрыто или нет помещения"
	if not is_open(c,m): return "Вне рабочего времени"
	if int(b.sale_day) >= day: return "Сегодня партия уже обслужена"
	if int(c.units) < 1: return "Закончились ингредиенты"
	var living_city := Buyers.enabled(world)
	if not living_city:
		if known_clients < 0: known_clients = customers(m)
		if known_clients <= 0: return "Сейчас нет клиентов"
	var wage := int(contract.get("wage",0))
	if wage < 0 or int(c.balance) < wage or (not employee.is_empty() and not Commercial.wallet(employee,wage)): return "Недостаточно средств для зарплаты"
	var effects := Workforce.skills_effects(contract)
	var quality_mod := clampi(int(effects.quality_pct) - 100, -3, 3) if contract.get("kind") in ["npc","resident"] else 0
	var revenue := Legacy.price(not contract.is_empty(), modifier + quality_mod)
	var destination := str(c.get("sale_destination","account"))
	var receiver := int(Money.value(p,c,destination))
	if receiver + revenue > CAP: return "Лимит выбранного счёта"
	var orders := Buyers.quote(world,m,revenue,int(p.id)) if living_city else []
	if living_city and orders.is_empty(): return "Нет ожидающих покупателей, готовых оплатить заказ"
	var npc_wage: bool = living_city and wage > 0 and contract.get("kind") == "npc" and employee.is_empty()
	if npc_wage and not Buyers.worker_can_receive(world,int(contract.id),wage): return "Счёт сотрудника недоступен"
	var city_worker := Workforce.city_resident(world,int(contract.get("id",0))) if contract.get("kind") == "resident" else {}
	if contract.get("kind") == "resident" and (not Workforce.resident_present(world,int(p.id),contract) or not Commercial.integer(city_worker.get("cash"),0,1000000000-wage)): return "Сотрудник ещё не начал смену или счёт недоступен"
	c.units = 0
	b.stock = false
	b.sale_day = day
	Money.set_value(p,c,destination,receiver + revenue)
	if living_city: Buyers.complete(world,int(p.id),c,m,orders,int(effects.satisfaction))
	ledger(c,day,"sales",revenue,"Обслужена партия",Legacy.STOCK_COST,false,m,"customers",destination)
	Legacy.log_event(b,day,"Выручка за партию",revenue)
	if wage > 0:
		c.balance = int(c.balance) - wage
		ledger(c,day,"wage",-wage,"Зарплата за обслуженную партию",0,false,m)
		Legacy.log_event(b,day,"Оплата работнику",-wage)
		if not employee.is_empty():
			employee.cash += wage
			employee.cafe_staff_day_045 = day
		elif npc_wage:
			Buyers.pay_worker(world,int(contract.id),wage)
		elif not city_worker.is_empty():
			city_worker.cash = int(city_worker.cash)+wage
			city_worker.skills.craft = mini(100,int(city_worker.skills.craft)+1)
			city_worker.skills.service = mini(100,int(city_worker.skills.service)+1)
		var w = Workforce
		w.record_work(contract,int(effects.service_minutes),1,wage,day)
		if not city_worker.is_empty(): city_worker.cafe_xp = int(contract.xp)
		notify(c,"Партия обслужена, зарплата выплачена")
	else:
		notify(c,"Партия обслужена")
	return "Партия продана • %d ₽ %s" % [revenue,"в кассу" if destination == "cashbox" else "на расчётный счёт"]

static func npc_ready(b: Dictionary, c: Dictionary, contract: Dictionary, m: int) -> bool:
	if c.is_empty() or contract.get("kind") not in ["npc","resident"] or not Workforce.on_shift(contract,m) or not is_open(c,m): return false
	return int(c.units) > 0 and int(b.sale_day) < int(m / 1440) and int(c.balance) >= int(contract.wage)

static func ready_operator(world: Dictionary, m: int, modifier := 0) -> Dictionary:
	var clients := -1
	for p in world.players.values():
		var b := Legacy.book(p)
		var c := read_company(b)
		var contract: Dictionary = c.get("staffing",{}).get("contract",{})
		if not npc_ready(b,c,contract,m) or not Workforce.available(p,world,m): continue
		if contract.get("kind") == "resident" and not Workforce.resident_present(world,int(p.id),contract): continue
		var effects := Workforce.skills_effects(contract)
		var now := m % 1440
		var start := maxi(int(c.opening),int(contract.start))
		var day := int(m / 1440)
		var clock_in_delay := Workforce.clock_in_delay(contract, day, int(effects.attendance))
		if now < start + clock_in_delay + int(effects.service_minutes): continue
		if Buyers.enabled(world):
			var quality_mod := clampi(int(effects.quality_pct) - 100,-3,3)
			var orders := Buyers.quote(world,m,Legacy.price(true,modifier + quality_mod),int(p.id))
			if not orders.is_empty():
				# The automatic worker must do real work after arrival, not a sale at the first frame.
				var first: Dictionary = Buyers.roster(world)[orders[0].id]
				if m >= int(first.eta) + mini(15,int(effects.service_minutes)):
					return {"player":p,"clients":orders.size()}
			continue
		if clients < 0: clients = customers(m, 5)
		var needed := 3 - mini(1,int(effects.demand_bonus)/2) - int(int(effects.satisfaction) >= 72)
		if clients >= needed: return {"player":p,"clients":clients}
	return {}

static func visible_worker(world: Dictionary, m: int) -> Dictionary:
	for p in world.players.values():
		var b := Legacy.book(p)
		var c := read_company(b)
		var contract: Dictionary = c.get("staffing",{}).get("contract",{})
		if c.is_empty() or contract.get("kind") not in ["npc","resident"] or not Workforce.on_shift(contract,m) or not is_open(c,m) or not Workforce.available(p,world,m): continue
		var profile := Workforce.city_resident(world,int(contract.id)) if contract.kind == "resident" else Workforce.candidate(int(contract.id))
		if profile.is_empty() or (contract.kind == "resident" and not Workforce.resident_present(world,int(p.id),contract)): continue
		return {"id":int(contract.id),"name":str(contract.name),"look":profile.look,"style":profile.style,"age":profile.age,"stage":"serving" if npc_ready(b,c,contract,m) else "waiting"}
	return {}

static func tick(world: Dictionary, m: int, modifier: int, ready := {}) -> bool:
	if ready.is_empty(): ready = ready_operator(world,m,modifier)
	if ready.is_empty(): return false
	var p: Dictionary = ready.player
	var b := Legacy.book(p)
	var c := read_company(b)
	var units := int(c.units)
	sell(p,b,c,world,m,modifier,c.staffing.contract,{},int(ready.clients))
	return units > int(c.units)
