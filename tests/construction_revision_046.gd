extends SceneTree

const Host = preload("res://host.gd")
const Lots = preload("res://lots.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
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

func command(key: String, verb: String, seq: int = -1) -> Dictionary:
	return host.request({"key": key, "seq": host.world.players[key].seq + 1 if seq < 0 else seq, "action": verb}, key == GUEST)

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Construction-046" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	host = FaultHost.new()
	check(host.start(OWNER, false).is_empty(), "host starts")
	host.request({"key": OWNER, "start": 1000, "look": 0})
	host.request({"key": GUEST, "start": 1000, "look": 1})
	command(OWNER, "estate:land:30")
	check(not host.world.estate.has("30"), "cannot acquire without funds")
	host.world.players[OWNER].cash = 100000
	host.world.players[GUEST].cash = 100000
	var sale: Dictionary = command(OWNER, "estate:land:30")
	command(GUEST, "estate:land:30")
	check(host.world.estate["30"].owner == 1 and host.world.players[GUEST].cash == 100000, "two buyers: one owner and one debit")
	var rev: int = int(sale.estate["30"].get("construction_revision", 0))
	check(rev > 0, "purchased lot exposes stable revision")
	var small := str(Lots.rect(2, 2))
	var initial := "estate:plot_checked:30:%d:%s" % [rev, small]
	var cash: int = int(host.world.players[OWNER].cash)
	var seq: int = int(host.world.players[OWNER].seq) + 1
	command(GUEST, initial)
	check(not host.world.estate["30"].has("tiles"), "guest cannot build on owner lot")
	host.fail = true
	check(command(OWNER, initial, seq).has("rejected_seq"), "disk failure returns retry status")
	check(not host.world.estate["30"].has("tiles") and host.world.players[OWNER].cash == cash and int(host.world.estate["30"].get("construction_revision", 0)) == rev, "failed save preserves money, plan, revision")
	host.fail = false
	var result: Dictionary = command(OWNER, initial, seq)
	command(OWNER, initial, seq)
	check(host.world.estate["30"].get("tiles", "") == small and host.world.players[OWNER].cash == cash - 4000, "approved project installed, replay does not double charge")
	var next: int = int(result.estate["30"].get("construction_revision", 0))
	check(next > rev, "accepted build advances revision")
	var larger := str(Lots.rect(3, 3))
	command(OWNER, "estate:expand_checked:30:%d:%s" % [rev, larger])
	check(host.world.estate["30"].get("tiles", "") == small and host.world.players[OWNER].cash == cash - 4000, "stale draft cannot expand")
	command(OWNER, "estate:expand_checked:30:%d:%s" % [next, larger])
	check(host.world.estate["30"].get("tiles", "") == larger and host.world.players[OWNER].cash == cash - 9000, "current draft expands only for incremental price")
	var unchanged: int = int(host.world.estate["30"].get("construction_revision", -1))
	command(OWNER, "estate:expand_checked:30:%d:invalid" % unchanged)
	check(int(host.world.estate["30"].get("construction_revision", -1)) == unchanged and host.world.players[OWNER].cash == cash - 9000, "invalid footprint changes neither building revision nor funds")
	command(OWNER, "estate:land:31")
	host.world.estate["31"].erase("construction_revision")
	check(host.save(), "fixture with legacy parcel lacking optional revision")
	command(OWNER, "estate:plot_checked:31:0:%s" % small)
	var old_generation: int = int(host.world.estate["31"].get("construction_revision", 0))
	check(old_generation > 0, "legacy parcel applies checked draft from default revision")
	command(OWNER, "estate:sell:31")
	command(OWNER, "estate:land:31")
	check(int(host.world.estate["31"].get("construction_revision", 0)) > old_generation, "same owner repurchasing lot issues a fresh revision")
	var reopened := Host.new()
	check(reopened.start(OWNER, false).is_empty() and reopened.world.estate["30"].get("construction_revision", 0) > next and reopened.world.estate["30"].get("tiles", "") == larger, "plan and revision survive reopen")
	if failed == 0: print("PASS construction revision 0.4.6")
	quit(failed)
