extends RefCounted
## Authoritative presentation snapshot for the café. The public clerk and
## a private operator's barista are mutually exclusive workplace roles.
const Commercial = preload("res://commercial_0461.gd")
const Company = preload("res://business_company_0463.gd")
const Workforce = preload("res://workforce_0463.gd")
const Business = preload("res://business_045.gd")

static func operator_id_at(estate: Dictionary, minute: int) -> int:
	var rec := Commercial.record(estate, Commercial.COFFEE)
	var lease := Commercial.active_lease(rec, minute)
	return int(lease.get("tenant", rec.get("owner", 0)))

static func snapshot(world: Dictionary, minute: int, online_players: Array, include_npc := true) -> Dictionary:
	var operator_id := operator_id_at(world.get("estate", {}), minute)
	var result := {"public_anna": operator_id <= 0, "player_id": 0, "worker": {}}
	if operator_id <= 0: return result
	var operator := Commercial.person(world, operator_id)
	if operator.is_empty() or not Workforce.available(operator, world, minute): return result
	var business := Business.book(operator)
	var company := Company.read_company(business)
	var contract: Dictionary = company.get("staffing", {}).get("contract", {})
	if not Workforce.on_shift(contract, minute) or not Company.is_open(company, minute): return result
	var id := int(contract.get("id", 0))
	if contract.get("kind") == "player":
		for player in online_players:
			if int(player.get("id", 0)) == id and player.get("place") == "cafe":
				result.player_id = id
				break
		return result
	if not include_npc or contract.get("kind") not in ["npc","resident"]: return result
	var profile := Workforce.city_resident(world,id) if contract.kind == "resident" else Workforce.candidate(id)
	if contract.kind == "resident" and not Workforce.resident_present(world,operator_id,contract): return result
	if profile.is_empty(): return result
	var effects := Workforce.skills_effects(contract)
	var day := int(minute / 1440)
	var start := maxi(int(company.opening), int(contract.start))
	# This is the same bounded attendance delay used by the shift simulator.
	start += Workforce.clock_in_delay(contract, day, int(effects.attendance))
	var local_time := posmod(minute, 1440)
	if local_time < start: return result
	var serving := Company.npc_ready(business, company, contract, minute) and Company.demand_count(world,minute) > 0
	result.worker = {"id": id, "name": str(contract.name), "look": profile.look, "style": profile.style,
		"age": profile.age, "stage": "serving" if serving else "waiting", "arriving": local_time < start + 3}
	return result
