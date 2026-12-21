extends RefCounted
## NPC occupancy is accommodation, not title. The existing estate/lease registry
## remains the only authority for ownership and renting, including room access.
const Housing = preload("res://housing.gd")
const City = preload("res://city.gd")
const MAX_UNIT := 33
const LAST_PUBLIC_FLAT := 29
const PUBLIC_BEDS := 4
const COMMON_BASE := 80
const COMMON_HOMES := ["yard","linden","birch","dawn"]
const HOME_TASKS := ["sleep","hygiene","meal_home","rest_home"]
const CADENCE := 20

static func number(value, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= minimum and value <= maximum and value == int(value)

static func home_alias(room: int) -> String:
	# Use existing City.PLACES keys for old clients and legacy validations. Routing
	# implementations can resolve the numeric room's precise porch separately.
	var building := int(Housing.building(room))
	if building == 0: return "home"
	if room >= 30:
		return "court" if room <= 31 else "vista"
	var x: float = Housing.X[building-1]
	if x < -20: return "yard"
	if x < -8: return "linden"
	if x < 8: return "birch"
	if x < 17: return "dawn"
	return "orchard"

static func home_anchor(room: int) -> Vector2:
	if room < 1 or room > MAX_UNIT: return Vector2.INF
	var building := int(Housing.building(room))
	if building == 0: return Vector2(6,2.1)
	if room < 30: return Vector2(Housing.X[building-1],-20.0)
	return Vector2(Housing.Market.X[building-9],60.0)

static func protected_and_taken(world: Dictionary) -> Dictionary:
	var protected := {}
	var taken := {}
	var owners := {}
	for p in world.get("players",{}).values():
		if not p is Dictionary: continue
		owners[int(p.get("id",-1))] = true
		for field in ["room","return_room"]:
			var room := int(p.get(field,0))
			if room >= 1 and room <= MAX_UNIT: taken[room] = true
		var family_id := str(p.get("household",{}).get("id",""))
		if family_id.is_valid_int(): protected[family_id] = true
		for old in p.get("lineage",[]):
			if old is Dictionary and str(old.get("id","")).is_valid_int(): protected[str(old.id)] = true
	return {"protected":protected,"taken":taken,"owners":owners}

static func active_tenants(world: Dictionary, lock: Dictionary, minute: int) -> Dictionary:
	var result := {}
	var registry: Dictionary = world.get("estate",{})
	for room in range(1, MAX_UNIT+1):
		if lock.taken.has(room): continue
		var rec: Dictionary = registry.get(str(room),{})
		var lease: Dictionary = rec.get("lease",{})
		var tenant := str(lease.get("tenant",""))
		if int(lease.get("paid",0)) >= Housing.Market.TERM and int(lease.get("next",0)) <= minute: continue
		if tenant.is_empty() or not lock.owners.has(int(rec.get("owner",-1))): continue
		if room >= 30 and not rec.has("tiles"): continue
		if not result.has(tenant): result[tenant] = room
	return result

static func eligible_public(world: Dictionary, lock: Dictionary) -> Dictionary:
	var result := {}
	var registry: Dictionary = world.get("estate",{})
	# Vacant municipal apartments may temporarily accommodate residents. Never
	# reserve a player-owned apartment, publicly listed private place or land.
	for room in range(1,LAST_PUBLIC_FLAT+1):
		if lock.taken.has(room): continue
		var rec: Dictionary = registry.get(str(room),{})
		if int(rec.get("owner",-1)) > 0 or rec.has("lease") or rec.get("listed",false) or rec.has("land"): continue
		result[room] = PUBLIC_BEDS
	return result

static func assign(a: Dictionary, room: int, kind: String, minute: int) -> bool:
	var old := str(a.get("home","yard"))
	var next := home_alias(room) if kind != "communal" else str(COMMON_HOMES[posmod(int(a.id),COMMON_HOMES.size())])
	var old_room := int(a.get("home_id",-1))
	if old_room == room and old == next and a.get("home_kind","") == kind: return false
	var initial := not a.has("home_kind")
	var using_old_home: bool = a.get("task","") in HOME_TASKS and (a.get("target") == old or a.get("place") == old)
	a.home_id = room
	a.home_kind = kind
	a.home = next
	if using_old_home and initial and bool(a.get("is_inside",false)) and str(a.get("phase","")) == "active":
		# Initial migration remaps only invisible initial accommodation.
		a.place = next
		a.from = next
		a.target = next
	elif using_old_home:
		# Never cross into a home whose rights changed. A trip already underway
		# can reach the previous doorstep, but then re-plans instead of entering.
		a.task = "rest"
		a.is_inside = false
		if a.get("phase") == "active": a.until = minute
	return true

static func reconcile(world: Dictionary, minute: int, force := false) -> bool:
	var state: Dictionary = world.get("npc_047",{})
	var agents: Dictionary = state.get("agents",{})
	if agents.is_empty() or minute < 0: return false
	var last := int(state.get("housing_at",-100))
	if not force and minute >= last and minute - last < CADENCE: return false
	state.housing_at = minute
	var lock := protected_and_taken(world)
	var leases := active_tenants(world,lock,minute)
	var public := eligible_public(world,lock)
	var assigned := {}
	var changed := false
	# First honor active tenants and persist existing valid municipal beds.
	for id in agents:
		var a: Dictionary = agents[id]
		if lock.protected.has(id):
			if a.get("home_kind") != "household":
				a.home_kind = "household"
				changed = true
			continue
		if leases.has(id):
			changed = assign(a,int(leases[id]),"lease",minute) or changed
			assigned[id] = true
		elif a.get("home_kind") == "public_unit":
			var old := int(a.get("home_id",0))
			if public.has(old) and public[old] > 0:
				public[old] -= 1
				assigned[id] = true
	var available := public.keys()
	for id in agents:
		if lock.protected.has(id) or assigned.has(id): continue
		var a: Dictionary = agents[id]
		var room := 0
		# Stable distribution within available public housing; first try close
		# to the resident's former district, then spill into other blocks.
		var slot := posmod(int(a.id)*7,available.size()) if not available.is_empty() else 0
		for pick in available.size():
			var candidate := int(available[(slot+pick)%available.size()])
			if public[candidate] <= 0: continue
			if room == 0: room = candidate
			if home_alias(candidate) == a.get("home"): room = candidate; break
		if room > 0:
			public[room] -= 1
			changed = assign(a,room,"public_unit",minute) or changed
		else:
			changed = assign(a,COMMON_BASE+int(a.id),"communal",minute) or changed
	return changed

static func valid(state: Dictionary) -> bool:
	if state.has("housing_at") and not number(state.housing_at,0,80000000500): return false
	var counts := {}
	for a in state.get("agents",{}).values():
		if not a.has("home_kind"): continue
		var kind = a.home_kind
		var room = a.get("home_id")
		if kind == "household":
			continue # Household addresses/rights are validated by the original system.
		elif kind == "communal":
			if not number(room,COMMON_BASE,COMMON_BASE+199) or int(room) != COMMON_BASE+int(a.id) or a.home not in COMMON_HOMES: return false
		elif kind in ["public_unit","lease"]:
			if not number(room,1,LAST_PUBLIC_FLAT if kind=="public_unit" else MAX_UNIT) or a.home != home_alias(int(room)): return false
			var used := int(counts.get(int(room),0)) + 1
			if used > PUBLIC_BEDS: return false
			counts[int(room)] = used
		else: return false
	return true
