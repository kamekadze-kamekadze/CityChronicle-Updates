extends SceneTree

const Host = preload("res://host.gd")
const Lots = preload("res://lots.gd")
const OWNER = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const TENANT = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var host
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func action(key: String, cmd: String) -> Dictionary:
	return host.request({"key": key, "seq": host.world.players[key].seq + 1, "action": cmd}, key == TENANT)

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Permissions-046" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	host = Host.new()
	check(host.start(OWNER, false).is_empty(), "host")
	host.request({"key": OWNER, "start": 1000, "look": 0})
	host.request({"key": TENANT, "start": 1000, "look": 1})
	host.world.players[OWNER].cash = 100000
	host.world.players[TENANT].cash = 10000
	for key in [OWNER, TENANT]:
		host.world.players[key].supplies = {"wall": 2, "paint": 2, "wallpaper": 2}
	var land: Dictionary = action(OWNER, "estate:land:30")
	action(OWNER, "estate:plot_checked:30:%d:%s" % [int(land.estate["30"].get("construction_revision", 0)), Lots.rect(5, 5)])
	action(OWNER, "estate:list:30")
	var rental: Dictionary = action(TENANT, "estate:rent:30")
	check(rental.me.room == 30 and rental.me.place == "home", "authorized guest rental")
	var wall := "build:wall:h:6:3:0"
	var attempt: Dictionary = action(TENANT, wall)
	check(not attempt.me.plans["30"].edges.has("h,6,3") and attempt.me.supplies.wall == 2, "tenant cannot alter structural partition or consume materials")
	var paint: Dictionary = action(TENANT, "build:paint:h:6:1:2")
	check(paint.me.plans["30"].paint.get("h,6,1") == 2, "rental still allows ordinary surface decoration")
	action(TENANT, "estate:leave:30")
	action(OWNER, "estate:visit:30")
	var built: Dictionary = action(OWNER, wall)
	check(built.me.plans["30"].edges.get("h,6,3") == "wall" and built.me.supplies.wall == 1, "owner can place partition")
	var undone: Dictionary = action(OWNER, "build:undo")
	check(not undone.me.plans["30"].edges.has("h,6,3") and undone.me.supplies.wall == 2, "owner can undo own structural edit with material restored")
	if failures == 0: print("PASS property permissions 0.4.6")
	quit(failures)
