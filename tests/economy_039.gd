extends SceneTree

const Host = preload("res://host.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var failures = 0
var host

class FaultHost extends Host:
	var fail_primary = false
	func write_world_file(path, bytes):
		if fail_primary and path == PATH: return false
		return super.write_world_file(path, bytes)

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func wallet(key):
	return host.world.players[key]

# Exercises the same command handler that consumes LAN and relay requests.
func verify_command(key, action, changed):
	# Apply any normal day transition before taking the transaction baseline.
	host.request({"key": key})
	check(host.save(), action + " baseline save")
	var world = host.world.duplicate(true)
	var history = host.history.duplicate(true)
	var bytes = FileAccess.get_file_as_bytes(Host.PATH)
	var seq = wallet(key).seq + 1
	var command = {"key": key, "seq": seq, "action": action}
	host.fail_primary = true
	var failed = host.request(command)
	check(failed.get("rejected_seq") == seq, action + " signals failed confirmation")
	check(host.world == world, action + " rolls back the world and sequence")
	check(host.history == history, action + " rolls back undo/redo state")
	check(FileAccess.get_file_as_bytes(Host.PATH) == bytes, action + " preserves primary file")
	host.fail_primary = false
	# Isolate the positive case so one failure on the old implementation does not mask others.
	host.world = world
	host.history = history
	var committed = host.request(command)
	check(not committed.has("rejected_seq") and changed.call(), action + " commits intended mutation")
	var after = host.world.duplicate(true)
	host.request(command)
	check(host.world == after, action + " replica retry is not re-applied")
	var reopened = Host.new()
	check(reopened.start(OWNER, false).is_empty(), action + " restarts")
	reopened.request(command)
	var disk_player = reopened.world.players[key]
	check(disk_player.seq == seq and disk_player.cash == after.players[key].cash and disk_player.get("savings", 0) == after.players[key].get("savings", 0), action + " payment and sequence survive restart")

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Economy-039" or FileAccess.file_exists(Host.PATH) or FileAccess.file_exists(Host.BEFORE_PATH):
		push_error("Use isolated fresh CityChronicle-QA-Economy-039 data")
		quit(2)
		return
	host = FaultHost.new()
	check(host.start(OWNER, false).is_empty(), "new world")
	host.request({"key": OWNER, "start": 1000.0, "look": 0.0})
	host.request({"key": GUEST, "start": 500.0, "look": 0.0})
	wallet(OWNER).cash = 12000
	var cash = wallet(OWNER).cash
	var deposit = host.prices.deposit
	verify_command(OWNER, "mobile:deposit", func(): return wallet(OWNER).cash == cash - deposit and wallet(OWNER).savings == deposit)
	verify_command(OWNER, "mobile:withdraw", func(): return wallet(OWNER).cash == cash and wallet(OWNER).savings == 0)
	wallet(OWNER).place = "cafe"
	wallet(OWNER).shift = true
	var pay = host.prices.pay
	verify_command(OWNER, "serve", func(): return wallet(OWNER).cash == cash + pay and not wallet(OWNER).shift)
	cash = wallet(OWNER).cash
	verify_command(OWNER, "community:job", func(): return wallet(OWNER).cash == cash + 100 and wallet(OWNER).has("worked"))
	wallet(OWNER).place = "home"
	wallet(OWNER).room = 1
	cash = wallet(OWNER).cash
	var price = Host.Interior.price("art")
	verify_command(OWNER, "order_decor:art", func(): return wallet(OWNER).cash == cash - price and wallet(OWNER).furniture.has("art"))
	cash = wallet(OWNER).cash
	verify_command(OWNER, "flat:1:0:sell:art", func(): return wallet(OWNER).cash == cash + int(price * 0.8) and not wallet(OWNER).furniture.has("art"))
	cash = wallet(OWNER).cash
	verify_command(OWNER, "build:undo", func(): return wallet(OWNER).cash == cash - int(price * 0.8) and wallet(OWNER).furniture.has("art"))
	cash = wallet(OWNER).cash
	verify_command(OWNER, "supply:wall:2", func(): return wallet(OWNER).cash == cash - Host.Supplies.GOODS.wall[1] * 2 and wallet(OWNER).supplies.wall == 2)
	wallet(OWNER).supplies.color = 1
	verify_command(OWNER, "build:color:fridge:1", func(): return wallet(OWNER).supplies.color == 0 and wallet(OWNER).plans.get("1", {}).get("colors", {}).get("fridge") == 1)
	host.world.estate["2"] = {"owner": 1}
	cash = wallet(OWNER).cash
	verify_command(OWNER, "estate:sell:2", func(): return wallet(OWNER).cash > cash and not host.world.estate.has("2"))
	wallet(OWNER).household = {"fund": 0, "due": 80, "other": {"name": "Partner"}, "children": [], "memory": []}
	cash = wallet(OWNER).cash
	verify_command(OWNER, "family:deposit", func(): return wallet(OWNER).cash == cash - 100 and wallet(OWNER).household.fund == 100)
	verify_command(OWNER, "family:withdraw", func(): return wallet(OWNER).cash == cash and wallet(OWNER).household.fund == 0)
	wallet(OWNER).household.fund = 100
	wallet(OWNER).access = {"2": "bills"}
	verify_command(GUEST, "community:assist:1:pay", func(): return wallet(OWNER).household.fund == 20 and wallet(OWNER).household.due == 0 and wallet(GUEST).cash == 500)
	wallet(OWNER).age = 90
	host.world.seconds = 100000
	wallet(OWNER).household.merge({"id": "1", "other": {"cash": 50, "savings": 20, "name": "Partner", "age": 90}, "children": [{"name": "Heir", "look": 1, "style": [], "born": 0}], "memory": []}, true)
	cash = wallet(OWNER).cash
	verify_command(OWNER, "family:successor:0", func(): return wallet(OWNER).cash == cash + 70 and wallet(OWNER).savings == 20 and wallet(OWNER).name == "Heir")
	print("PASS economy 0.3.9" if failures == 0 else "FAILURES economy 0.3.9 %d" % failures)
	quit(int(failures > 0))
