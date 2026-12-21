extends RefCounted
## Authoritative, sparse graph. No relation is created from merely sharing a workplace.
const R = preload("res://residents.gd")
const City = preload("res://city.gd")
const Workforce = preload("res://workforce_0463.gd")
const NpcLife = preload("res://npc_life_047.gd")
const RelCap := 12
const MemoryCap := 12
const EventCap := 8
const Cadence := 20
const MAX_MINUTE := 9007199254740000
const MEMORY_KINDS := ["meet","hello","talk","conflict","hire","dismiss","work","purchase","business"]
const BUSINESS_OUTCOMES := ["served","closed","stockout","no_staff","wait"]
const CITY_TYPES := ["demand","attendance","vacancy","weekend","business_open","business_close","meeting"]

static func store_for(state: Dictionary) -> Dictionary:
	if not state.has("social"):
		state.social = {"people":{},"events":[],"last":-1,"previous":{}}
	return state.social

static func person_for(store: Dictionary, id: int) -> Dictionary:
	var key := str(id)
	if not store.people.has(key):
		store.people[key] = {"edges":{},"memory":[],"archive":{},"business":{},"reputation":50,"paid_day":-1,"job":"","employer":0}
	return store.people[key]

static func whole(x, low: int, high: int) -> bool:
	return (x is int or x is float) and is_finite(x) and x >= low and x <= high and x == int(x)

static func valid_id(s: Variant, prefix := "") -> bool:
	if not s is String or s.length() > 18 or not s.begins_with(prefix): return false
	var code: String = s.trim_prefix(prefix) if not prefix.is_empty() else s
	if not code.is_valid_int(): return false
	var id := int(code)
	return str(id) == code and id >= (1 if prefix == "p" else 0) and id <= (MAX_MINUTE if prefix == "p" else 199)

static func valid(state: Dictionary) -> bool:
	if not state.has("social"): return true
	var store = state.social
	if not store is Dictionary or not whole(store.get("last"),-1,MAX_MINUTE): return false
	if not store.get("people") is Dictionary or store.people.size() > 200 or not store.get("events") is Array or store.events.size() > EventCap: return false
	if not store.get("previous") is Dictionary or store.previous.size() > 3: return false
	for key in store.previous:
		if key not in ["open","vacancy","known"] or not store.previous[key] is bool: return false
	for id in store.people:
		if not valid_id(id) or not state.get("agents",{}).has(id): return false
		var p = store.people[id]
		if not p is Dictionary or not whole(p.get("reputation"),0,100) or not whole(p.get("paid_day"),-1,MAX_MINUTE) or not whole(p.get("employer",0),0,MAX_MINUTE): return false
		if not p.get("job") is String or p.job.length() > 80 or not p.get("edges") is Dictionary or p.edges.size() > RelCap: return false
		if not p.get("memory") is Array or p.memory.size() > MemoryCap or not p.get("archive") is Dictionary or p.archive.size() > MEMORY_KINDS.size(): return false
		if not p.get("business") is Dictionary or p.business.size() > RelCap: return false
		for key in p.edges:
			if not valid_id(key,"p") and not valid_id(key,"n"): return false
			if key.begins_with("n") and (key == "n" + id or not state.get("agents",{}).has(key.substr(1))): return false
			var r = p.edges[key]
			if not r is Dictionary or r.size() != 6 or not whole(r.get("last"),0,MAX_MINUTE) or not whole(r.get("count"),1,MAX_MINUTE): return false
			for field in ["familiarity","trust","respect"]:
				if not whole(r.get(field),0,100): return false
			if not whole(r.get("sympathy"),-100,100): return false
		for e in p.memory:
			if not e is Dictionary or e.size() != 4 or e.get("kind") not in MEMORY_KINDS or not whole(e.get("minute"),0,MAX_MINUTE): return false
			if not valid_id(e.get("other"),"p") and not valid_id(e.get("other"),"n") and e.get("other") != "city": return false
			if not e.get("result") is String or e.result.length() > 80: return false
		for kind in p.archive:
			if kind not in MEMORY_KINDS or not whole(p.archive[kind],1,MAX_MINUTE): return false
		for owner in p.business:
			if not valid_id("p" + str(owner),"p"): return false
			var b = p.business[owner]
			if not b is Dictionary or b.size() != 3 or b.get("result") not in BUSINESS_OUTCOMES or not whole(b.get("score"),-100,100) or not whole(b.get("last"),0,MAX_MINUTE): return false
	for e in store.events:
		if not e is Dictionary or e.size() != 5 or e.get("kind") not in CITY_TYPES or not City.PLACES.has(e.get("place")): return false
		if not e.get("title") is String or e.title.length() > 100 or not whole(e.get("start"),0,MAX_MINUTE) or not whole(e.get("until"),int(e.start)+1,MAX_MINUTE): return false
	return true

static func remember(person: Dictionary, kind: String, other: String, minute: int, result: String) -> void:
	var events: Array = person.memory
	var row := {"kind":kind,"other":other,"minute":minute,"result":result}
	if not events.is_empty() and events.back() == row: return
	events.push_back(row)
	if events.size() > MemoryCap:
		var old: Dictionary = events.pop_front()
		person.archive[old.kind] = mini(MAX_MINUTE, int(person.archive.get(old.kind,0)) + 1)

static func evict(table: Dictionary, key: String, cap: int) -> void:
	if table.has(key) or table.size() < cap: return
	var oldest := ""
	var age := MAX_MINUTE
	for candidate in table:
		var last := int(table[candidate].get("last",0))
		if oldest.is_empty() or last < age:
			oldest = str(candidate)
			age = last
	table.erase(oldest)

static func relate(person: Dictionary, key: String, kind: String, minute: int, kind_trait := 50) -> bool:
	var edges: Dictionary = person.edges
	var last: Dictionary = edges.get(key, {})
	if not last.is_empty() and minute - int(last.last) < (20 if key.begins_with("p") else 75): return false
	if kind == "meet" and not last.is_empty(): return false
	evict(edges,key,RelCap)
	var initial := last.is_empty()
	var row := last if not initial else {"familiarity":0,"sympathy":0,"trust":20,"respect":40,"last":minute,"count":0}
	var converse := kind == "talk"
	var conflict := kind == "conflict"
	row.familiarity = clampi(int(row.familiarity) + (12 if initial else (8 if converse else 3)),0,100)
	row.sympathy = clampi(int(row.sympathy) + (-12 if conflict else (3 + kind_trait / 25 if converse else 2)), -100, 100)
	row.trust = clampi(int(row.trust) + (-11 if conflict else (4 if converse else 1)),0,100)
	row.respect = clampi(int(row.respect) + (-8 if conflict else (2 if converse else 1)),0,100)
	row.last = minute
	row.count = mini(MAX_MINUTE,int(row.count)+1)
	edges[key] = row
	if initial: remember(person,"meet",key,minute,"Знакомство")
	if kind != "meet":
		remember(person,kind,key,minute,"Разговор" if converse else ("Разногласие" if conflict else "Приветствие"))
	person.reputation = clampi(int(person.reputation)+(-2 if conflict else (1 if converse or initial else 0)),0,100)
	return true

static func record_business(world: Dictionary, buyer_id: int, owner_id: int, minute: int, result: String, quality := 50, wait := 0) -> bool:
	var state: Dictionary = world.get("npc_047",{})
	if not state.get("agents",{}).has(str(buyer_id)) or owner_id < 1 or result not in BUSINESS_OUTCOMES or minute < 0: return false
	var person := person_for(store_for(state), buyer_id)
	var peer := str(owner_id)
	var previous: Dictionary = person.business.get(peer,{})
	# Repeated snapshots of the same encounter don't generate repeated memories.
	if not previous.is_empty() and minute - int(previous.last) < 30 and previous.result == result: return false
	evict(person.business,peer,RelCap)
	var effect := -8
	if result == "served":
		effect = clampi((quality - 30) / 5 - wait / 5,-8,14)
	elif result == "wait": effect = -4
	person.business[peer] = {"result":result,"score":clampi(int(previous.get("score",0)) + effect,-100,100),"last":minute}
	remember(person,"business","p" + peer,minute,result)
	if result == "served": remember(person,"purchase","p" + peer,minute,"Заказ оплачен")
	return true

## Called only from the host's logical activity completion. Bank and business
## transactions record separately and never credit an NPC through this callback.
static func record_life(world: Dictionary, kind: String, agent: Dictionary, minute: int, amount := 0) -> bool:
	var state: Dictionary = world.get("npc_047",{})
	var id := int(agent.get("id",-1))
	if minute < 0 or not state.get("agents",{}).has(str(id)) or kind not in ["wage","purchase","order_failed","hire","dismiss"]: return false
	if kind in ["wage","purchase"] and amount <= 0: return false
	var person := person_for(store_for(state),id)
	match kind:
		"wage":
			var day := int(agent.get("paid_day",-1))
			if day <= int(person.paid_day): return false
			person.paid_day = day
			person.reputation = mini(100,int(person.reputation)+1)
			person.job = str(agent.get("job","")).left(80)
			person.employer = maxi(0,int(agent.get("employment_owner",0)))
			var peer := "p%d" % int(person.employer) if int(person.employer) > 0 else "city"
			remember(person,"work",peer,minute,"Смена завершена · %d ₽" % amount)
		"purchase":
			remember(person,"purchase","city",minute,"Покупка · %d ₽" % amount)
		"order_failed":
			remember(person,"business","city",minute,"Визит без покупки")
		"hire":
			person.job = str(agent.get("job","")).left(80)
			person.employer = maxi(0,amount)
			remember(person,"hire","p%d" % amount if amount > 0 else "city",minute,"Получил работу")
		"dismiss":
			remember(person,"dismiss","p%d" % amount if amount > 0 else "city",minute,"Договор прекращён")
			person.employer = 0
			person.job = ""
	return true

static func cafe_modifier(world: Dictionary, buyer_id: int, owner_id: int) -> int:
	var people: Dictionary = world.get("npc_047",{}).get("social",{}).get("people",{})
	var visit: Dictionary = people.get(str(buyer_id),{}).get("business",{}).get(str(owner_id),{})
	return clampi(int(visit.get("score",0))/4,-15,15)

static func social_need(agent: Dictionary, points: int) -> void:
	var needs: Dictionary = agent.get("needs",{})
	if needs.has("social"): needs.social = maxi(0,int(needs.social)-points)

static func express_social_result(agent: Dictionary, kind: String) -> void:
	if agent.get("needs",{}).size() >= NpcLife.NEEDS.size() and agent.get("traits",{}).has("resilient"):
		NpcLife.emotion_event(agent,"greet" if kind in ["meet","hello"] else kind)

static func private_edge(store: Dictionary, npc_id: int, player_id: int) -> Dictionary:
	return store.get("people",{}).get(str(npc_id),{}).get("edges",{}).get("p%d" % player_id,{})

static func interact(world: Dictionary, player: Dictionary, npc_id: int, op: String, minute: int, nearby: bool) -> String:
	var state: Dictionary = world.get("npc_047",{})
	var agent: Dictionary = state.get("agents",{}).get(str(npc_id),{})
	if agent.is_empty() or op not in ["meet","hello","talk","info"]: return "Действие недоступно"
	if not nearby: return "Подойдите к жителю ближе"
	if int(player.get("id",0)) <= 0: return "Нет персонажа"
	var id := str(npc_id)
	if str(player.get("household",{}).get("id","")) == id: return "Откройте раздел «Семья»"
	for old in player.get("lineage",[]):
		if str(old.get("id","")) == id: return "В памяти семьи"
	if op == "info": return "%s · %s. %s." % [str(agent.get("name",R.citizen(npc_id)[0])),str(agent.get("job",R.citizen(npc_id)[5])),activity(agent)]
	var saved := store_for(state)
	var person := person_for(saved,npc_id)
	var key := "p%d" % int(player.id)
	var friends: Dictionary = player.get("friends",{})
	if op != "meet" and not person.edges.has(key) and not friends.has(id): return "Сначала познакомьтесь"
	if op == "meet" and (person.edges.has(key) or friends.has(id)): return "Вы уже знакомы"
	if not relate(person,key,op,minute,int(agent.get("traits",{}).get("kind",50))): return "Поговорите чуть позже"
	if not friends.has(id):
		friends[id] = {"bond":10,"love":0,"memory":[[minute,"meet","Познакомились в городе"]],"times":{"meet":minute}}
		player.friends = friends
	social_need(agent, 22 if op == "talk" else 8)
	express_social_result(agent,op)
	match op:
		"meet": return "Приятно познакомиться!"
		"hello": return "Привет!"
		_:
			var topic := str(agent.get("interest",R.citizen(npc_id)[4]))
			var liked := str(R.TOPICS.get(topic,topic))
			return "Хорошо, что встретились! Мой интерес — %s." % liked

static func relationship(edge: Dictionary, peer: Dictionary = {}, agent: Dictionary = {}) -> String:
	if edge.is_empty(): return "Незнакомец"
	if int(edge.get("sympathy",0)) <= -25: return "Неприятель"
	if int(edge.get("familiarity",0)) >= 75 and int(edge.get("trust",0)) >= 45: return "Близкий друг"
	if int(edge.get("familiarity",0)) >= 42 and int(edge.get("sympathy",0)) >= 12: return "Друг"
	if not str(peer.get("work","")).is_empty() and peer.get("work") == agent.get("work"): return "Коллега"
	if not str(peer.get("home","")).is_empty() and peer.get("home") == agent.get("home"): return "Сосед"
	return "Знакомый"

static func npc_relationship(world: Dictionary, id: int, peer_id: int) -> String:
	var state: Dictionary = world.get("npc_047",{})
	var agents: Dictionary = state.get("agents",{})
	if not agents.has(str(id)) or not agents.has(str(peer_id)) or id == peer_id: return "Незнакомец"
	var graph: Dictionary = state.get("social",{}).get("people",{})
	var edge: Dictionary = graph.get(str(id),{}).get("edges",{}).get("n%d" % peer_id,{})
	return relationship(edge,agents[str(peer_id)],agents[str(id)])

static func activity(agent: Dictionary) -> String:
	if agent.get("phase") == "travel": return "В пути"
	if str(agent.get("task","")) in ["sleep","hygiene","meal_home","rest_home","household"]: return "Недоступен"
	return {"work":"На работе","social":"Общается","leisure":"Гуляет","rest":"Отдыхает","order":"Ожидает заказ","eat_cafe":"Отдыхает в кафе","shop":"За покупками","food":"За покупками","water":"В поисках воды"}.get(agent.get("task",""),"В городе")

static func player_view(world: Dictionary, player: Dictionary) -> Dictionary:
	var state: Dictionary = world.get("npc_047",{})
	var social: Dictionary = state.get("social",{})
	var saved: Dictionary = player.get("friends",{})
	var contacts: Array = []
	for id in state.get("agents",{}):
		var npc_id := int(id)
		if npc_id < 0 or npc_id >= R.COUNT: continue
		var edge := private_edge(social,npc_id,int(player.get("id",0)))
		var old: Dictionary = saved.get(id,{})
		if edge.is_empty() and old.is_empty(): continue
		var agent: Dictionary = state.agents[id]
		var times: Dictionary = old.get("times",{})
		var last := int(edge.get("last",-1))
		for m in times.values():
			if m is int or m is float: last = maxi(last,int(m))
		var familiar := maxi(int(edge.get("familiarity",0)),int(old.get("bond",0)))
		var label := relationship(edge) if not edge.is_empty() else ("Неприятель" if old.get("offended",false) else ("Друг" if familiar >= 35 else "Знакомый"))
		if familiar >= 35 and label in ["Знакомый","Сосед","Коллега"]: label = "Друг"
		contacts.push_back({"id":npc_id,"name":agent.get("name",R.citizen(npc_id)[0]),"job":agent.get("job",R.citizen(npc_id)[5]),
			"look":agent.get("look",R.look(npc_id)),"style":agent.get("style",R.style(npc_id)),"age":agent.get("age",R.age(npc_id)),
			"relationship":label,"familiarity":clampi(familiar,0,100),"last":last})
	contacts.sort_custom(func(a: Dictionary,b: Dictionary): return a.last > b.last if a.last != b.last else a.id < b.id)
	return {"contacts":contacts}

static func add_event(store: Dictionary, kind: String, title: String, place: String, minute: int, duration: int) -> bool:
	for e in store.events:
		if e.kind == kind and e.place == place and minute < int(e.until): return false
	if store.events.size() >= EventCap: store.events.pop_front()
	store.events.push_back({"kind":kind,"title":title,"place":place,"start":minute,"until":minute + duration})
	return true

static func city_view(world: Dictionary, minute: int) -> Array:
	var saved: Dictionary = world.get("npc_047",{}).get("social",{})
	return saved.get("events",[]).filter(func(e: Dictionary): return int(e.until) > minute).duplicate(true)

static func tick(world: Dictionary, minute: int) -> bool:
	var state: Dictionary = world.get("npc_047",{})
	var agents: Dictionary = state.get("agents",{})
	if agents.is_empty() or minute < 0: return false
	var saved := store_for(state)
	if int(saved.last) >= 0 and minute - int(saved.last) < Cadence: return false
	saved.last = minute
	var old_events: Array = saved.events
	saved.events = old_events.filter(func(e: Dictionary): return int(e.until) > minute)
	var groups := {}
	var cafe_count := 0
	var reserved_social := {}
	var eligible_ends := 0
	for id in agents:
		var npc: Dictionary = agents[id]
		if npc.get("excluded",false) or npc.get("task") == "household" or npc.get("phase") != "active": continue
		if int(npc.get("until",minute+1)) <= minute: continue
		if npc.get("place") == "cafe" and npc.get("task") in ["order","eat_cafe"]: cafe_count += 1
		# Residents may converse only when actually together and on break, leisure or work.
		var place := str(npc.get("place",""))
		if not City.PLACES.has(place) or place in ["home","yard"] or npc.get("task") not in ["social","leisure","rest","work"]: continue
		var slot := int(npc.get("point_slot",-1))
		if npc.task == "social" and slot in range(6,12):
			var pad := "%s/%d" % [place,(slot-6)/2]
			if not reserved_social.has(pad): reserved_social[pad] = []
			reserved_social[pad].append(int(id))
		else:
			if not groups.has(place): groups[place] = []
			groups[place].append(int(id))
		eligible_ends += 1
	var local_meeting := ""
	var group_budget := 6
	var jobs_budget := 20
	var ids := agents.keys()
	# Inspect a rotating subset for actual wages/job changes, not every entity every frame.
	for j in range(mini(jobs_budget,ids.size())):
		var npc_id := int(ids[(int(minute/Cadence)*jobs_budget+j)%ids.size()])
		var npc: Dictionary = agents[str(npc_id)]
		var paid := int(npc.get("paid_day",-1))
		var previous: Dictionary = saved.people.get(str(npc_id),{})
		if paid < 0 and previous.is_empty(): continue
		var person := person_for(saved,npc_id)
		var job := str(npc.get("job","")).left(80)
		var employer := maxi(0,int(npc.get("employment_owner",0)))
		if not str(person.job).is_empty() and (person.job != job or int(person.employer) != employer):
			var previous_peer := "p%d" % int(person.employer) if int(person.employer) > 0 else "city"
			remember(person,"dismiss",previous_peer,minute,"Закончилась прежняя работа")
			if not job.is_empty(): remember(person,"hire","p%d" % employer if employer > 0 else "city",minute,"Новая работа")
		person.job = job
		person.employer = employer
		if paid > int(person.paid_day):
			person.paid_day = paid
			person.reputation = mini(100,int(person.reputation)+1)
			remember(person,"work","p%d" % employer if employer > 0 else "city",minute,"Завершил рабочую смену")
	var routes: Array = groups.keys()
	for pad in reserved_social:
		if reserved_social[pad].size() == 2:
			routes.append(pad)
			groups[pad] = reserved_social[pad]
	for k in range(mini(group_budget,routes.size())):
		var place: String = routes[(int(minute/Cadence)+k)%routes.size()]
		var group: Array = groups[place]
		if group.size() < 2: continue
		var offset := (int(minute/Cadence)+k)%group.size()
		var a := int(group[offset])
		var b := int(group[(offset+1)%group.size()])
		var first: Dictionary = agents[str(a)]
		var second: Dictionary = agents[str(b)]
		if bool(first.get("is_inside",false)) != bool(second.get("is_inside",false)): continue
		var first_traits: Dictionary = first.get("traits",{})
		var second_traits: Dictionary = second.get("traits",{})
		var sociable := int(first_traits.get("social",50))+int(second_traits.get("social",50))
		if sociable < 65 and first.task != "social" and second.task != "social": continue
		var pa := person_for(saved,a)
		var pb := person_for(saved,b)
		var ka := "n%d" % b
		var kb := "n%d" % a
		if minute - int(pa.edges.get(ka,{}).get("last",-1000)) < 75 or minute - int(pb.edges.get(kb,{}).get("last",-1000)) < 75: continue
		var kindness := int(first_traits.get("kind",50))+int(second_traits.get("kind",50))
		var conflict: bool = sociable < 80 and kindness < 52 and pa.edges.has(ka) and pb.edges.has(kb)
		var kind := "conflict" if conflict else ("talk" if sociable >= 100 else "hello")
		relate(pa,ka,kind,minute,int(first_traits.get("kind",50)))
		relate(pb,kb,kind,minute,int(second_traits.get("kind",50)))
		express_social_result(first,kind)
		express_social_result(second,kind)
		if not conflict:
			social_need(first,19 if kind == "talk" else 8)
			social_need(second,19 if kind == "talk" else 8)
		if kind == "talk" and not bool(first.get("is_inside",false)): local_meeting = place.get_slice("/",0)
	if cafe_count >= 3: add_event(saved,"demand","Несколько жителей пришли сделать заказ","cafe",minute,45)
	if cafe_count > 0: add_event(saved,"attendance","Жители посещают кафе «Липа»","cafe",minute,35)
	if not local_meeting.is_empty(): add_event(saved,"meeting","Жители встретились и разговаривают",local_meeting,minute,45)
	if int(minute / 1440) % 7 >= 5 and eligible_ends >= 2 and not local_meeting.is_empty():
		add_event(saved,"weekend","Жители проводят выходные в городе",local_meeting,minute,90)
	var businesses_open := false
	var vacancies := false
	for p in world.get("players",{}).values():
		var business: Dictionary = p.get("business_045",{})
		var c: Dictionary = business.get("company",{})
		if c.is_empty() or not Workforce.available(p,world,minute): continue
		var local := posmod(minute,1440)
		if local < int(c.get("opening",0)) or local >= int(c.get("closing",1440)) or (int(c.get("days",127)) & (1 << (int(minute/1440)%7))) == 0: continue
		businesses_open = true
		var staffing: Dictionary = c.get("staffing",{})
		if staffing.get("vacancy",false) and staffing.get("contract",{}).is_empty(): vacancies = true
	if saved.previous.get("known",false) and businesses_open != bool(saved.previous.get("open",false)):
		add_event(saved,"business_open" if businesses_open else "business_close","Кофейная точка открылась" if businesses_open else "Кофейная точка завершила работу","cafe",minute,60)
	if vacancies and not saved.previous.get("vacancy",false): add_event(saved,"vacancy","В кофейне появилась вакансия","cafe",minute,120)
	saved.previous = {"known":true,"open":businesses_open,"vacancy":vacancies}
	return true
