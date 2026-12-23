extends RefCounted
## Host-only resident progression. Presentation, commerce and social history do not
## own balances. Existing Residents ids remain the identity keys across migration.

const Residents = preload("res://residents.gd")
const City = preload("res://city.gd")
const Capacity = preload("res://npc_capacity_0471.gd")
const Fashion = preload("res://fashion.gd")
const VERSION := 1
const MAX_AGENTS := 200
const MAX_CASH := 1000000000
const MAX_MINUTE := 80000000500
const STEP := 5
const MAX_STEPS := 12
const NEEDS := ["hunger","thirst","energy","hygiene","social","rest","comfort","fun"]
const TRAITS := ["social","kind","responsible","diligent","ambitious","patient","thrifty","curious","resilient"]
const TASKS := ["sleep","hygiene","meal_home","rest_home","eat","order","eat_cafe","work","social","leisure","rest","household","wait"]
const DISCRETIONARY := ["rest","social","leisure"]
const RETRIES_MAX := 24
const HOME_TASKS := ["sleep","hygiene","meal_home","rest_home"]
const HOMES := ["yard","linden","birch","dawn"]
const SURNAMES := ["Орлов","Волков","Соколов","Кузнецов","Яковлев","Петров","Ковалёв","Смирнов","Морозов","Белов","Романов","Николаев","Лебедев","Рыбаков","Фёдоров","Васильев"]
const MOODS := ["Счастлив","Доволен","Спокоен","Устал","Раздражён","Расстроен","Напряжён","Воодушевлён"]
## Intention scores only, never a multiplier on wages, prices or rent.
const MOOD_INTENT := {
	"Счастлив":{"social":10,"leisure":5},
	"Доволен":{"social":5,"order":3},
	"Устал":{"sleep":13,"rest_home":11,"social":-7,"work":-8,"order":-5},
	"Раздражён":{"social":-10,"rest_home":7,"order":-10},
	"Расстроен":{"social":-9,"leisure":-5,"rest_home":11},
	"Напряжён":{"social":-8,"rest_home":7,"leisure":-4,"order":-7},
	"Воодушевлён":{"work":8,"leisure":8,"social":7,"order":4},
}
# Cohorts select a broad shift family; each resident gets stable start/end offsets.
const SHIFTS := [[480,930,31],[540,1020,31],[600,1080,62],[420,900,31],[570,1050,124],[510,990,62]]
const FIXED_FEMALE := [0,2,4,6]
const GENERATED_FEMALE := [0,2,4,6,8,10,12,14,16,18,20,22,24,26]

static func sample(id: int, channel: int) -> int:
	var n := (id + 41) * 3799 + (channel + 29) * 7753
	n = (n ^ (n >> 7)) * 12582917
	n = n ^ (n >> 11)
	return posmod(n,1009)

static func profile(id: int, world: Dictionary, minute: int, fresh_roster := false) -> Dictionary:
	# The stress runner may add synthetic profiles beyond the released population.
	var source_id := posmod(id,Residents.COUNT)
	var row: Array = Residents.citizen(source_id)
	var short_name := str(row[0]).get_slice(" ",0)
	var female := source_id in FIXED_FEMALE if source_id < 8 else (source_id - 8) % 28 in GENERATED_FEMALE
	var surname_index := source_id if source_id < 8 else (int((source_id - 8) / 28) + 4 + (source_id - 8) % 28) % SURNAMES.size()
	var surname: String = SURNAMES[surname_index] + ("а" if female else "")
	if id >= Residents.COUNT: surname += "-%d" % id
	var traits := {}
	for j in TRAITS.size(): traits[TRAITS[j]] = 20 + sample(id,j) % 71
	var needs := {}
	for j in NEEDS.size(): needs[NEEDS[j]] = 12 + sample(id,10+j) % 24
	var home: String = HOMES[sample(id,21) % HOMES.size()]
	var home_id := 80 + HOMES.find(home) * 12 + sample(id,22) % 12
	var shift: Array = SHIFTS[sample(id,23) % SHIFTS.size()]
	var offset := (sample(id,24) % 13 - 6) * 5
	var cash := 800 + sample(id,25) % 500
	var legacy: Array = world.get("boutique",[])
	if source_id == id and id < legacy.size() and legacy[id] is Array and not legacy[id].is_empty() and number(legacy[id][0],0,MAX_CASH):
		cash = int(legacy[id][0])
	var outfit := 0
	var fashion: Array = world.get("fashion",[])
	if source_id == id and id < fashion.size() and number(fashion[id],0,255): outfit = int(fashion[id])
	var style: Array = Fashion.dressed(Residents.style(source_id),outfit)
	# New towns vary the existing asset slots independently. A migrated town
	# does not change residents' faces or overwrite existing wardrobe data.
	if fresh_roster and id >= Residents.CAST.size():
		for part in range(1,7):
			style[part] = sample(id,79+part*3) % [2,3,4,4,3,3,4][part]
	var start := int(shift[0])+offset
	var finish := int(shift[1])+offset
	return {"id":id,"name":short_name,"surname":surname,"age":Residents.age(source_id),
		"look":Residents.look(source_id),"style":style,"personality":row[6],
		"job":row[5],"work":row[1],"home":home,"home_id":home_id,"cash":cash,"needs":needs,"traits":traits,
		"interest":row[4],"favorite":row[3],"skills":{"craft":24 + sample(id,30) % 51,"service":20 + sample(id,31) % 46},
		"schedule":{"start":start,"end":finish,"days":int(shift[2]),"wake":start-95-sample(id,32)%38,"bed":1240+sample(id,33)%85},
		"mood":"Спокоен","emotion":0,"task":"rest_home","phase":"active","place":home,"from":home,"target":home,
		"place_home_id":0,"from_home_id":0,"target_home_id":0,
		"start":minute,"eta":minute,"until":minute + STEP + sample(id,35)%10,"is_inside":true,"paid_day":-1,"worked_minutes":0,"work_day":-1,"break_until":0,"break_day":-1,"last_cafe":-180,"order_serial":0}

static func ensure(world: Dictionary, minute: int, count := Residents.COUNT, fresh_roster := false) -> bool:
	if world.has("npc_047"): return false
	var agents := {}
	for id in clampi(count,0,MAX_AGENTS):
		agents[str(id)] = profile(id,world,minute,fresh_roster)
	world.npc_047 = {"version":VERSION,"agents":agents,"minute":minute}
	return true

static func number(value, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= minimum and value <= maximum and value == int(value)

static func valid(state) -> bool:
	if not state is Dictionary or state.get("version") != VERSION or not number(state.get("minute"),0,MAX_MINUTE): return false
	if not state.get("agents") is Dictionary or state.agents.size() > MAX_AGENTS: return false
	for field in ["city_search_tick","recruitment_epoch"]:
		if state.has(field) and not number(state[field],-1,MAX_MINUTE): return false
	var staff = state.get("staff_wallets",{})
	if not staff is Dictionary or staff.size() > 4: return false
	for key in staff:
		if key not in ["1","2","3","4"] or not number(staff[key],0,9007199254740000): return false
	for key in state.agents:
		var a = state.agents[key]
		if not key is String or not a is Dictionary or not number(a.get("id"),0,MAX_AGENTS-1) or key != str(int(a.id)): return false
		for place in ["home","place","from","target","favorite"]:
			if not City.PLACES.has(a.get(place)): return false
		if not a.has("work") or (a.work != "" and not City.PLACES.has(a.work)): return false
		for name in ["name","surname","job","personality","interest"]:
			if not a.get(name) is String or a[name].is_empty() or a[name].length() > 80: return false
		for field in ["start","eta","until","worked_minutes","order_serial","home_id"]:
			if not number(a.get(field),0,MAX_MINUTE): return false
		if not number(a.get("age"),18,125) or not number(a.get("look"),0,2) or not number(a.get("cash"),0,MAX_CASH): return false
		if not number(a.get("paid_day"),-1,MAX_MINUTE) or not number(a.get("last_cafe"),-300,MAX_MINUTE): return false
		for field in ["cafe_attempt_day","work_day","break_day","break_until"]:
			if a.has(field) and not number(a[field],-1,MAX_MINUTE): return false
		if a.has("cafe_last_owner") and not number(a.cafe_last_owner,1,9007199254740000): return false
		if not a.get("style") is Array or a.style.size() != 8: return false
		for value in a.style:
			if not number(value,0,255): return false
		if a.get("phase") not in ["active","travel"] or a.get("task") not in TASKS or a.get("mood") not in MOODS or not a.get("is_inside") is bool: return false
		if a.has("order_id") and (not a.order_id is String or a.order_id.is_empty() or a.order_id.length() > 64): return false
		if a.has("order_owner") and not number(a.order_owner,0,9007199254740000): return false
		for field in ["point_slot","from_point_slot","place_point_slot"]:
			if a.has(field) and not number(a[field],-1,64): return false
		if a.has("cafe_retry") and not number(a.cafe_retry,0,MAX_MINUTE): return false
		if a.has("social_pair") and not a.social_pair is bool: return false
		var retries = a.get("activity_retries",{})
		if not retries is Dictionary or retries.size() > RETRIES_MAX: return false
		for goal in retries:
			if not goal is String or goal.length() > 80 or not City.PLACES.has(goal.get_slice("/",0)) or goal.get_slice("/",1) not in TASKS or not number(retries[goal],0,MAX_MINUTE): return false
		if a.has("emotion") and not number(a.emotion,-40,40): return false
		for anchor in ["place_home_id","from_home_id","target_home_id"]:
			if a.has(anchor) and not number(a[anchor],0,33): return false
		for group in [["needs",NEEDS],["traits",TRAITS],["skills",["craft","service"]]]:
			var values = a.get(group[0])
			if not values is Dictionary: return false
			for label in group[1]:
				if not number(values.get(label),0,100): return false
		var sched = a.get("schedule")
		if not sched is Dictionary or not number(sched.get("days"),1,127): return false
		for field in ["start","end","wake","bed"]:
			if not number(sched.get(field),0,1440): return false
		if sched.start >= sched.end: return false
	return true

static func protected_residents(world: Dictionary) -> Dictionary:
	var excluded := {}
	for person in world.get("players",{}).values():
		var partner: String = str(person.get("household",{}).get("id",""))
		if partner.is_valid_int(): excluded[partner] = true
		for record in person.get("lineage",[]):
			if record is Dictionary:
				var id := str(record.get("id",""))
				if id.is_valid_int(): excluded[id] = true
	return excluded

static func enough_for(a: Dictionary, cost: int) -> bool:
	return cost >= 0 and int(a.cash) >= cost

static func closed(context: Dictionary, place: String) -> bool:
	var places = context.get("closed",[])
	return places.has(place) if places is Array or places is Dictionary else false

static func private_shift(a: Dictionary, place: String) -> bool:
	return place == "cafe" and int(a.get("employment_owner",0)) > 0

static func work_closed(context: Dictionary, place: String, actor: Dictionary = {}) -> bool:
	if closed(context,place): return true
	if private_shift(actor,place): return false
	var workplaces = context.get("work_closed",[])
	return (workplaces is Array or workplaces is Dictionary) and workplaces.has(place)

static func duration(from: String, target: String, context: Dictionary, id := 0, from_room := 0, to_room := 0, from_slot := -1, to_slot := -1) -> int:
	if from == target and from_room == to_room and from_slot == to_slot: return 0
	var exact = context.get("route_capacity")
	if exact is Callable and exact.is_valid():
		return clampi(int(exact.call(from,target,id,from_room,to_room,from_slot,to_slot)),-1,240)
	var keyed_route = context.get("route_minutes_for")
	if keyed_route is Callable and keyed_route.is_valid():
		var result = keyed_route.call(from,target,id,from_room,to_room) if keyed_route.get_argument_count() >= 5 else keyed_route.call(from,target,id)
		return clampi(int(result),-1,240) if result is int or result is float else -1
	var route = context.get("route_minutes")
	if route is Callable and route.is_valid():
		var result = route.call(from,target)
		if result is int or result is float: return clampi(int(result),-1,240)
		return -1
	# Headless pure-domain fallback; gameplay host provides real traversable routes.
	return maxi(1,ceili(City.PLACES[from][1].distance_to(City.PLACES[target][1])/1.65))

static func reduce(a: Dictionary, key: String, amount: int) -> void:
	a.needs[key] = maxi(0,int(a.needs[key])-amount)

static func gain(a: Dictionary, key: String, amount: int) -> void:
	a.needs[key] = mini(100,int(a.needs[key])+amount)

static func mood(a: Dictionary) -> String:
	var n: Dictionary = a.needs
	var traits: Dictionary = a.traits
	var emotion := int(a.get("emotion",0))
	var pressure := (int(n.hunger)+int(n.thirst)+int(n.energy)+int(n.comfort)+int(n.rest))/5
	var resilient := int(traits.resilient)
	if n.energy >= 76: return "Устал"
	if emotion <= -21: return "Расстроен"
	if (int(n.hunger) >= 83 and int(n.thirst) >= 68) or (emotion < -7 and pressure > 49 + resilient/9):
		return "Раздражён"
	if pressure >= 55 + resilient/7 or (int(n.social) >= 84 and int(traits.social) >= 60) or emotion < -8:
		return "Напряжён"
	if emotion >= 19 and pressure < 57 + resilient/8: return "Воодушевлён"
	if pressure <= 22 and n.fun <= 45: return "Счастлив"
	if pressure <= 36 and emotion >= 0: return "Доволен"
	return "Спокоен"

static func mood_bias(a: Dictionary, task: String) -> int:
	var intent: Dictionary = MOOD_INTENT.get(a.get("mood","Спокоен"),{})
	return int(intent.get(task,0))

## Does not alter financial history or anyone's identity. Call after a real result.
static func emotion_event(a: Dictionary, kind: String, quality := 60) -> void:
	if a.is_empty() or not a.has("traits") or not a.has("needs"): return
	var delta := 0
	match kind:
		"greet": delta = 3 + int(a.traits.social)/25
		"talk": delta = 4 + int(a.traits.social)/20
		"conflict": delta = -10
		"hire": delta = 12 + int(a.traits.ambitious)/8
		"dismiss": delta = -18
		"served": delta = clampi((quality-50)/3,-15,15)
		"order_failed": delta = -7 - (100-int(a.traits.patient))/12
		"rest": delta = 5
		"wage": delta = 4 + int(a.traits.diligent)/25
	if delta < 0: delta += mini(abs(delta)-1,int(a.traits.resilient)/22)
	a.emotion = clampi(int(a.get("emotion",0)) + delta,-40,40)
	a.mood = mood(a)

static func pricing(context: Dictionary, place: String) -> int:
	var field := "bread" if place == "bakery" else "groceries"
	return clampi(int(context.get("prices",{}).get(field,35 if place == "bakery" else 75)),1,1000000)

static func need_tick(a: Dictionary, m: int) -> void:
	# Resolve the hot components once per tick; writes still target the exact
	# persisted needs dictionary, and the original saturating rules/order remain.
	var n: Dictionary = a.needs
	var traits: Dictionary = a.traits
	var task: String = a.task
	var active: bool = a.phase == "active"
	var awake: bool = task != "sleep" or not active
	var working: bool = task == "work" and active and int(m%1440) >= int(a.schedule.start)
	var age_step := int(m / STEP) + int(a.id)
	if awake:
		n.hunger = mini(100,int(n.hunger)+1+int(working and age_step%4 == 0))
		n.thirst = mini(100,int(n.thirst)+1+int(working and age_step%5 == 0))
		n.energy = mini(100,int(n.energy)+1+int(working and age_step%6 == 0))
		if age_step % 3 == 0: n.hygiene = mini(100,int(n.hygiene)+1)
		if age_step % 2 == 0: n.rest = mini(100,int(n.rest)+1)
		if age_step % 4 == 0: n.comfort = mini(100,int(n.comfort)+1)
	else:
		n.energy = maxi(0,int(n.energy)-6)
		n.rest = maxi(0,int(n.rest)-4)
		n.comfort = maxi(0,int(n.comfort)-2)
	if task == "social" and active and (not a.has("point_slot") or bool(a.get("social_pair",false))): n.social = maxi(0,int(n.social)-3)
	elif age_step % (2 if traits.social >= 55 else 3) == 0: n.social = mini(100,int(n.social)+1)
	if task == "leisure" and active: n.fun = maxi(0,int(n.fun)-2)
	elif age_step % 3 == 0: n.fun = mini(100,int(n.fun)+1)
	if task in ["rest","rest_home"] and active:
		n.rest = maxi(0,int(n.rest)-2)
		n.comfort = maxi(0,int(n.comfort)-2)

static func order_complete(a: Dictionary, minute: int, satisfaction := 70) -> void:
	a.last_cafe = minute
	a.erase("order_id")
	a.erase("order_owner")
	a.task = "eat_cafe"
	a.until = minute + 10
	reduce(a,"hunger",45 + clampi(satisfaction,0,100)/5)
	reduce(a,"thirst",40)
	reduce(a,"fun",12)
	reduce(a,"comfort",14)
	emotion_event(a,"served",satisfaction)

static func order_failed(a: Dictionary, minute: int) -> void:
	a.last_cafe = minute
	a.cafe_retry = mini(MAX_MINUTE,minute+120+sample(int(a.id),75)%40)
	a.erase("order_id")
	a.erase("order_owner")
	a.task = "rest"
	a.until = minute
	gain(a,"comfort",3)
	emotion_event(a,"order_failed")

static func on_calendar(a: Dictionary, minute: int) -> bool:
	return (int(a.schedule.days) & (1 << (int(minute / 1440)%7))) != 0

# Stable chronotypes stagger leisure and rest without editing employment
# contracts, wage accounting, persistent schedule fields or resident IDs.
# Private hires keep their agreed hours and prior sleep rules.
static func chronotype(a: Dictionary) -> int:
	if int(a.id)<8 or private_shift(a,str(a.work)): return -1
	return sample(int(a.id),82)%5

# Returns a post-midnight bedtime only if a full night and commute remain
# before the next shift; off-duty participants can stay out later.
static func late_bed(a: Dictionary,m: int) -> int:
	if chronotype(a)!=0: return -1
	if a.work=="" or not on_calendar(a,m): return 225+sample(int(a.id),83)%61
	var latest := int(a.schedule.start)-450-45
	return mini(latest,120) if latest>=45 else -1

static func early_wake(a: Dictionary) -> int:
	if chronotype(a)!=1: return -1
	var wake := 145+sample(int(a.id),84)%46
	var bed := 1440+wake-450
	return wake if int(a.schedule.end)+30<=bed else -1

static func night_awake(a: Dictionary,m: int) -> bool:
	var local := posmod(m,1440)
	if local<390:
		var early:=early_wake(a)
		return (early>=0 and local>=early) or local<late_bed(a,m)
	return local>=int(a.schedule.bed) and late_bed(a,m+1440)>=0

# A legacy long sleep may release early only inside the eligible waking
# window after six hours and sufficient rest. The caller chooses the energy
# threshold before/after need_tick (sleep reduces energy need by six).
static func legacy_wake_due(a: Dictionary,m: int,energy_limit:int=20) -> bool:
	return a.phase=="active" and a.task=="sleep" and int(a.until)>m and m-int(a.eta)>=360 and int(a.needs.energy)<energy_limit and night_awake(a,m)

static func sleepy_at(a: Dictionary,m: int) -> bool:
	var local := posmod(m,1440)
	var early:=early_wake(a)
	if early>=0: return local>=1440+early-450 or local<early
	if local>=int(a.schedule.bed): return late_bed(a,m+1440)<0
	var late:=late_bed(a,m)
	if late>=0: return local>=late and local<late+450
	return local<int(a.schedule.wake)

static func available_work(a: Dictionary, m: int, context: Dictionary) -> bool:
	var now := posmod(m,1440)
	return a.work != "" and not work_closed(context,a.work,a) and on_calendar(a,m) and now >= int(a.schedule.start)-45 and now < int(a.schedule.end)-25 and int(a.paid_day) != int(m / 1440) and m >= int(a.get("break_until",0))

static func event(context: Dictionary, kind: String, a: Dictionary, minute: int, amount := 0) -> void:
	var fun = context.get("event")
	if fun is Callable and fun.is_valid(): fun.call(kind,a,minute,amount)

static func settle_work(a: Dictionary, m: int, context: Dictionary) -> void:
	var day := int(a.get("work_day",-1))
	if private_shift(a,a.place):
		# The existing business sale owns this employee's wage and XP. Time here
		# changes scheduling only and cannot make a second payment from the city.
		if day >= 0 and int(a.worked_minutes) >= STEP: a.paid_day = maxi(day,int(a.paid_day))
		a.worked_minutes = 0
		return
	if day < 0 or int(a.paid_day) >= day or int(a.worked_minutes) < 30:
		a.worked_minutes = 0
		return
	var minutes := mini(int(a.worked_minutes),480)
	var daily_wage := 140 + int(a.skills.craft) * 2
	var credited := mini(mini(daily_wage,daily_wage*minutes/360),MAX_CASH-int(a.cash))
	a.cash = int(a.cash) + credited
	a.paid_day = day
	a.skills.craft = mini(100,int(a.skills.craft)+int(int(a.traits.ambitious) >= 55 or day%2 == 0))
	a.worked_minutes = 0
	if credited > 0:
		emotion_event(a,"wage")
		event(context,"wage",a,m,credited)

static func finish(a: Dictionary, m: int, context: Dictionary) -> void:
	match str(a.task):
		"sleep":
			if int(a.needs.energy) < 20: emotion_event(a,"rest")
		"hygiene":
			reduce(a,"hygiene",65)
		"meal_home":
			reduce(a,"hunger",30)
			reduce(a,"thirst",40)
			reduce(a,"comfort",16)
		"eat":
			var cost := pricing(context,a.place)
			if not closed(context,a.place) and enough_for(a,cost):
				a.cash = int(a.cash)-cost
				reduce(a,"hunger",60)
				reduce(a,"thirst",48)
				event(context,"purchase",a,m,cost)
		"work":
			var today := int(m/1440)
			if not private_shift(a,a.place) and int(a.get("break_day",-1)) != today and posmod(m,1440) + 60 < int(a.schedule.end) and not work_closed(context,a.place,a):
				a.break_day = today
				a.break_until = m + 45
			else:
				settle_work(a,m,context)
		"order":
			event(context,"order_failed",a,m)
			order_failed(a,m)

static func activate(a: Dictionary, m: int, context: Dictionary) -> void:
	a.place = a.target
	a.place_home_id = int(a.get("target_home_id",0))
	a.place_point_slot = int(a.get("point_slot",-1))
	a.phase = "active"
	a.eta = m
	a.is_inside = a.task in ["sleep","hygiene","meal_home","rest_home","household"]
	var time := 20
	var local := posmod(m,1440)
	match str(a.task):
		"sleep":
			time = int(a.schedule.wake)-local if local < int(a.schedule.wake) else 1440-local+int(a.schedule.wake)
			if local >= int(a.schedule.wake) and local < 1120: time = 60
			# Night-active residents can take an optional nap, but the
			# planned sleep window leaves 7.5h before commute.
			var early:=early_wake(a)
			var late:=late_bed(a,m)
			if night_awake(a,m): time = 60
			elif early>=0 and (local>=1440+early-450 or local<early):
				time = posmod(early-local,1440)
			elif late>=0 and local>=late and local<late+450:
				time = late+450-local
		"hygiene": time = 15
		"meal_home","eat": time = 15
		"order":
			if not bool(context.get("cafe_available",false)) or not enough_for(a,int(context.get("cafe_price",320))) or int(a.get("cafe_attempt_day",-1)) == int(m / 1440):
				event(context,"order_failed",a,m)
				order_failed(a,m)
				return
			a.order_serial = int(a.order_serial)+1
			a.order_id = "%d/%d" % [int(a.id),int(a.order_serial)]
			a.order_owner = int(context.get("cafe_owner",0))
			time = 15 + int(a.traits.patient)/3
		"work":
			if work_closed(context,a.place,a):
				a.task = "rest"
				a.until = m + STEP
				return
			var opening := int(a.schedule.start)
			var closing := int(a.schedule.end)
			var today := int(m/1440)
			if int(a.get("work_day",-1)) != today:
				a.worked_minutes = 0
				a.work_day = today
			var meal := opening + (closing-opening)/2 + sample(int(a.id),54)%35
			time = maxi(5,(meal if not private_shift(a,a.place) and local < meal and int(a.get("break_day",-1)) != today else closing)-local)
			# Work duty includes time at the workplace; it may be inside a logical building.
			a.is_inside = a.place != "cafe" or private_shift(a,a.place)
		"social","leisure":
			time = 22+sample(int(a.id),65)%31
			if a.task == "social":
				time = clampi(12 + int(a.traits.social)/4 + int(a.needs.social)/5 - int(a.needs.energy)/5,10,50)
				if on_calendar(a,m) and a.work != "" and local < int(a.schedule.start):
					time = mini(time,maxi(STEP,int(a.schedule.start)-local-10))
		"rest": time = 18+sample(int(a.id),70)%18
	a.until = m + maxi(STEP,time)

static func remember_retry(retries: Dictionary, goal: String, until: int) -> void:
	if not retries.has(goal) and retries.size() >= RETRIES_MAX:
		var oldest = retries.keys()[0]
		for key in retries:
			if int(retries[key]) < int(retries[oldest]): oldest = key
		retries.erase(oldest)
	retries[goal] = mini(MAX_MINUTE,until)

static func wait_in_place(a: Dictionary, m: int) -> void:
	a.task = "wait"
	a.from = a.place
	a.target = a.place
	a.point_slot = -1
	a.phase = "active"
	a.start = m
	a.eta = m
	a.is_inside = a.is_inside or a.place == a.home
	a.until = m + 6 + int(a.traits.patient)/6 + sample(int(a.id),71)%6

# Built once from immutable game definitions, never from residents/world state.
# Bounded by TASKS × City.PLACES; a new script load rebuilds the catalog.
# Live occupancy, closures, retries, funds, mood and route eligibility are
# intentionally NOT memoized: earlier actors and Host events can change them.
enum RuleField { KEY, PUBLIC_POOL, PRIVATE_POOL, HOME, DISCRETION, POSITION }
static var _decision_rules: Dictionary = _build_decision_rules()

static func _build_decision_rules() -> Dictionary:
	var by_task := {}
	for task in TASKS:
		var by_place := {}
		for goal in City.PLACES:
			var normal := Capacity.pool(task,goal,false)
			var hired := Capacity.pool(task,goal,true) if task == "work" and goal == "cafe" else normal
			normal.make_read_only()
			if not hired.is_read_only(): hired.make_read_only()
			var rule := ["%s/%s" % [goal,task],normal,hired,task in HOME_TASKS,task in DISCRETIONARY,City.PLACES[goal][1]]
			rule.make_read_only()
			by_place[goal] = rule
		by_place.make_read_only()
		by_task[task] = by_place
	by_task.make_read_only()
	return by_task

static func plan(a: Dictionary, m: int, context: Dictionary) -> void:
	var local := posmod(m,1440)
	var n: Dictionary = a.needs
	var t: Dictionary = a.traits
	var opts: Array = []
	var sleepy := sleepy_at(a,m)
	opts.append(["sleep",a.home,int(n.energy) + (110 if sleepy else -20)])
	opts.append(["hygiene",a.home,int(n.hygiene)+int(t.responsible)/8])
	opts.append(["rest_home",a.home, int(n.comfort)/2 + int(n.rest)/2 + 14])
	opts.append(["meal_home",a.home,maxi(int(n.hunger),int(n.thirst))-9])
	opts.append(["leisure",a.favorite, int(n.fun) + int(t.curious)/7 + (13 if not on_calendar(a,m) else 0)])
	var social_base := int(n.social)+int(t.social)/5
	var night_outing := night_awake(a,m) and int(n.energy) < 80
	if (local >= 390 and local < 1370) or night_outing:
		var night_preference := 22 if night_outing else 0
		for place in Capacity.SocialPlaces:
			var favored: bool = place == ("square" if int(a.id)%2==0 else "park")
			opts.append(["social",place,social_base + (5 if favored else -6) + night_preference])
		var rest_score := (int(n.rest)+int(n.comfort))/2+20
		for place in Capacity.RestPlaces:
			opts.append(["rest",place,rest_score - (0 if place == "park" else 8) + night_preference])
		# Two local outdoor fallback points and a rotating personal visit.
		var alternate := str(Capacity.Locations[(sample(int(a.id),69)+int(m/30))%Capacity.Locations.size()])
		var walk_score := int(n.fun)+int(t.curious)/7
		var walk_places := ["square","park",alternate]
		for i in walk_places.size():
			var walking_goal: String = walk_places[i]
			if walking_goal != a.favorite and walk_places.find(walking_goal) == i:
				opts.append(["leisure",walking_goal,walk_score-10+night_preference])
	var want_food := maxi(int(n.hunger),int(n.thirst))
	if want_food >= 45:
		for shop in ["market","bakery"]:
			if not closed(context,shop) and enough_for(a,pricing(context,shop)):
				opts.append(["eat",shop,want_food+23-int(t.thrifty)/10])
		if bool(context.get("cafe_available",false)) and enough_for(a,int(context.get("cafe_price",320))) and m >= int(a.get("cafe_retry",0)) and m-int(a.last_cafe)>=120 and int(a.get("cafe_attempt_day",-1)) != int(m / 1440):
			var preference := 0
			var rating = context.get("cafe_preferences")
			if rating is Callable and rating.is_valid(): preference = clampi(int(rating.call(int(a.id),int(context.get("cafe_owner",0)))),-20,20)
			opts.append(["order","cafe",want_food + 23 + int(n.fun)/4 + int(t.curious)/9 - int(t.thrifty)/7 + preference])
	if available_work(a,m,context) and (private_shift(a,a.work) or local >= int(a.schedule.start)-45+(sample(int(a.id),73)%5)*5):
		opts.append(["work",a.work,85+int(t.responsible)/5+int(t.diligent)/8+(8 if int(a.cash) < 800 else 0)])
	var book: Dictionary = context.get("capacity_book",{})
	var old_room := int(a.get("place_home_id",0))
	var old_slot := int(a.get("place_point_slot",-1))
	var retries: Dictionary = a.get("activity_retries",{})
	for key in retries.keys():
		if m >= int(retries[key]): retries.erase(key)
	var current_place: String = a.place
	var current_task: String = a.task
	var start_point: Vector2 = City.PLACES[current_place][1]
	var intent: Dictionary = MOOD_INTENT.get(a.get("mood","Спокоен"),{})
	var closures = context.get("closed",[])
	if not (closures is Array or closures is Dictionary): closures = []
	var hired := int(a.get("employment_owner",0)) > 0
	var ranked: Array = []
	for option in opts:
		var task: String = option[0]
		var goal: String = option[1]
		var rule: Array = _decision_rules[task][goal]
		var key: String = rule[RuleField.KEY]
		if retries.has(key) or (not rule[RuleField.HOME] and closures.has(goal)): continue
		# Completing a discretionary action must not masquerade as a fresh choice
		# at the same location. A real next destination may still be nearby.
		if rule[RuleField.DISCRETION] and task == current_task and goal == current_place:
			remember_retry(retries,key,m+20)
			continue
		var pool: Array = rule[RuleField.PRIVATE_POOL if hired else RuleField.PUBLIC_POOL]
		var available := 1
		if not pool.is_empty():
			available = Capacity.free_count(book,goal,int(pool[0]),int(pool[1]))
			if available == 0:
				remember_retry(retries,key,m+STEP)
				continue
		var score := int(option[2])+int(intent.get(task,0))
		score -= mini(26,int(start_point.distance_to(rule[RuleField.POSITION])/4))
		if not pool.is_empty(): score -= (int(pool[1])-available)*12/int(pool[1])
		# This candidate belongs only to this plan. Preserve insertion and tie order.
		option[2] = score
		ranked.append(option)
	ranked.sort_custom(func(x,y): return int(x[2]) > int(y[2]))
	for option in ranked:
		var task: String = option[0]
		var goal: String = option[1]
		var next_room := int(a.home_id) if task in HOME_TASKS and goal == a.home and int(a.home_id) >= 1 and int(a.home_id) <= 33 else 0
		var slots := Capacity.vacancies(book,task,goal,hired and goal == "cafe",int(a.id))
		for slot in slots:
			if a.task == "wait" and task in DISCRETIONARY and goal == a.place and int(slot) == old_slot: continue
			var route := duration(a.place,goal,context,int(a.id),old_room,next_room,old_slot,int(slot))
			if route < 0:
				if int(slot) >= 24: break # workplace positions share a single door
				continue
			a.from_home_id = old_room
			a.target_home_id = next_room
			a.from_point_slot = old_slot
			a.point_slot = slot
			a.erase("social_pair")
			a.task = task
			a.from = a.place
			a.target = goal
			a.start = m
			a.eta = m + route
			a.until = a.eta
			a.is_inside = false
			if retries.is_empty(): a.erase("activity_retries")
			else: a.activity_retries = retries
			if route == 0: activate(a,m,context)
			else: a.phase = "travel"
			return
		remember_retry(retries,_decision_rules[task][goal][RuleField.KEY],m+(20 if task == "work" else 30)+sample(int(a.id),72)%15)
	if retries.is_empty(): a.erase("activity_retries")
	else: a.activity_retries = retries
	wait_in_place(a,m)

static func advance(a: Dictionary, m: int, context: Dictionary, excluded: bool) -> void:
	if excluded:
		a.task = "household"
		a.phase = "active"
		a.place = a.home
		a.from = a.home
		a.target = a.home
		a.place_home_id = 0
		a.from_home_id = 0
		a.target_home_id = 0
		for field in ["point_slot","from_point_slot","place_point_slot","activity_retries"]: a.erase(field)
		a.is_inside = true
		a.erase("order_id")
		a.erase("order_owner")
		return
	if a.task == "household":
		a.task = "rest_home"
		a.until = m
	need_tick(a,m)
	if (m / STEP + int(a.id)) % (4 if int(a.traits.resilient) >= 65 else 6) == 0:
		var feeling := int(a.get("emotion",0))
		a.emotion = feeling - signi(feeling)
	a.mood = mood(a)
	if a.phase == "travel" and m >= int(a.eta):
		if duration(a.from,a.target,context,int(a.id),int(a.get("from_home_id",0)),int(a.get("target_home_id",0)),int(a.get("from_point_slot",-1)),int(a.get("point_slot",-1))) < 0:
			var retries: Dictionary = a.get("activity_retries",{})
			remember_retry(retries,"%s/%s" % [a.target,a.task],m+30+sample(int(a.id),72)%15)
			a.activity_retries = retries
			a.phase = "active"
			a.task = "wait"
			a.point_slot = -1
			plan(a,m,context)
		else: activate(a,m,context)
	if a.phase == "active":
		# Existing saves may have a long old-schedule sleep spanning the new
		# eligible night wake window. Resume the normal planner only after >=6h rest
		# and enough energy; never fabricate a visual resident or move one.
		if legacy_wake_due(a,m):
			a.until = mini(int(a.until),m)
		if a.task == "work" and private_shift(a,a.place): a.is_inside = true
		if a.task == "work" and work_closed(context,a.place,a): a.until = m
		if a.task == "work" and posmod(m,1440) >= int(a.schedule.start) and posmod(m,1440) <= int(a.schedule.end) and not work_closed(context,a.place,a):
			a.worked_minutes = int(a.worked_minutes)+STEP
		if int(a.worked_minutes) > 0 and (int(a.get("work_day",-1)) != int(m/1440) or posmod(m,1440) >= int(a.schedule.end)):
			settle_work(a,m,context)
		if a.task == "order" and (not bool(context.get("cafe_available",false)) or int(a.get("order_owner",0)) != int(context.get("cafe_owner",0))):
			event(context,"order_failed",a,m)
			order_failed(a,m)
		if m >= int(a.until):
			finish(a,m,context)
			plan(a,m,context)
	a.mood = mood(a)

static func step(world: Dictionary, minute: int, context: Dictionary = {}) -> bool:
	if ensure(world,minute): return true
	var state: Dictionary = world.npc_047
	var previous := int(state.minute)
	if minute < previous+STEP: return false
	var stop := mini(minute,previous+MAX_STEPS*STEP)
	var excluded := protected_residents(world)
	var tick_context := context.duplicate()
	var ids: Array = state.agents.keys()
	for m in range(previous+STEP,stop+1,STEP):
		var book := {}
		var pairs := {}
		for key in ids:
			if excluded.has(key): continue
			var actor: Dictionary = state.agents[key]
			Capacity.reserve(book,actor,1)
			if actor.get("phase") == "active" and actor.get("task") == "social" and m < int(actor.until):
				var slot := int(actor.get("point_slot",-1))
				if slot in range(6,12): pairs["%s/%d" % [actor.place,slot]] = actor
		for pair_key in pairs:
			var actor: Dictionary = pairs[pair_key]
			actor.social_pair = pairs.has("%s/%d" % [actor.place,(int(actor.point_slot)^1)])
		tick_context.capacity_book = book
		# Rotate first choice at each simulation tick rather than preferring low IDs.
		var offset := posmod(int(m/STEP)*17,maxi(1,ids.size()))
		for i in ids.size():
			var key = ids[(i+offset)%ids.size()]
			var actor: Dictionary = state.agents[key]
			var not_external := not excluded.has(key)
			var can_change: bool = not_external and (
				m >= int(actor.until if actor.phase == "active" else actor.eta)
				or actor.task in ["work","order","household"]
				or legacy_wake_due(actor,m,26))
			if can_change: Capacity.reserve(book,actor,-1)
			advance(actor,m,tick_context,not not_external)
			if can_change: Capacity.reserve(book,actor,1)
		state.minute = m
	return true
