extends SceneTree

const Host = preload("res://host.gd")
const Lots = preload("res://lots.gd")
const Build = preload("res://construction_0461.gd")
const Save = preload("res://world_save.gd")
const OWNER = "a0461aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "b0461bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var host
var failed := 0

class FaultHost extends Host:
	var fail := false
	func write_world_file(path, bytes):
		return false if fail and path == PATH else super.write_world_file(path, bytes)

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		print("FAIL ", label)

func request(key: String, action: String, seq: int = -1) -> Dictionary:
	return host.request({"key": key, "seq": int(host.world.players[key].seq) + 1 if seq < 0 else seq, "action": action}, key == GUEST)

func bits(cells: Array) -> String:
	var mask := "0".repeat(Lots.W * Lots.D)
	for c in cells:
		var i: int = Lots.index(c.x, c.y)
		mask[i] = "1"
	return mask

func route_string(cells: Array) -> String:
	var parts := PackedStringArray()
	for c in cells: parts.append(str(Lots.index(c.x, c.y)))
	return ",".join(parts)

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Floors-0461" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	host = FaultHost.new()
	check(host.start(OWNER, false).is_empty(), "empty fixture starts")
	host.request({"key": OWNER, "start": 1000, "look": 0})
	host.request({"key": GUEST, "start": 1000, "look": 1})
	host.world.players[OWNER].cash = 200000
	host.world.players[GUEST].cash = 100000
	var lot: Dictionary = request(OWNER, "estate:land:30").estate["30"]
	var ground: String = Lots.rect(5, 5)
	lot = request(OWNER, "estate:plot_checked:30:%d:%s" % [lot.construction_revision, ground]).estate["30"]
	var rev := int(lot.construction_revision)
	var straight := route_string([Vector2i(6,5),Vector2i(6,4),Vector2i(6,3),Vector2i(6,2),Vector2i(6,1)])
	var corner := route_string([Vector2i(6,5),Vector2i(6,4),Vector2i(6,3),Vector2i(7,3),Vector2i(8,3)])
	var slabs := bits([Vector2i(6,1),Vector2i(7,1),Vector2i(7,2)])
	var corner_slabs := bits([Vector2i(8,3),Vector2i(8,2)])
	var plan: Dictionary = Lots.plan(ground)
	check(Build.check(plan, slabs, straight).is_empty(), "straight supported stairs accepted")
	check(Build.check(plan, corner_slabs, corner).is_empty(), "right-angle supported stairs accepted")
	check(Build.route(straight + ",0").is_empty(), "bounded canonical route")
	check(not Build.check(plan, ground, straight).is_empty(), "reject slabs covering the opening")
	check(not Build.check(plan, bits([Vector2i(6,1),Vector2i(4,1)]), straight).is_empty(), "reject unsupported slab")
	check(not Build.check(plan, bits([Vector2i(6,1),Vector2i(9,4)]), straight).is_empty(), "reject disconnected slabs")
	check(not Build.check(plan, slabs, straight, {"chair~1": [6.5, 4.5, 0]}).is_empty(), "reject furniture in flight")
	plan.edges[Build.edge_between(Vector2i(6,4),Vector2i(6,3))] = "wall"
	check(not Build.check(plan, slabs, straight).is_empty(), "reject construction crossing existing partition")
	var action := "estate:upper_checked:30:%d:%s:%s" % [rev, slabs, straight]
	var cash := int(host.world.players[OWNER].cash)
	request(GUEST, action)
	check(not host.world.estate["30"].has("upper"), "guest rejected without changing owner parcel")
	request(OWNER, "estate:upper_checked:30:%d:%s:%s" % [rev - 1, slabs, straight])
	check(int(host.world.estate["30"].construction_revision) == rev and int(host.world.players[OWNER].cash) == cash, "stale proposal rejected")
	host.world.players[OWNER].cash = 500
	request(OWNER, action)
	check(not host.world.estate["30"].has("upper") and int(host.world.players[OWNER].cash) == 500, "insufficient cash no partial build")
	host.world.players[OWNER].cash = cash
	var seq := int(host.world.players[OWNER].seq) + 1
	host.fail = true
	check(request(OWNER, action, seq).has("rejected_seq"), "failed write returns retry status")
	check(not host.world.estate["30"].has("upper") and not host.world.players[OWNER].plans.has("130") and int(host.world.players[OWNER].cash) == cash and int(host.world.estate["30"].construction_revision) == rev, "failed save rolls back both floors revision and wallet")
	host.fail = false
	request(OWNER, action, seq)
	request(OWNER, action, seq)
	var p: Dictionary = host.world.players[OWNER]
	var record: Dictionary = host.world.estate["30"]
	check(record.get("upper", false) and record.get("upper_tiles") == slabs and record.get("stair") == straight and int(record.construction_revision) > rev, "accepted command persists upper structure and authoritative revision: " + p.msg)
	check(p.plans.has("130") and p.plans["130"].get("tiles") == slabs and int(p.plans["130"].get("entry_index", -1)) == Lots.index(6,1) and p.plans["30"].get("tiles") == ground and p.plans["30"].get("stair") == straight, "stable private plans and stair landing")
	check(int(p.cash) == cash - Build.price(slabs), "charges actual slab area and stair only once")
	check(Build.valid_record(record), "new record validates")
	var broken := record.duplicate(true)
	broken.stair = "0,1,2,3,4"
	check(not Build.valid_record(broken), "corrupt stair record rejected")
	var opened := Host.new()
	check(opened.start(OWNER, false).is_empty(), "restart opens save")
	check(opened.world.estate["30"].get("stair") == straight and opened.world.players[OWNER].get("plans", {}).get("130", {}).get("tiles") == slabs, "both floor layouts survive restart")
	var old_shape: String = record.upper_tiles
	var current_rev := int(record.construction_revision)
	var expanded := bits([Vector2i(6,1),Vector2i(7,1),Vector2i(7,2),Vector2i(8,2)])
	var previous_cash := int(p.cash)
	request(OWNER, "estate:upper_checked:30:%d:%s:%s" % [current_rev, corner_slabs, corner])
	check(record.upper_tiles == old_shape and int(p.cash) == previous_cash, "expansion does not relocate an existing stair")
	request(OWNER, "estate:upper_checked:30:%d:%s:%s" % [current_rev, expanded, straight])
	check(record.upper_tiles == expanded and int(p.cash) == previous_cash - Lots.UNIT, "expansion preserves existing stairs and charges incremental slabs only")
	slabs = expanded
	request(OWNER, "estate:visit:30")
	var before: Dictionary = host.world.players[OWNER].plans.duplicate(true)
	request(OWNER, "house_stairs")
	check(host.world.players[OWNER].plans == before, "legacy jump must not swap new floor records")
	request(OWNER, "leave_home")
	request(OWNER, "estate:leave:30")
	request(OWNER, "estate:list:30")
	var renter := request(GUEST, "estate:rent:30")
	check(renter.me.get("plans", {}).get("130", {}).get("tiles") == slabs and renter.me.get("plans", {}).get("30", {}).get("stair") == straight, "renter gets supported geometry without owner's furniture")
	# The far room and inner stair foot were accessible before purchase, but
	# installing this staircase would eat the one-cell-wide connecting hall.
	var narrow: String = bits([
		Vector2i(5,5), Vector2i(6,5), Vector2i(7,5), Vector2i(7,4),
		Vector2i(7,3), Vector2i(7,2), Vector2i(7,1), Vector2i(8,1), Vector2i(8,2)
	])
	var plot: Dictionary = request(OWNER, "estate:land:31").estate["31"]
	plot = request(OWNER, "estate:plot_checked:31:%d:%s" % [plot.construction_revision, narrow]).estate["31"]
	var guard_rev := int(plot.construction_revision)
	var guard_cash := int(host.world.players[OWNER].cash)
	var disconnected_foot := route_string([Vector2i(7,1), Vector2i(7,2), Vector2i(7,3), Vector2i(7,4), Vector2i(7,5)])
	var reverse_route := route_string([Vector2i(7,5), Vector2i(7,4), Vector2i(7,3), Vector2i(7,2), Vector2i(7,1)])
	for candidate in [
		[bits([Vector2i(6,5), Vector2i(7,5)]), disconnected_foot],
		[bits([Vector2i(7,1), Vector2i(8,1)]), reverse_route]
	]:
		var rejection: Dictionary = request(OWNER, "estate:upper_checked:31:%d:%s:%s" % [guard_rev, candidate[0], candidate[1]])
		check(not rejection.estate["31"].has("upper") and int(rejection.estate["31"].construction_revision) == guard_rev
			and not rejection.me.plans["31"].has("stair") and int(rejection.me.cash) == guard_cash,
			"stairs cannot sever approach or trap lower rooms: " + rejection.me.msg)
	if failed == 0: print("PASS authoritative two-storey construction")
	quit(failed)
