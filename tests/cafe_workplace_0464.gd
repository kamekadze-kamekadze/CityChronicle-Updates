extends SceneTree

const Workplace = preload("res://cafe_workplace_0464.gd")
const Company = preload("res://business_company_0463.gd")
const Workforce = preload("res://workforce_0463.gd")
const Visual = preload("res://coffee_shift_visual_0463.gd")
const LOOK = {"look": 1, "style": [0,0,0,2,1,0,0], "age": 23}
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failed = true
		push_error("FAIL " + label)

func run() -> void:
	var world := {"estate": {}, "players": {}}
	check(Workplace.snapshot(world, 790, []).public_anna, "Anna has a role in the city-operated cafe")
	var owner := {"id":1,"place":"park","business_045":{"commercial_unit":41,"sale_day":-1,"stock":true,"staff":0,"income":0,"expenses":0,"history":[]}}
	world.players.owner = owner
	world.estate["41"] = {"owner":1}
	var c := Company.materialize(owner, owner.business_045)
	c.units = 1
	c.balance = 1100
	var hiring = Workforce.apply(owner, c, ["business3","hire_npc","2"], 700, world)
	check(c.staffing.contract.get("id") == 2, "actually signed Denis's contract: " + hiring)
	var shift := Workplace.snapshot(world,790,[])
	check(not shift.public_anna and shift.worker.get("id") == 2 and shift.worker.get("name") == "Денис Заречный", "private branch selects real hire and removes city employee")
	check(shift.worker.get("style") == LOOK.style and shift.worker.get("look") == LOOK.look, "profile is the same as in hiring")
	check(Workplace.snapshot(world,1190,[]).worker.is_empty(), "inactive shift does not present a worker")
	check(Workplace.snapshot(world,790,[],false).worker.is_empty(), "skip invisible NPC projection for another location")
	var now := int(c.staffing.contract.start)
	var arriving: Dictionary = Workplace.snapshot(world,now,[]).worker
	check(arriving.get("arriving", false), "first shift minutes carry a real arrival state")
	var first_scene := Node3D.new()
	root.add_child(first_scene)
	var actor := Visual.new()
	actor.sync(first_scene,"cafe",arriving,null)
	check(is_instance_valid(actor.actor) and actor.actor.position.is_equal_approx(Visual.STAFF_ENTRY), "arrival starts out of the way beside the counter")
	for n in range(60): actor.tick(1.0/60)
	check(is_instance_valid(actor.actor) and actor.actor.position.is_equal_approx(Visual.STATION), "employee walks to their actual station")
	actor.sync(first_scene,"cafe",shift.worker,null)
	var id := actor.actor.get_instance_id() if is_instance_valid(actor.actor) else -1
	check(id > 0 and actor.visual.look.hair_shape == 0 and actor.visual.look.uniform == "barista", "candidate reaches the real visual rig wearing uniform")
	actor.sync(first_scene,"cafe",Workplace.snapshot(world,791,[]).worker,null)
	check(is_instance_valid(actor.actor) and actor.actor.get_instance_id() == id, "snapshots do not duplicate actor")
	Workforce.apply(owner, c, ["business3","fire"], 792, world)
	var vacancy := Workplace.snapshot(world,792,[])
	check(not vacancy.public_anna and vacancy.worker.is_empty(), "private unstaffed business is actually empty")
	actor.sync(first_scene,"cafe",vacancy.worker,null)
	for n in range(120): actor.tick(1.0/60)
	await process_frame
	check(first_scene.get_child_count() == 0, "fired worker leaves; prop and actor cleaned")
	Workforce.apply(owner, c, ["business3","hire_npc","3"],793,world)
	var sophia := Workplace.snapshot(world,793,[])
	actor.sync(first_scene,"cafe",sophia.worker,null)
	check(actor.employee == 3 and actor.actor.get_instance_id() != id and actor.visual.look.hair_shape == 2, "replacement uses Sophia's distinct actual visual")
	actor.clear()
	var player_contract: Dictionary = c.staffing.contract.duplicate(true)
	player_contract.kind = "player"
	player_contract.id = 9
	player_contract.name = "Реальный игрок"
	c.staffing.contract = player_contract
	var player := {"id":9,"place":"cafe","name":"Реальный игрок"}
	world.players.worker = player
	var active_player := Workplace.snapshot(world,794,[player])
	check(active_player.worker.is_empty() and not active_player.public_anna and active_player.player_id == 9,"actual player stays in ordinary player channel; no cosmetic NPC")
	check(Workplace.snapshot(world,794,[]).player_id == 0,"offline employee doesn't spawn")
	player.place = "home"
	check(Workplace.snapshot(world,794,[player]).player_id == 0,"different location does not create a duplicate")
	first_scene.queue_free()
	await process_frame
	if not failed: print("PASS cafe workplace authority, profile identity, uniform, shift, dismissal, replacement and real players")
	quit(1 if failed else 0)
