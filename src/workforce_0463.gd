extends RefCounted
## One barista slot per company. Players accept immutable offer revisions;
## an application alone never creates a contract.
const Commercial = preload("res://commercial_0461.gd")
const LIMIT := 9007199254740000
const MAX_PENDING := 12
const MAX_PAYMENTS := 24
const MAX_FORMER := 8
const MIN_WAGE := 180
const MAX_WAGE := 340
const DEFAULT_WAGE := 250
const DEFAULT_START := 480
const DEFAULT_END := 1080
const DEFAULT_DAYS := 31
const OFFER_MINUTES := 7 * 1440
const SKILLS := ["craft", "speed", "quality", "social", "reliability", "learning"]
const PROFILES := [
	["Мила Орлова", 19, 0, "Начинающий", [35, 46, 42, 60, 58, 82], [1, 1, 2, 1, 0, 2, 0]],
	["Денис Заречный", 23, 2, "Бариста", [56, 72, 55, 47, 75, 62], [0, 0, 0, 2, 1, 0, 0]],
	["София Мельник", 31, 5, "Опытный бариста", [75, 61, 80, 82, 78, 52], [1, 2, 3, 3, 2, 0, 0]],
	["Олег Соснов", 43, 9, "Старший бариста", [88, 85, 94, 78, 90, 45], [0, 0, 1, 2, 0, 1, 0]],
]

static func initial() -> Dictionary:
	return {"contract": {}, "offers": {}, "vacancy": false, "applicants": {}, "revision": 0, "former": [], "npc_xp": {}}

static func candidate(id: int) -> Dictionary:
	if id < 1 or id > PROFILES.size(): return {}
	var profile: Array = PROFILES[id - 1]
	var skills := {}
	for n in SKILLS.size():
		skills[SKILLS[n]] = profile[4][n]
	var expertise: int = int(skills.craft) + int(skills.speed) + int(skills.quality) + int(skills.social) + int(skills.reliability)
	var wage := clampi(155 + floori(expertise * 0.26) + int(profile[2]) * 5, MIN_WAGE, MAX_WAGE)
	return {"id": id, "name": profile[0], "age": profile[1], "experience": profile[2], "qualification": profile[3], "profession": "Бариста", "look": (id - 1) % 3, "style": profile[5].duplicate(), "skills": skills, "wage": wage, "start": DEFAULT_START, "end": DEFAULT_END, "days": DEFAULT_DAYS}

static func candidates() -> Array:
	var result: Array = []
	for id in range(1, PROFILES.size() + 1):
		result.append(candidate(id))
	return result

static func clock_in_delay(contract: Dictionary, day: int, attendance: int) -> int:
	return 15 if posmod(day * 19 + int(contract.id) * 11, 100) >= attendance else 0

static func skills_effects(contract: Dictionary) -> Dictionary:
	var id := int(contract.get("id", 0))
	var xp := clampi(int(contract.get("xp", 0)), 0, 1000)
	var raw: Array = PROFILES[id - 1][4] if contract.get("kind") == "npc" and id >= 1 and id <= PROFILES.size() else contract.get("resident_skill", [55, 55, 55, 55, 65, 55])
	var growth := mini(12, floori(xp / 40.0))
	var craft := mini(100, int(raw[0]) + growth)
	var speed := mini(100, int(raw[1]) + growth)
	var quality := mini(100, int(raw[2]) + growth)
	var social := mini(100, int(raw[3]) + growth)
	var reliability := mini(100, int(raw[4]) + growth)
	var learning := int(raw[5])
	return {
		"service_minutes": maxi(15, 60 - floori(speed / 2.0)),
		"quality_pct": 90 + floori(craft / 5.0),
		"satisfaction": quality,
		"demand_bonus": floori(social / 25.0),
		"attendance": 80 + floori(reliability / 5.0),
		"xp_per_task": 1 + floori(learning / 30.0)
	}

static func record_work(contract: Dictionary, minutes: int, tasks: int, wage: int, day: int = 0) -> void:
	if contract.is_empty() or minutes < 0 or tasks < 1 or wage < 0: return
	contract.xp = mini(1000, int(contract.xp) + mini(tasks, 1000) * int(skills_effects(contract).xp_per_task))
	contract.tasks = mini(LIMIT, int(contract.tasks) + mini(tasks, 1000000))
	contract.minutes = mini(LIMIT, int(contract.minutes) + mini(minutes, 1440))
	contract.paid = mini(LIMIT, int(contract.paid) + mini(wage, MAX_WAGE))
	if wage > 0:
		contract.payment_history.push_front({"day": day, "amount": mini(wage, MAX_WAGE)})
		if contract.payment_history.size() > MAX_PAYMENTS: contract.payment_history.resize(MAX_PAYMENTS)

static func number(v, lo: int, hi: int = LIMIT) -> bool:
	return (v is int or v is float) and is_finite(v) and v >= lo and v <= hi and v == int(v)

static func valid_schedule(start, finish, days) -> bool:
	return number(start, 0, 1410) and number(finish, int(start) + 30, 1440) and number(days, 1, 127)

static func on_shift(contract: Dictionary, minute: int) -> bool:
	if contract.is_empty() or minute < 0: return false
	var weekday := floori(minute / 1440.0) % 7
	var tod := minute % 1440
	return int(contract.get("days", 0)) & (1 << weekday) != 0 and tod >= int(contract.get("start", 0)) and tod < int(contract.get("end", 0))

static func valid_contract(c: Dictionary) -> bool:
	var kind = c.get("kind")
	if kind not in ["npc","player","resident"]: return false
	if not number(c.get("id"), 1000 if kind == "resident" else 1, PROFILES.size() if kind == "npc" else (1199 if kind == "resident" else LIMIT)) or not c.get("name") is String or c.name.length() > 80: return false
	if c.has("resident_skill"):
		if kind != "resident" or not c.resident_skill is Array or c.resident_skill.size() != 6: return false
		for skill in c.resident_skill:
			if not number(skill,0,100): return false
	if not number(c.get("wage"), MIN_WAGE, MAX_WAGE) or not valid_schedule(c.get("start"), c.get("end"), c.get("days")): return false
	for key in ["hired", "xp", "tasks", "minutes", "paid"]:
		if not number(c.get(key), 0, 1000 if key == "xp" else LIMIT): return false
	if not c.get("payment_history") is Array or c.payment_history.size() > MAX_PAYMENTS: return false
	for payment in c.payment_history:
		if not payment is Dictionary or not number(payment.get("day"), 0) or not number(payment.get("amount"), 1, MAX_WAGE): return false
	return true

static func valid(state: Dictionary) -> bool:
	for key in ["contract", "offers", "applicants"]:
		if not state.get(key) is Dictionary: return false
	if not state.get("vacancy") is bool or not number(state.get("revision"), 0): return false
	var c: Dictionary = state.contract
	if not c.is_empty() and not valid_contract(c): return false
	var former = state.get("former", [])
	if not former is Array or former.size() > MAX_FORMER: return false
	for old in former:
		if not old is Dictionary or not valid_contract(old) or not number(old.get("ended"), int(old.hired)): return false
	var learned = state.get("npc_xp", {})
	if not learned is Dictionary or learned.size() > PROFILES.size(): return false
	for key in learned:
		if not key is String or not int_arg(key, 1, PROFILES.size()) or not number(learned[key], 0, 1000): return false
	if state.offers.size() > MAX_PENDING or state.applicants.size() > MAX_PENDING: return false
	for key in state.offers:
		var offer = state.offers[key]
		if not offer is Dictionary or not number(offer.get("player"), 1) or str(int(offer.player)) != key: return false
		if not number(offer.get("id"), 1, int(state.revision)) or not number(offer.get("expires"), 1): return false
		if not number(offer.get("wage"), MIN_WAGE, MAX_WAGE) or not valid_schedule(offer.get("start"), offer.get("end"), offer.get("days")): return false
	for key in state.applicants:
		var applicant = state.applicants[key]
		if not applicant is Dictionary or not number(applicant.get("id"), 1) or str(int(applicant.id)) != key: return false
		if not applicant.get("name") is String or applicant.name.length() > 80 or not number(applicant.get("minute"), 0): return false
	var city = state.get("resident_applicants",{})
	if not city is Dictionary or city.size() > MAX_PENDING: return false
	for key in city:
		var entry = city[key]
		if not key is String or not int_arg(key,1000,1199) or not entry is Dictionary or not number(entry.get("minute"),0): return false
	var offer = state.get("resident_offer",{})
	if not offer is Dictionary: return false
	if not offer.is_empty() and (not number(offer.get("candidate"),1000,1199) or not number(offer.get("minute"),0,LIMIT-OFFER_MINUTES) or not number(offer.get("wage"),MIN_WAGE,MAX_WAGE) or not valid_schedule(offer.get("start"),offer.get("end"),offer.get("days"))): return false
	return true

static func company_for(player: Dictionary) -> Dictionary:
	var book = player.get("business_045", {})
	if not book is Dictionary: return {}
	var c = book.get("company", {})
	return c if c is Dictionary else {}

static func state_for(company: Dictionary) -> Dictionary:
	var state = company.get("staffing", {})
	return state if state is Dictionary and not state.is_empty() else {}

static func player_id(player: Dictionary) -> int:
	var id = player.get("id", 0)
	return int(id) if number(id, 1) else 0

static func player_name(player: Dictionary) -> String:
	return str(player.get("name", "Игрок %d" % player_id(player))).left(80)

static func available(player: Dictionary, world: Dictionary, minute: int) -> bool:
	var book = player.get("business_045", {})
	if not book is Dictionary or book.is_empty() or book.get("closed", false): return false
	if book.has("commercial_unit"):
		var estate = world.get("estate", {})
		return estate is Dictionary and Commercial.operator(estate, Commercial.COFFEE, player_id(player), minute)
	return false

static func free_displaced_npc(world: Dictionary, id: int, minute: int) -> void:
	for p in world.players.values():
		var state := state_for(company_for(p))
		var old: Dictionary = state.get("contract",{})
		if old.get("kind") == "npc" and int(old.id) == id and not Commercial.operator(world.estate,Commercial.COFFEE,player_id(p),minute):
			end_contract(state,minute)

static func busy(world: Dictionary, kind: String, id: int) -> bool:
	for owner in world.get("players", {}).values():
		if not owner is Dictionary: continue
		var c = state_for(company_for(owner)).get("contract", {})
		if c is Dictionary and c.get("kind") == kind and int(c.get("id", 0)) == id: return true
	return false

static func prior_xp(world: Dictionary, id: int) -> int:
	var highest := 0
	for owner in world.get("players", {}).values():
		if not owner is Dictionary: continue
		var state := state_for(company_for(owner))
		var learned: Dictionary = state.get("npc_xp", {})
		highest = maxi(highest, clampi(int(learned.get(str(id), 0)), 0, 1000))
	return highest

static func contract(kind: String, id: int, name: String, terms: Dictionary, minute: int) -> Dictionary:
	return {"kind": kind, "id": id, "name": name.left(80), "wage": int(terms.wage), "start": int(terms.start),
		"end": int(terms.end), "days": int(terms.days), "hired": minute, "xp": 0, "tasks": 0, "minutes": 0,
		"paid": 0, "payment_history": []}

static func default_terms(wage: int = DEFAULT_WAGE) -> Dictionary:
	return {"wage": wage, "start": DEFAULT_START, "end": DEFAULT_END, "days": DEFAULT_DAYS}

static func make_offer(s: Dictionary, target: int, terms: Dictionary, minute: int) -> bool:
	var key := str(target)
	for id in s.offers.keys():
		if int(s.offers[id].expires) <= minute: s.offers.erase(id)
	if int(s.revision) >= LIMIT or (s.offers.size() >= MAX_PENDING and not s.offers.has(key)): return false
	s.revision = int(s.revision) + 1
	s.offers[key] = {"id": s.revision, "player": target, "wage": terms.wage, "start": terms.start, "end": terms.end, "days": terms.days, "expires": minute + OFFER_MINUTES}
	return true

static func fill_slot(s: Dictionary, c: Dictionary) -> void:
	s.contract = c
	s.vacancy = false
	s.offers.clear()
	s.applicants.clear()
	s.erase("resident_applicants")
	s.erase("resident_offer")

static func int_arg(value: String, lo: int, hi: int = LIMIT) -> bool:
	return value.length() <= 16 and value.is_valid_int() and str(int(value)) == value and int(value) >= lo and int(value) <= hi

static func handles(op: String) -> bool:
	return op in ["resign", "hire_npc", "fire", "staff_schedule", "offer", "accept", "reject", "vacancy", "apply", "accept_applicant", "reject_applicant","offer_resident","reject_resident"]

static func end_contract(state: Dictionary, minute: int) -> void:
	if not state.has("former"): state.former = []
	var former: Dictionary = state.contract
	former.ended = maxi(minute, int(former.hired))
	state.former.push_front(former)
	if state.former.size() > MAX_FORMER: state.former.resize(MAX_FORMER)
	if former.kind == "npc":
		if not state.has("npc_xp"): state.npc_xp = {}
		state.npc_xp[str(int(former.id))] = int(former.xp)
	state.contract = {}

static func apply(p: Dictionary, company: Dictionary, parts: PackedStringArray, minute: int, world: Dictionary) -> String:
	if parts.size() < 2 or parts[0] != "business3" or not handles(parts[1]) or not number(minute, 0, LIMIT - OFFER_MINUTES): return "Неизвестная команда персонала"
	var id := player_id(p)
	if id < 1 or not is_same(Commercial.person(world, id), p): return "Игрок недоступен"
	var op := parts[1]
	if op in ["accept", "reject", "apply", "resign"]:
		if parts.size() != (3 if op in ["apply","resign"] else 4) or not int_arg(parts[2], 1): return "Некорректное предложение"
		var owner := Commercial.person(world, int(parts[2]))
		if owner.is_empty() or player_id(owner) == id: return "Работодатель недоступен"
		var their := state_for(company_for(owner))
		if not valid(their): return "Трудоустройство недоступно"
		var key := str(id)
		if op == "resign":
			if their.contract.get("kind") != "player" or int(their.contract.get("id",0)) != id: return "Договор не найден"
			end_contract(their,minute)
			return "Вы завершили трудовой договор"
		if op == "apply":
			if not their.vacancy or not their.contract.is_empty() or not available(owner, world, minute): return "Вакансия закрыта"
			if busy(world, "player", id): return "У вас уже есть действующий договор"
			if their.applicants.has(key): return "Ваш отклик уже принят к рассмотрению"
			if their.applicants.size() >= MAX_PENDING: return "Приём откликов временно приостановлен"
			their.applicants[key] = {"id": id, "name": player_name(p), "minute": minute}
			return "Отклик отправлен"
		if not int_arg(parts[3], 1): return "Некорректное предложение"
		var offer: Dictionary = their.offers.get(key, {})
		if int(offer.get("id", -1)) != int(parts[3]) or int(offer.get("expires", 0)) <= minute: return "Предложение устарело"
		if op == "reject":
			their.offers.erase(key)
			return "Предложение отклонено"
		if not their.contract.is_empty() or not available(owner, world, minute): return "Рабочее место больше не доступно"
		if busy(world, "player", id): return "У вас уже есть действующий договор"
		fill_slot(their, contract("player", id, player_name(p), offer, minute))
		return "Трудовой договор принят"
	if not is_same(company, company_for(p)): return "Управлять персоналом может только владелец"
	var s := state_for(company)
	if not valid(s): return "Предприятие недоступно"
	if op == "fire":
		if parts.size() != 2 or s.contract.is_empty(): return "Нет действующего договора"
		end_contract(s,minute)
		return "Договор завершён"
	if not available(p, world, minute): return "Предприятие закрыто или нет права на помещение"
	match op:
		"hire_npc":
			if parts.size() != 3 or not int_arg(parts[2], 1, PROFILES.size()): return "Кандидат не найден"
			var candidate_id := int(parts[2])
			if not s.contract.is_empty(): return "Сначала завершите действующий договор"
			free_displaced_npc(world,candidate_id,minute)
			if busy(world, "npc", candidate_id): return "Кандидат уже трудоустроен"
			var profile := candidate(candidate_id)
			var hired := contract("npc", candidate_id, profile.name, profile, minute)
			hired.xp = prior_xp(world, candidate_id)
			fill_slot(s, hired)
			return "%s принят на работу" % profile.name
		"staff_schedule":
			if parts.size() != 5 or not int_arg(parts[2], 0, 1410) or not int_arg(parts[3], 30, 1440) or not int_arg(parts[4], 1, 127): return "Проверьте график смены"
			if s.contract.get("kind") != "npc": return "Для игрока нужен новый договор с его согласием"
			var start := int(parts[2])
			var finish := int(parts[3])
			var days := int(parts[4])
			if not valid_schedule(start, finish, days): return "Смена должна длиться не менее 30 игровых минут"
			s.contract.start = start
			s.contract.end = finish
			s.contract.days = days
			return "График сотрудника обновлён"
		"offer":
			if parts.size() != 4 and parts.size() != 7: return "Проверьте условия предложения"
			if not int_arg(parts[2], 1) or not int_arg(parts[3], MIN_WAGE, MAX_WAGE): return "Проверьте сотрудника и сумму зарплаты"
			if not s.contract.is_empty(): return "Рабочее место занято"
			var target := int(parts[2])
			if target == id or Commercial.person(world, target).is_empty() or busy(world, "player", target): return "Игрок недоступен"
			var terms := default_terms(int(parts[3]))
			if parts.size() == 7:
				if not int_arg(parts[4], 0, 1410) or not int_arg(parts[5], 30, 1440) or not int_arg(parts[6], 1, 127) or not valid_schedule(int(parts[4]), int(parts[5]), int(parts[6])): return "Проверьте график смены"
				terms.start = int(parts[4])
				terms.end = int(parts[5])
				terms.days = int(parts[6])
			if not make_offer(s, target, terms, minute): return "Список предложений заполнен"
			return "Предложение отправлено"
		"vacancy":
			if parts.size() != 3 or parts[2] not in ["0", "1"]: return "Проверьте параметры вакансии"
			if not s.contract.is_empty() and parts[2] == "1": return "Рабочее место занято"
			s.vacancy = parts[2] == "1"
			if not s.vacancy:
				s.applicants.clear()
				s.erase("resident_applicants")
				s.erase("resident_offer")
			return "Вакансия опубликована" if s.vacancy else "Вакансия снята"
		"offer_resident","reject_resident":
			if parts.size() != 4 or not int_arg(parts[2],1000,1199) or not int_arg(parts[3],0): return "Отклик не найден"
			var pending: Dictionary = s.get("resident_applicants",{})
			var entry: Dictionary = pending.get(parts[2],{})
			var target := int(parts[2])
			if int(entry.get("minute",-1)) != int(parts[3]) or minute - int(entry.get("minute",-1)) >= 1440 or not s.vacancy or not s.contract.is_empty(): return "Отклик устарел"
			var resident := city_resident(world,target)
			if not city_eligible(world,resident,target): return "Кандидат уже недоступен"
			if op == "reject_resident":
				pending.erase(parts[2])
				resident.cafe_job_retry = minute+1440
				return "Отклик жителя отклонён"
			if not s.get("resident_offer",{}).is_empty(): return "Дождитесь ответа на предыдущее предложение"
			var terms := city_terms(company)
			if terms.is_empty(): return "Нет подходящей смены"
			terms.merge({"candidate":target,"minute":minute})
			s.resident_offer = terms
			pending.erase(parts[2])
			return "Предложение отправлено жителю"

		"accept_applicant", "reject_applicant":
			if parts.size() != 3 or not int_arg(parts[2], 1): return "Отклик не найден"
			var key := parts[2]
			if not s.applicants.has(key): return "Отклик не найден"
			var target := int(key)
			if op == "accept_applicant":
				if not s.vacancy or not s.contract.is_empty() or busy(world, "player", target): return "Кандидат или вакансия недоступны"
				if not make_offer(s, target, default_terms(), minute): return "Список предложений заполнен"
			s.applicants.erase(key)
			return "Условия отправлены на подтверждение" if op == "accept_applicant" else "Отклик отклонён"
	return "Неизвестная команда персонала"

static func view(world: Dictionary, target: int, minute: int) -> Dictionary:
	var result := {"offers": [], "vacancies": [], "busy_npcs": [], "players": [], "employment": []}
	for owner in world.get("players", {}).values():
		if not owner is Dictionary: continue
		var id := player_id(owner)
		if id < 1: continue
		var name := player_name(owner)
		var c := state_for(company_for(owner))
		var active: Dictionary = c.get("contract", {})
		if active.get("kind") == "npc" and Commercial.operator(world.estate,Commercial.COFFEE,id,minute): result.busy_npcs.append(int(active.id))
		if id == target: continue
		if result.players.size() < 64: result.players.append({"id": id, "name": name})
		if active.get("kind") == "player" and int(active.id) == target and result.employment.size() < 4:
			result.employment.append({"employer": id, "name": name, "contract": active.duplicate(true), "available": available(owner, world, minute)})
		if not active.is_empty() or not available(owner, world, minute): continue
		var offers: Dictionary = c.get("offers", {})
		var offer: Dictionary = offers.get(str(target), {})
		if int(offer.get("expires", 0)) > minute and result.offers.size() < 12:
			var projected := offer.duplicate()
			projected.merge({"employer": id, "name": name})
			result.offers.append(projected)
		if c.get("vacancy", false) and result.vacancies.size() < 12:
			var vacancy := default_terms()
			var applicants: Dictionary = c.get("applicants", {})
			vacancy.merge({"employer": id, "name": name, "applied": applicants.has(str(target))})
			result.vacancies.append(vacancy)
	return result

static func city_resident(world: Dictionary, staffing_id: int) -> Dictionary:
	if staffing_id < 1000 or staffing_id > 1199: return {}
	return world.get("npc_047",{}).get("agents",{}).get(str(staffing_id-1000),{})

static func city_eligible(world: Dictionary, resident: Dictionary, staffing_id: int) -> bool:
	return not resident.is_empty() and resident.get("work","") == "" and resident.get("task") != "household" and not busy(world,"resident",staffing_id)

static func city_terms(company: Dictionary) -> Dictionary:
	var terms := default_terms()
	terms.start = maxi(terms.start,int(company.get("opening",480)))
	terms.end = mini(terms.end,int(company.get("closing",1080)))
	terms.days &= int(company.get("days",127))
	return terms if valid_schedule(terms.start,terms.end,terms.days) else {}

static func city_score(resident: Dictionary, terms: Dictionary) -> int:
	var distance: float = preload("res://city.gd").PLACES[resident.home][1].distance_to(Vector2(-6,-0.5))
	return int(terms.wage)/3 + int(resident.skills.get("craft",0))/2 + int(resident.traits.get("social",0))/3 - int(distance/3.0) - int(resident.get("schedule",{}).get("wake",0) > terms.start)*20 + int(resident.get("interest","") == "food")*9

static func resident_contract(world: Dictionary, resident_id: int, minute: int) -> Dictionary:
	for player in world.get("players",{}).values():
		var c := state_for(company_for(player)).get("contract",{}) as Dictionary
		if c.get("kind") == "resident" and int(c.id) == resident_id+1000 and available(player,world,minute):
			return {"owner":player,"contract":c}
	return {}

static func advance_resident_recruitment(world: Dictionary, minute: int) -> bool:
	var changed := false
	for player in world.get("players",{}).values():
		if not available(player,world,minute): continue
		var company := company_for(player)
		var state := state_for(company)
		if state.is_empty() or not state.vacancy or not state.contract.is_empty(): continue
		var offer: Dictionary = state.get("resident_offer",{})
		if not offer.is_empty() and minute >= int(offer.minute)+15:
			var target := int(offer.candidate)
			var applicant := city_resident(world,target)
			if city_eligible(world,applicant,target) and minute < int(offer.minute)+OFFER_MINUTES and city_score(applicant,offer) >= 60:
				var hire := contract("resident",target,"%s %s" % [applicant.name,applicant.surname],offer,minute)
				hire.xp = clampi(int(applicant.get("cafe_xp",0)),0,1000)
				hire.resident_skill = [int(applicant.skills.craft),int(applicant.skills.service),int(applicant.skills.craft),int(applicant.traits.social),int(applicant.traits.responsible),int(applicant.traits.curious)]
				fill_slot(state,hire)
				changed = true
				continue
			state.erase("resident_offer")
			changed = true
		var terms := city_terms(company)
		if terms.is_empty(): continue
		var pending: Dictionary = state.get("resident_applicants",{})
		var selected := -1
		var best := 60
		for key in pending.keys():
			var waiting := city_resident(world,int(key))
			var expired := minute-int(pending[key].minute) >= 1440
			if not city_eligible(world,waiting,int(key)) or expired:
				if expired and not waiting.is_empty(): waiting.cafe_job_retry = maxi(int(waiting.get("cafe_job_retry",0)),minute+1440)
				pending.erase(key)
				changed = true
		if pending.size() >= 4: continue
		for key in world.get("npc_047",{}).get("agents",{}):
			var id := int(key)+1000
			var resident := city_resident(world,id)
			if not city_eligible(world,resident,id) or pending.has(str(id)) or id == int(offer.get("candidate",-1)) or minute < int(resident.get("cafe_job_retry",0)): continue
			if minute < int(resident.get("since_unemployed",0))+15: continue
			var score := city_score(resident,terms)
			if score > best:
				best = score
				selected = id
		if selected < 0: continue
		pending[str(selected)] = {"minute":minute}
		state.resident_applicants = pending
		changed = true
	return changed

static func resident_applications(world: Dictionary, company: Dictionary) -> Array:
	var result: Array = []
	var state := state_for(company)
	var terms := city_terms(company)
	if terms.is_empty(): return result
	for key in state.get("resident_applicants",{}):
		var citizen := city_resident(world,int(key))
		if citizen.is_empty(): continue
		result.append({"id":int(key),"minute":int(state.resident_applicants[key].minute),"name":"%s %s"%[citizen.name,citizen.surname],
			"craft":int(citizen.skills.get("craft",0)),"service":int(citizen.skills.get("service",0)),"wage":terms.wage,"start":terms.start,"end":terms.end,"days":terms.days})
	return result

static func resident_present(world: Dictionary, owner_id: int, contract: Dictionary) -> bool:
	var a := city_resident(world,int(contract.get("id",0)))
	return not a.is_empty() and int(a.get("employment_owner",0)) == owner_id and a.get("phase") == "active" and a.get("task") == "work" and a.get("place") == "cafe"

## City employment must let an outstanding café decision play out rather than
## placing an applicant into a competing regular assignment in the same sweep.
static func resident_pending(world: Dictionary, resident_id: int, minute: int) -> bool:
	var candidate_id := resident_id + 1000
	for player in world.get("players",{}).values():
		if not available(player,world,minute): continue
		var state := state_for(company_for(player))
		if not state.get("vacancy", false) or not state.get("contract",{}).is_empty(): continue
		var offer: Dictionary = state.get("resident_offer",{})
		if int(offer.get("candidate",0)) == candidate_id and minute-int(offer.get("minute",0)) < OFFER_MINUTES: return true
		var entry: Dictionary = state.get("resident_applicants",{}).get(str(candidate_id),{})
		if not entry.is_empty() and minute-int(entry.minute) < 1440: return true
	return false
