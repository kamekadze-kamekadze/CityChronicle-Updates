extends RefCounted

# Mirrors the last released table. Never use zero-filled defaults for a broken economy table.
const BASELINE = {
	"estate": {"areas": [28, 40, 57, 74], "north": [650, 850, 1100, 1350], "center": [900, 900, 1200, 1500, 1700], "floor_step": 50, "months": 12, "resale": 80},
	"start": [0, 500, 1000], "pay": 1200, "food": 200, "rent": 900, "cook": 100,
	"soup": 60, "bread": 70, "groceries": 80, "deposit": 100, "withdraw": 100, "recover": 150,
}
const MAX_VALUE = 1000000
const MAX_FILE_BYTES = 16384

static func load_prices(path := "res://prices.json") -> Dictionary:
	var file = FileAccess.open(path, FileAccess.READ)
	if file and file.get_length() <= MAX_FILE_BYTES:
		var parser = JSON.new()
		if parser.parse(file.get_as_text()) == OK and valid(parser.data):
			return parser.data
	push_warning("Invalid economy price table; using the last published values")
	return JSON.parse_string(JSON.stringify(BASELINE))

static func valid(table) -> bool:
	if not table is Dictionary or not table.has_all(BASELINE.keys()):
		return false
	for key in table:
		if key == "checkup":
			if not whole(table[key], 0, MAX_VALUE): return false
		elif not BASELINE.has(key): return false
		elif key not in ["estate", "start"] and not whole(table[key], 1, MAX_VALUE): return false
	var estate = table.estate
	if not estate is Dictionary or estate.size() != BASELINE.estate.size() or not estate.has_all(BASELINE.estate.keys()):
		return false
	for key in ["areas", "north", "center"]:
		if not values_ok(estate[key], BASELINE.estate[key].size(), 1): return false
	if not whole(estate.floor_step, 0, MAX_VALUE) or not whole(estate.months, 1, 1200) or not whole(estate.resale, 0, 100):
		return false
	if not values_ok(table.start, BASELINE.start.size(), 0):
		return false
	return table.start[0] < table.start[1] and table.start[1] < table.start[2]

static func values_ok(values, count: int, minimum: int) -> bool:
	if not values is Array or values.size() != count: return false
	for value in values:
		if not whole(value, minimum, MAX_VALUE): return false
	return true

static func whole(value, minimum: int, maximum: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) and value >= minimum and value <= maximum and value == floor(value)
