extends RefCounted
const Life = preload("res://life.gd")
const TARGET = {"cook": "stove", "soup": "stove", "tidy": "rug", "open": "fridge", "snack": "fridge", "wash": "bath", "toilet": "wc", "watch": "tv", "make": "bed", "nap": "bed", "food": "table", "shift": "anna", "talk": "anna"}
var start = Vector3.ZERO
var facing = 0.0
var action = ""
var elapsed = 0.0
var duration = 0.0

func begin(g, a):
	if not TARGET.has(a): return
	if a == "food" and g.people[g.me.id].position.distance_to(Vector3(-4, 0.1, - 0.5)) > 0.65: return
	if g.me.msg in ["Холодильник полон", "Недостаточно денег", "Нет еды. Приготовьте ужин", "Сначала снимите квартиру", "Действие недоступно"]: return
	action = a
	start = g.people[g.me.id].position
	facing = g.people[g.me.id].rotation.y
	elapsed = 0.0
	duration = 3.5 if a in ["wash", "toilet"] else (2.5 if a in ["cook", "soup", "tidy", "food", "snack"] else 1.15)

func animate(g, actor, dt):
	if not action or not actor: return
	elapsed += dt
	var d = g.district
	var t = clampf(elapsed / duration, 0, 1)
	var power = minf(1, minf(t, 1 - t) * 5)
	var direction = Life.SPOTS[TARGET[action]][1] - actor.position
	actor.rotation.y = 0 if action == "tidy" else atan2(direction.x, direction.z)
	var left = actor.get_child(1)
	var right = actor.get_child(3)
	var beat = sin(elapsed * 8)
	left.rotation.x = - 0.75 * power
	right.rotation.x = - (1.2 + beat * 0.32) * power
	if action in ["cook", "soup"]:
		right.rotation.z = ( - 0.54 + 0.3 * cos(elapsed * 8)) * power
		d.spoon.visible = t < 1
		d.spoon.position = Vector3(2.95 + 0.075 * beat, 1.38, - 0.65 + 0.13 * cos(elapsed * 8))
		d.spoon.rotation.z = -1.06 + 0.14 * beat
		g.handling.reach(actor, d.spoon.to_global(Vector3(0, 0.29, 0)))
		var center = Vector3(2.76, 1.5, - 0.65)
		for i in range(d.steam.size()):
			var puff = d.steam[i]
			var u = fmod(elapsed * 1.1 + i * 0.125, 1)
			puff.visible = t < 1
			puff.position = center + Vector3(0.14 * sin(5 * u + i), u, 0.12 * cos(5 * u + i))
			puff.scale = Vector3.ONE * (0.045 + u * 0.15) * power
	elif action in ["wash", "toilet"]:
		var shower = action == "wash"
		var progress = smoothstep(0, 0.23, t) * (1 - smoothstep(0.77, 1, t))
		var inside = smoothstep(0.22, 0.33, t) * (1 - smoothstep(0.67, 0.78, t))
		var target = Vector3(4.26, 0.35, -3.98) if shower else Vector3(5.17, 0.1, -3.44)
		actor.position = start.lerp(target, progress)
		actor.rotation.y = lerp_angle(facing, PI, smoothstep(0, 0.09, t))
		actor.rotation.y = lerp_angle(actor.rotation.y, 0, smoothstep(0.13, 0.28, t))
		var walk = sin(PI * progress) * sin(t * 44) * 0.46
		for i in [0, 2]:
			var leg = actor.get_child(i)
			leg.rotation.x = walk * (1 if i == 0 else -1)
			if not shower:
				leg.rotation.x -= 1.52 * inside
				leg.get_child(1).rotation.x = 1.52 * inside
		if not shower:
			actor.position.z -= 0.53 * inside
			actor.position.y += 0.055 * inside
			left.rotation.x = - 0.8 * inside
			right.rotation.x = - 0.8 * inside
		else:
			water(d, inside, left, right, beat)
	elif action == "food":
		g.handling.plate.visible = true
		var lift = sin(PI * fmod(t * 2, 1.0))
		g.handling.bite.visible = lift > 0.08
		g.handling.bite.position = Vector3(-3.56, 1.15, -1.28).lerp(actor.to_global(Vector3(0, 1.43, 0.29)), lift)
		g.handling.reach(actor, g.handling.bite.position)
	elif action == "tidy":
		d.vacuum.visible = t < 1
		d.vacuum.position = actor.position + Vector3(0.33, 0.1, 0.63 + 0.25 * beat)
		g.handling.reach(actor, d.vacuum.to_global(Vector3(0, 1, - 0.52)))
	elif action in ["snack", "open"]:
		d.cupboard.rotation.y = -1.25 * power
		var handle = d.cupboard.to_global(Vector3(0.92, 0.8, 0.08))
		if action == "snack" and t > 0.25:
			var lift = smoothstep(0.25, 0.64, t)
			g.handling.bite.visible = t < 0.83
			handle = Vector3(3, 1.21, -3.38).lerp(actor.to_global(Vector3(0, 1.44, 0.27)), lift)
			g.handling.bite.position = handle
		g.handling.reach(actor, handle)
	elif action == "watch":
		d.screen_mesh.material_override.albedo_color = Color("539baa").lerp(Color("ffeeac"), power * (0.7 + 0.3 * beat))
	elif action in ["talk", "shift"]:
		right.rotation.x = -2.6 * power
		right.rotation.z = 0.5 * beat * power
	elif action == "make":
		var corner = Vector3(6.65 + 0.7 * t, 1.1, -2.07)
		g.handling.reach(actor, corner)
		d.covers.position.y = 0.94 + 0.18 * sin(PI * t)
	elif action == "nap":
		actor.rotation.y = 0
		actor.position = start.lerp(Vector3(7, 0.37, -2.03), power)
		for i in [0, 2]:
			actor.get_child(i).rotation.x = -1.48 * power
			actor.get_child(i).get_child(1).rotation.x = 1.48 * power
	if t >= 1:
		g.handling.release(actor)
		action = ""
		right.rotation = Vector3.ZERO
		left.rotation = Vector3.ZERO
		g.posture(actor)
		g.delay = 0

func water(d, power, left, right, beat):
	left.rotation.x = - (2.4 + 0.3 * beat) * power
	right.rotation.x = - (2.4 - 0.3 * beat) * power
	for i in range(d.drops.size()):
		var drop = d.drops[i]
		drop.visible = power > 0.15
		drop.position = Vector3(4.26 + 0.23 * sin(i * 4), 2.56 - fmod(i * 0.25 + elapsed * 3, 2.17), -4.12 + 0.24 * cos(i * 4))
