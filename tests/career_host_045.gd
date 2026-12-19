extends SceneTree
const Host = preload("res://host.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var fails := 0
var host
class FaultHost extends Host:
	var broken := false
	func write_world_file(path, bytes):
		if broken and path == PATH: return false
		return super.write_world_file(path, bytes)
func check(value, label):
	if not value:
		print("FAIL ", label)
		fails += 1
func act(action):
	return host.request({"key":OWNER,"action":action,"seq":host.world.players[OWNER].seq + 1})
func p():
	return host.world.players[OWNER]
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Career-045" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	host = FaultHost.new()
	check(host.start(OWNER, false).is_empty(), "host")
	host.request({"key":OWNER, "start":1000, "look":0})
	host.request({"key":GUEST, "start":1000, "look":1})
	act("career:hire:barista")
	check(p().get("career_045", {}).get("job") == "barista", "can take barista vacancy")
	act("career:start")
	check(p().get("career_045", {}).get("active", {}).is_empty(), "cannot start from square")
	act("cafe")
	act("career:start")
	if p().get("career_045", {}).get("active", {}).is_empty():
		check(false, "shift can start at cafe")
		quit(fails)
		return
	act("career:task:1")
	check(p().career_045.active.step == 0, "cannot skip preparation")
	var uniform_view = host.request({"key":GUEST})
	check(uniform_view.players.any(func(row): return row.id == p().id and row.get("work_uniform") == "barista"), "guest observes only cosmetic uniform")
	check(not p().has("work_uniform"), "uniform is not saved or applied to purchased style")
	act("career:task:0")
	act("career:task:0")
	check(p().career_045.active.step == 1, "repeated preparation does not advance")
	var cash = p().cash
	act("career:task:1")
	check(p().cash == cash, "minimum shift duration")
	host.world.seconds += 30
	var request = {"key": OWNER, "action": "career:task:1", "seq": p().seq + 1}
	host.broken = true
	check(host.request(request).get("rejected_seq") == request.seq, "failed save rolls back")
	check(p().cash == cash and p().career_045.active.step == 1, "reward and task rolled back together")
	host.broken = false
	host.request(request)
	check(p().cash > cash and p().career_045.xp.barista > 0, "completion pays and advances skill")
	var paid = p().cash
	host.request(request)
	act("career:start")
	check(p().cash == paid and p().career_045.active.is_empty(), "repeat and second shift don't pay")
	var guest = host.request({"key":GUEST})
	for view in guest.players:
		check(not view.has("career_045"), "career data private")
	var reopened = Host.new()
	check(reopened.start(OWNER, false).is_empty(), "restart")
	check(reopened.world.players[OWNER].cash == paid and reopened.world.players[OWNER].career_045.xp.barista > 0, "cash and XP persisted")
	if fails == 0: print("PASS careers 0.4.5")
	quit(fails)
