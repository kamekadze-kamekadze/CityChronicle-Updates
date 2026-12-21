extends RefCounted
const W = 15
const D = 10
const UNIT = 1000
const GATE = 140
const ENTRY = Vector2(5.5, 5.5)
static func index(x, z):
	return (int(z) + 4) * W + int(x) if x >= 0 and x < W and z >= -4 and z < 6 else -1
static func cell(i):
	return Vector2i(int(i) % W, int(i) / W - 4)
static func has(plan, x, z):
	var i = index(x, z)
	return i >= 0 and plan.tiles[i] == "1"
static func edge(plan, id):
	var s = id.split(",")
	var x = int(s[1])
	var z = int(s[2])
	return int(has(plan, x, z)) + int(has(plan, x - int(s[0] == "v"), z - int(s[0] == "h")))
static func rect(w, h):
	var bits = ""
	for i in range(W * D):
		var v = cell(i)
		bits += "1" if v.x >= mini(5, W - w) and v.x < mini(5, W - w) + w and v.y >= 6 - h else "0"
	return bits
static func check(bits, old = ""):
	if bits.length() != W * D or bits[GATE] != "1": return "Включите вход"
	for i in range(W * D):
		if bits[i] not in ["0", "1"]: return "Ошибка плана"
		if old != "" and old[i] == "1" and bits[i] != "1": return "Нельзя убрать купленную площадь"
	var todo = [GATE]
	var seen = {GATE: true}
	while not todo.is_empty():
		var v = cell(todo.pop_back())
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var j = index(v.x + d.x, v.y + d.y)
			if j >= 0 and bits[j] == "1" and not seen.has(j):
				seen[j] = true
				todo.append(j)
	if seen.size() != bits.count("1"): return "Соедините клетки с входом"
	if bits == old: return "Добавьте площадь"
	return ""
static func plan(bits):
	return {"tiles": bits, "compact": true, "edges": {}, "floor": {}, "paint": {}}
static func purchase(p, n, world, bits, expand):
	var id = str(n)
	var rec = world.estate.get(id, {})
	if expand:
		if rec.get("owner", -1) != p.id or not rec.has("tiles"): return "Нет прав"
	elif not rec.is_empty(): return "Уже куплено"
	for u in world.players.values():
		if (u.room == n or u.get("return_room", 0) == n) and u.id != p.id: return "Квартира занята"
	var old = rec.get("tiles", "")
	var error = check(bits, old)
	if error != "": return error
	var amount = (bits.count("1") - old.count("1")) * UNIT
	if p.cash < amount: return "Недостаточно денег"
	if not p.has("layouts"): p.layouts = {}
	if not p.has("plans"): p.plans = {}
	if expand:
		var updated = p.plans[id].duplicate(true)
		updated.tiles = bits
		for k in updated.edges:
			if edge(p.plans[id], k) == 1 and edge(updated, k) == 2:
				return "Не расширяйте через окно"
		p.plans[id] = updated
	else:
		p.layouts[id] = {}
		p.plans[id] = plan(bits)
	p.cash -= amount
	world.estate[id] = {"owner": p.id, "listed": false, "finish": 0, "tiles": bits}
	return "Площадь %d м² • −%d ₽" % [bits.count("1"), amount]

static func outline(p):
	var d = p.edges.duplicate()
	for i in range(W * D):
		if p.tiles[i] != "1": continue
		var v = cell(i)
		for id in ["h,%d,%d" % [v.x, v.y], "h,%d,%d" % [v.x, v.y + 1], "v,%d,%d" % [v.x, v.y], "v,%d,%d" % [v.x + 1, v.y]]:
			if edge(p, id) == 1 and not d.has(id): d[id] = "door" if id == "h,5,6" and not p.has("entry_index") else "wall"
	return d

static func bounds(plan):
	var r = Rect2i(cell(GATE), Vector2i.ONE)
	for i in range(W * D):
		if plan.tiles[i] == "1": r = r.merge(Rect2i(cell(i), Vector2i.ONE))
	return Rect2(r)
