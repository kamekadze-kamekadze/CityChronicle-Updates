extends SceneTree

const Host = preload("res://host.gd")
const Lots = preload("res://lots.gd")
const Interior = preload("res://interior.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
var host: Host
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func cmd(action: String) -> Dictionary:
	return host.request({"key": OWNER, "seq": host.world.players[OWNER].seq + 1, "action": action})

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Construction-Cycle-046" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	host = Host.new()
	check(host.start(OWNER, false).is_empty(), "open new isolated world")
	host.request({"key": OWNER, "start": 1000, "look": 0})
	cmd("test_cash_30")
	var purchase := cmd("estate:land:30")
	var revision: int = int(purchase.estate["30"].construction_revision)
	cmd("estate:plot_checked:30:%d:%s" % [revision, Lots.rect(5, 6)])
	cmd("estate:roof:30")
	cmd("estate:visit:30")
	for type in ["wall", "door", "window", "paint", "wood"]:
		cmd("supply:%s:5" % type)
	var marked := cmd("build:door_run:h:5:3:5:2")
	var plan: Dictionary = marked.me.plans["30"]
	check(plan.edges.get("h,7,3") == "door" and plan.edges.get("h,5,3") == "wall", "partition actually has door opening: " + str(marked.me.msg))
	var opened := cmd("build:window:h:7:0:0")
	check(opened.me.plans["30"].edges.get("h,7,0") == "window", "outside wall has real window: " + str(opened.me.msg))
	var painted := cmd("build:paint:h:5:0:4")
	check(painted.me.plans["30"].paint.get("h,5,0") == 4, "wall finish persists")
	var floor := cmd("build:floor:h:6:2:0")
	check(floor.me.plans["30"].floor.get(str(Lots.index(6, 2))) == 0, "floor cover is not a transient selection")
	var furniture := cmd("flat:30:0:finebuy:chair~1:915:125:0")
	var coords: Dictionary = furniture.me.layouts["30"]
	check(coords.has("chair~1"), "furniture beyond door: " + str(furniture.me.msg))
	if coords.has("chair~1"):
		var nav = Interior.grid(30, Interior.layout(furniture.me, 30), Interior.design(furniture.me, 30))
		check(Interior.approach(nav, "chair~1", coords["chair~1"]) != null, "real route from entry through doorway")
	var before := cmd("flat:30:0:interact:chair~1.chair")
	check(before.me.get("comfort", 0) == 100 and before.me.get("wear", {}).get("chair~1", 0) == 2, "household action affects actual owned furniture")
	check(before.estate["30"].extras.get("roof", false), "pitched roof purchased")
	check(before.estate["30"].get("facade_openings", {}).get("h,7,0") == "window", "exterior sees only the authorized outside opening")
	check(not before.estate["30"].get("facade_openings", {}).has("h,7,3"), "outside snapshot does not expose private interior partitions")
	cmd("build:undo")
	# Undo the latest reversible furniture purchase; re-buy before testing reconstruction.
	cmd("build:redo")
	var outside := cmd("leave_flat")
	check(outside.me.place == "porch", "owner exits house to existing street entrance")
	var cash: int = int(outside.me.cash)
	var layout: Dictionary = outside.me.layouts["30"].duplicate(true)
	var saved_plan: Dictionary = outside.me.plans["30"].duplicate(true)
	var construction: Dictionary = outside.estate["30"].duplicate(true)
	host = Host.new()
	check(host.start(OWNER, false).is_empty(), "reload after discarding first host")
	var returned := cmd("enter_flat")
	check(returned.me.place == "home" and returned.me.room == 30, "returns to the same owned home")
	check(JSON.stringify(returned.me.plans["30"]) == JSON.stringify(JSON.parse_string(JSON.stringify(saved_plan))), "restart preserves partition and finish")
	check(JSON.stringify(returned.me.layouts["30"]) == JSON.stringify(JSON.parse_string(JSON.stringify(layout))), "restart preserves actual furniture")
	check(JSON.stringify(returned.estate["30"]) == JSON.stringify(JSON.parse_string(JSON.stringify(construction))) and returned.me.cash == cash, "restart preserves funds, ownership, roof and facade")
	if failures == 0: print("PASS one-storey construction and restart 0.4.6")
	quit(failures)
