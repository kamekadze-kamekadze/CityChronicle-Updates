extends SceneTree

const Host = preload("res://host.gd")
const Lots = preload("res://lots.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var failures = 0

class WriteFaultHost extends Host:
	var fail_primary = false
	func write_world_file(path, bytes):
		if fail_primary and path == PATH: return false
		return super.write_world_file(path, bytes)

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-038" or FileAccess.file_exists(Host.PATH) or FileAccess.file_exists("user://backup0.json"):
		push_error("Stage 3A requires fresh isolated user data")
		quit(2)
		return
	var host = WriteFaultHost.new()
	check(host.start(OWNER, false).is_empty(), "new world without existing files")
	host.request({"key": OWNER, "start": 500.0, "look": 0.0})
	host.request({"key": GUEST, "start": 1000.0, "look": 0.0})
	host.world.players[OWNER].cash = 20000
	host.world.estate["1"] = {"owner": 1, "listed": true}
	check(host.save(), "persist fixture")

	var tiles = Lots.rect(6, 2)
	var price = tiles.count("1") * Lots.UNIT
	var purchase = {"key": OWNER, "seq": 1, "action": "estate:plot:2:" + tiles}
	var rent = {"key": GUEST, "seq": 1, "action": "estate:rent:1"}
	var rent_price = Host.Housing.fee(1, host.prices)
	var bytes = FileAccess.get_file_as_bytes(Host.PATH)
	host.fail_primary = true
	var purchase_failed = host.request(purchase)
	check(purchase_failed.get("rejected_seq") == 1, "failed purchase rejected")
	check(host.world.players[OWNER].cash == 20000 and not host.world.estate.has("2"), "failed purchase leaves cash and ownership unchanged")
	var rent_failed = host.request(rent)
	check(rent_failed.get("rejected_seq") == 1, "failed rent rejected")
	check(host.world.players[GUEST].cash == 1000 and host.world.players[GUEST].room == 0 and host.world.players[OWNER].cash == 20000 and host.world.estate["1"].listed, "failed rent leaves both accounts and occupancy unchanged")
	check(host.world.players[OWNER].seq == 0 and host.world.players[GUEST].seq == 0, "write failure leaves sequence unchanged")
	check(FileAccess.get_file_as_bytes(Host.PATH) == bytes, "failed writes preserve on-disk state")

	host.fail_primary = false
	host.request(purchase)
	host.request(purchase)
	host.request(rent)
	host.request(rent)
	check(host.world.estate.get("2", {}).get("owner") == 1 and host.world.players[GUEST].room == 1, "successful purchase and rent")
	check(host.world.players[OWNER].cash == 20000 - price + rent_price and host.world.players[GUEST].cash == 1000 - rent_price, "charge purchase and rent once")
	var reopened = Host.new()
	check(reopened.start(OWNER, false).is_empty(), "reload committed operations")
	reopened.request(purchase)
	reopened.request(rent)
	check(reopened.world.estate.get("2", {}).get("owner") == 1 and reopened.world.players[GUEST].room == 1 and reopened.world.players[OWNER].cash == 20000 - price + rent_price and reopened.world.players[GUEST].cash == 1000 - rent_price, "duplicate operations after reopening do not change world")
	check(reopened.save("user://backup0.json"), "valid recovery copy")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(Host.PATH)) == OK, "remove only synthetic primary")
	check(not Host.new().start(OWNER, false).is_empty() and not FileAccess.file_exists(Host.PATH), "missing primary with valid backup does not start a new world")
	var file = FileAccess.open("user://backup0.json", FileAccess.WRITE)
	file.store_string("{damaged")
	file.close()
	check(not Host.new().start(OWNER, false).is_empty() and FileAccess.get_file_as_string("user://backup0.json") == "{damaged", "preserve damaged backup when primary is missing")
	print("PASS stage 3A" if failures == 0 else "FAILURES stage 3A %d" % failures)
	quit(int(failures > 0))
