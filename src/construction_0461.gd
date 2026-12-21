extends RefCounted
## Persisted upper floor format for the existing lot grid, not a separate property registry.
const Lots = preload("res://lots.gd")
const FLOOR_HEIGHT := 2.6
const STEP_COST := 1500
const STEPS := 5

static func mask_valid(bits: Variant) -> bool:
	return bits is String and bits.length() == Lots.W * Lots.D and bits.count("0") + bits.count("1") == bits.length()

static func route(stair_csv: Variant) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not stair_csv is String or stair_csv.length() > STEPS * 4 - 1: return result
	var parts: PackedStringArray = stair_csv.split(",")
	if parts.size() != STEPS: return result
	var previous := Vector2i.ZERO
	var turns := 0
	for part in parts:
		if not part.is_valid_int() or part.length() > 3: return []
		var index := int(part)
		if index < 0 or index >= Lots.W * Lots.D or str(index) != part: return []
		var next: Vector2i = Lots.cell(index)
		if not result.is_empty():
			if next in result: return []
			var step: Vector2i = next - result.back()
			if absi(step.x) + absi(step.y) != 1: return []
			if previous != Vector2i.ZERO and step != previous: turns += 1
			if turns > 1: return []
			previous = step
		result.append(next)
	return result

static func reserved(stair_csv: Variant) -> Array[Vector2i]:
	return route(stair_csv)

static func edge_between(a: Vector2i, b: Vector2i) -> String:
	return "%s,%d,%d" % ["h" if a.x == b.x else "v", maxi(a.x, b.x), maxi(a.y, b.y)]

static func connected(bits: String, start: Vector2i, edges: Dictionary = {}) -> Dictionary:
	var seen := {}
	var first: int = Lots.index(start.x, start.y)
	if first < 0 or bits[first] != "1": return seen
	seen[start] = true
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for side in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + side
			var index: int = Lots.index(next.x, next.y)
			if index < 0 or bits[index] != "1" or seen.has(next): continue
			if edges.get(edge_between(cell, next), "remove") not in ["remove", "door"]: continue
			seen[next] = true
			queue.append(next)
	return seen

static func shape_error(lower: Variant, upper: Variant, stair_csv: Variant) -> String:
	if not mask_valid(lower) or not mask_valid(upper): return "Проверьте план этажей"
	var path := route(stair_csv)
	if path.is_empty(): return "Укажите прямую или угловую лестницу с двумя площадками"
	for i in upper.length():
		if upper[i] == "1" and lower[i] != "1": return "Для перекрытия нужна опора первого этажа"
	for step in path:
		if not Lots.has({"tiles": lower}, step.x, step.y): return "Лестнице нужна опора первого этажа"
	if path.has(Lots.cell(Lots.GATE)): return "Освободите вход в дом"
	if not Lots.has({"tiles": upper}, path.back().x, path.back().y): return "Добавьте площадку второго этажа"
	# First tile is the approach at the foot, last tile is the full slab at the
	# upper landing; the three middle cells form the inter-floor opening.
	for step in path.slice(1, STEPS - 1):
		if Lots.has({"tiles": upper}, step.x, step.y): return "Оставьте проём над лестницей"
	if upper.count("1") < 2: return "Добавьте помещение рядом с площадкой второго этажа"
	if connected(upper, path.back()).size() != upper.count("1"): return "Соедините второй этаж с лестницей"
	return ""

static func check(lower_plan: Dictionary, upper_mask: Variant, stair_csv: Variant, lower_layout: Dictionary = {}, upper_layout: Dictionary = {}) -> String:
	var lower: Variant = lower_plan.get("tiles", "")
	var error := shape_error(lower, upper_mask, stair_csv)
	if not error.is_empty(): return error
	var path := route(stair_csv)
	var edges: Dictionary = lower_plan.get("edges", {})
	for i in range(STEPS - 1):
		if edges.get(edge_between(path[i], path[i + 1]), "remove") != "remove": return "Уберите перегородку на линии лестницы"
	if not connected(lower, Lots.cell(Lots.GATE), edges).has(path.front()): return "Оставьте проход от входа к лестнице"
	if lower_layout.is_empty() and upper_layout.is_empty(): return ""
	# Load at call time to avoid a static Housing → Market → Interior → Housing dependency.
	var interior = load("res://interior.gd")
	var upper_plan := plan_upper(upper_mask, stair_csv)
	for pair in [[lower_layout, lower_plan], [upper_layout, upper_plan]]:
		for key in pair[0]:
			var placement: Variant = pair[0][key]
			if placement is Array and placement.is_empty(): continue
			if not interior.product(key) or not placement is Array or placement.size() != 3: return "Проверьте расстановку мебели"
			var box: Rect2 = interior.bounds(key, placement, pair[1]).grow(0.04)
			for tile in path:
				if box.intersects(Rect2(Vector2(tile), Vector2.ONE)): return "Уберите мебель с лестницы и площадок"
	return ""

static func price(upper_mask: String, old_mask: String = "") -> int:
	if not mask_valid(upper_mask) or (not old_mask.is_empty() and not mask_valid(old_mask)): return 0
	return maxi(0, upper_mask.count("1") - old_mask.count("1")) * Lots.UNIT + (STEP_COST if old_mask.is_empty() else 0)

static func plan_upper(upper_mask: String, stair_csv: String) -> Dictionary:
	var plan: Dictionary = Lots.plan(upper_mask)
	var path := route(stair_csv)
	if path.is_empty(): return plan
	var landing: Vector2i = path.back()
	plan.entry_index = Lots.index(landing.x, landing.y)
	plan.stair = stair_csv
	return plan

static func valid_record(record: Dictionary) -> bool:
	if not record.has("upper_tiles") and not record.has("stair"): return true
	return (
		record.get("land", false) == true and record.get("upper", false) == true
		and shape_error(record.get("tiles"), record.get("upper_tiles"), record.get("stair")).is_empty()
	)
