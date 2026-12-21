extends SceneTree
const Market = preload("res://property_market.gd")
const Lots = preload("res://lots.gd")
const Shell = preload("res://cottage_shell_046.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var p := {"id": 15, "cash": 20000, "room": 0}
	var world := {"estate": {"30": {"owner": 15, "land": true, "tiles": Lots.rect(4, 5), "extras": {}, "spent": 0, "listed": false}}, "players": {}}
	var rec: Dictionary = world.estate["30"]
	if not Market.PRICES.has("roof_shed") or not Market.PRICES.has("facade_brick"):
		print("FAIL new finishes are absent from the lot catalogue")
		quit(1)
		return
	var before: int = p.cash
	Market.build(p, 30, world, "roof_shed", "")
	Market.build(p, 30, world, "facade_brick", "")
	var parent := Node3D.new()
	root.add_child(parent)
	Shell.add(parent, rec, "cab9a6")
	var model := parent.get_node_or_null("FootprintShell")
	var rendered: bool = model != null and model.get_meta("roof_style", "") == "roof_shed" and model.get_meta("facade_style", "") == "facade_brick"
	Market.build(p, 30, world, "roof", "")
	Market.build(p, 30, world, "facade_wood", "")
	var cost: int = Market.PRICES.roof_shed + Market.PRICES.facade_brick + Market.PRICES.roof + Market.PRICES.facade_wood
	if not rendered or rec.extras.has("roof_shed") or rec.extras.has("facade_brick") or p.cash != before - cost:
		print("FAIL consistent signed-off catalogue price, replacement, or shell appearance")
		quit(1)
		return
	print("PASS original roof/facade finish, replacement and authoritative price")
	quit(0)
