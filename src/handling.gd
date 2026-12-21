extends RefCounted
const COUNTER = Vector3(-5.65, 1.34, -2.43)
const TABLE = Vector3(-3.85, 1.18, -1.31)
var cup = Node3D.new()
var arm = Node3D.new()
var upper
var forearm
var palm
var bite
var plate
var carrying = false
var placed = false
var pickup = false
var timer = 0.0
var start_angle = 0.0

func build(g):
	g.add_child(cup)
	cup.position = COUNTER
	g.block(cup, Vector3.ZERO, Vector3(0.226, 0.28, 0.226), "fff6dc", true)
	g.block(cup, Vector3(0, 0.144, 0), Vector3(0.189, 0.01, 0.189), "583421", true)
	for h in [ - 0.07, 0.07]:
		g.block(cup, Vector3(0, h, 0.152), Vector3(0.037, 0.037, 0.13), "fff6dc")
	g.block(cup, Vector3(0, 0, 0.21), Vector3(0.037, 0.16, 0.037), "fff6dc")
	g.add_child(arm)
	upper = g.rounded(arm, Vector3.ZERO, Vector3.ONE, "356070")
	forearm = g.rounded(arm, Vector3.ZERO, Vector3.ONE, "eac4a2")
	palm = g.rounded(arm, Vector3.ZERO, Vector3(0.14, 0.17, 0.15), "eac4a2")
	arm.hide()
	bite = g.rounded(g, Vector3.ZERO, Vector3(0.16, 0.11, 0.16), "e59742")
	bite.hide()
	plate = g.block(g, Vector3(-3.38, 1.07, -1.72), Vector3(0.5, 0.055, 0.5), "fbf5d7", true)
	plate.hide()

func segment(mesh, a, b, width):
	var direction = b - a
	mesh.position = (a + b) * 0.5
	mesh.basis = Basis(Quaternion(Vector3.UP, direction.normalized())).scaled_local(Vector3(width, direction.length() * 0.5 + 0.037, width))

func reach(actor, target):
	var shoulder = actor.get_child(3)
	actor.set_meta("character_right_target", target)
	var visual = actor.get_node_or_null("CharacterVisual")
	if visual and visual.has_modern_model():
		arm.hide()
		return
	var start = shoulder.global_position
	var elbow = (start + target) * 0.5
	var axis = start.direction_to(target)
	var bend = actor.global_basis.x * 0.45 + Vector3.DOWN
	bend = (bend - axis * bend.dot(axis)).normalized()
	elbow += bend * sqrt(maxf(0.002, 0.37 * 0.37 - start.distance_squared_to(target) * 0.25))
	upper.material_override.albedo_color = shoulder.get_child(0).material_override.albedo_color
	forearm.material_override.albedo_color = shoulder.get_child(1).material_override.albedo_color
	palm.material_override.albedo_color = forearm.material_override.albedo_color
	shoulder.hide()
	arm.show()
	segment(upper, start, elbow, 0.19)
	segment(forearm, elbow, target, 0.137)
	palm.position = target

func release(actor):
	arm.hide()
	actor.remove_meta("character_right_target")
	var visual = actor.get_node_or_null("CharacterVisual")
	if not visual or not visual.has_modern_model(): actor.get_child(3).show()
	bite.hide()
	plate.hide()

func reset(actor):
	carrying = false
	pickup = false
	placed = false
	timer = 0
	cup.position = COUNTER
	cup.rotation.y = 0
	release(actor)

func carry_point(actor):
	return actor.to_global(Vector3(0.28, 1.12, 0.54))

func tick(g, actor, dt):
	if not actor: return
	if carrying:
		cup.position = carry_point(actor)
		cup.rotation.y = actor.rotation.y + PI
		reach(actor, cup.to_global(Vector3(0, 0, 0.19)))
	if g.queue.is_empty() or not g.queue[0] in ["take_cup", "place_cup"] or g.moving(): return
	var taking = g.queue[0] == "take_cup"
	var job = g.me.get("career_045", {})
	var working = job is Dictionary and job.get("job") == "barista" and not job.get("active", {}).is_empty()
	var company_work: bool = str(g.queue.back()).begins_with("business3:work:")
	if (not g.me.shift and not working and not company_work) or g.me.place != "cafe" or ( not taking and not carrying):
		reset(actor)
		g.queue.pop_front()
		g.update_queue()
		return
	if timer == 0:
		start_angle = actor.rotation.y
		if taking: reset(actor)
	timer += dt
	var t = minf(1, timer / 1.12)
	actor.rotation.y = lerp_angle(start_angle, PI if taking else 2.52, smoothstep(0, 0.27, t))
	var hand = carry_point(actor)
	var lift = smoothstep(0.38, 0.93, t) if taking else 1 - smoothstep(0.15, 0.69, t)
	cup.position = (COUNTER if taking else TABLE).lerp(hand, lift) + Vector3.UP * 0.21 * sin(PI * lift)
	cup.rotation.y = lerp_angle(0, actor.rotation.y + PI, lift)
	var contact = smoothstep(0, 0.36, t) if taking else 1 - smoothstep(0.71, 1, t)
	var rest = actor.to_global(Vector3(0.34, 0.74, 0.05))
	reach(actor, rest.lerp(cup.to_global(Vector3(0, 0, 0.19)), contact))
	g.message.text = "Беру кофе" if taking else "Ставлю кофе на столик №3"
	g.notice_time = 2
	if t >= 1:
		carrying = taking
		placed = not taking
		if not taking: release(actor)
		timer = 0
		g.queue.pop_front()
		g.update_queue()
		g.delay = 0
