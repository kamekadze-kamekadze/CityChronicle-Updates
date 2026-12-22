extends RefCounted
## Local snapshot format. The checksum detects accidental corruption, not tampering.
const APP = "0.4.0"
const Construction = preload("res://construction_0461.gd")
const Residents = preload("res://residents.gd")
const Commercial = preload("res://commercial_0461.gd")
const Company = preload("res://business_company_0463.gd")
const NpcLife = preload("res://npc_life_047.gd")
const NpcSocial = preload("res://npc_social_047.gd")
const NpcHousing = preload("res://npc_housing_047.gd")
const NpcEmployment = preload("res://npc_employment_047.gd")
const SCHEMA = 2
const MAX_BYTES = 32 * 1024 * 1024
const MAX_INT = 9007199254740991
const CHECKSUM_PREFIX = '{"sha256":"'

static func number(value):
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value)

static func integer(value, low = 0, high = MAX_INT):
	return number(value) and value >= low and value <= high and value == int(value)

static func typed_fields(record, names, kind):
	for name in names:
		if record.has(name) and typeof(record[name]) != kind: return false
	return true

static func money_fields(record, names):
	for name in names:
		if record.has(name) and not number(record[name]): return false
	return true

static func valid_facade(value) -> bool:
	if not value is Dictionary or value.size() > 325: return false
	for key in value:
		if not key is String or key.length() > 7 or value[key] != "window": return false
		var coords: PackedStringArray = key.split(",")
		if coords.size() != 3 or coords[0] not in ["h", "v"]: return false
		if not coords[1].is_valid_int() or not coords[2].is_valid_int(): return false
		var x := int(coords[1])
		var z := int(coords[2])
		if x < 0 or x >= 15 + int(coords[0] == "v") or z < -4 or z >= 6 + int(coords[0] == "h"): return false
		if key != "%s,%d,%d" % [coords[0], x, z]: return false
	return true

static func valid(data):
	if not data is Dictionary or not integer(data.get("version"), 1, SCHEMA): return false
	if not data.get("players") is Dictionary or not data.get("estate", {}) is Dictionary: return false
	if not number(data.get("seconds")) or data.seconds < 0 or data.seconds > 100000000000.0: return false
	if not typed_fields(data, ["post", "chat"], TYPE_ARRAY): return false
	if data.has("npc_047"):
		if not NpcLife.valid(data.npc_047) or not NpcSocial.valid(data.npc_047) or not NpcHousing.valid(data.npc_047): return false
		for actor in data.npc_047.agents.values():
			if not NpcEmployment.valid_agent(actor): return false
	if data.has("fashion") or data.has("fashion_day") or data.has("boutique"):
		if not data.get("fashion") is Array or not data.get("boutique") is Array: return false
		if data.fashion.size() < Residents.COUNT or data.boutique.size() < Residents.COUNT: return false
		for i in range(Residents.COUNT):
			var wallet = data.boutique[i]
			if not wallet is Array or wallet.size() < 2 or not number(wallet[0]) or not number(wallet[1]) or not number(data.fashion[i]): return false
	var ids = {}
	for player in data.players.values():
		if not player is Dictionary or not player.get("name") is String or not player.get("place") is String or not player.get("shift") is bool: return false
		if not integer(player.get("id"), 1) or not integer(player.get("seq")) or not integer(player.get("room"), 0, 33) or not number(player.get("cash")): return false
		if player.has("company_transfer_0465"):
			var transfer = player.company_transfer_0465
			if not transfer is Dictionary or not integer(transfer.get("seq"),1,int(player.seq)) or transfer.get("state") not in ["success","declined"]: return false
			for field in ["action","detail","transaction_id"]:
				if not transfer.get(field) is String or transfer[field].length() > 180: return false
			if not transfer.action.begins_with("business3:transfer:") or transfer.action.length() > 100 or (transfer.state == "success") == transfer.transaction_id.is_empty(): return false
		if player.has("company_pickup_0463"):
			var receipt = player.company_pickup_0463
			if not receipt is Dictionary or not integer(receipt.get("employer"),1) or not integer(receipt.get("hired")) or not integer(receipt.get("minute")): return false
		var legacy_business = player.get("business_045")
		if legacy_business is Dictionary and legacy_business.has("company") and not Company.valid(legacy_business.company,legacy_business,int(player.id)): return false
		if player.has("commercial_inside") and (not integer(player.commercial_inside, 40, 44) or not Commercial.UNITS.has(int(player.commercial_inside)) or player.place != Commercial.UNITS[int(player.commercial_inside)][3]): return false
		if ids.has(int(player.id)): return false
		ids[int(player.id)] = true
		if player.has("house_floor_0461"):
			var position: Variant = player.house_floor_0461
			if not position is Dictionary or not integer(position.get("room"), 30, 33) or not integer(position.get("floor"), 0, 1): return false
		if not money_fields(player, ["savings", "age", "health", "look", "finish", "stock", "tx", "tz", "hunger", "energy", "clean", "social", "fun", "comfort", "wc"]): return false
		if not typed_fields(player, ["furniture", "plans", "layouts", "supplies", "friends", "household"], TYPE_DICTIONARY): return false
		if not typed_fields(player, ["style", "lineage"], TYPE_ARRAY): return false
		if not money_fields(player.get("supplies", {}), player.get("supplies", {}).keys()): return false
		for address in player.get("layouts", {}).values():
			if not address is Dictionary: return false
			for placement in address.values():
				if not placement is Array or placement.size() not in [0, 3]: return false
				if not placement.is_empty() and (not number(placement[0]) or not number(placement[1]) or not integer(placement[2], 0, 3)): return false
		for field in ["plans", "friends"]:
			for entry in player.get(field, {}).values():
				if not entry is Dictionary: return false
		if player.has("household"):
			var family = player.household
			if not family.get("other") is Dictionary or not typed_fields(family, ["children", "memory"], TYPE_ARRAY): return false
			if not money_fields(family, ["fund", "stage", "day", "due", "due_birth"]) or not money_fields(family.other, ["cash", "savings", "age", "health", "hunger"]): return false
			if not typed_fields(family.other, ["name"], TYPE_STRING): return false
			for child in family.get("children", []):
				if not child is Dictionary or not child.get("name") is String or not money_fields(child, ["born", "look", "health", "grade"]): return false
	for address in data.get("estate", {}):
		var rec = data.estate[address]
		if not rec is Dictionary or not rec.get("lease", {}) is Dictionary: return false
		if not integer(rec.get("construction_revision", 0)): return false
		if rec.has("sale_asking") and (not integer(rec.sale_asking, 1) or not integer(rec.get("sale_revision"), 1)): return false
		if not valid_facade(rec.get("facade_openings", {})) or not valid_facade(rec.get("upper_facade_openings", {})): return false
		if not Construction.valid_record(rec): return false
		if rec.has("owner") and (not integer(rec.owner, 1) or not ids.has(int(rec.owner))): return false
		if str(address).is_valid_int() and Commercial.UNITS.has(int(address)) and not Commercial.valid_record(rec, ids): return false
		if not typed_fields(rec, ["extras"], TYPE_DICTIONARY) or not typed_fields(rec, ["tiles"], TYPE_STRING): return false
		if not money_fields(rec, ["spent", "finish"]) or not money_fields(rec.get("lease", {}), ["rate", "next", "paid"]): return false
	if data.version == SCHEMA:
		var meta = data.get("_save")
		if not meta is Dictionary or not guid(meta.get("id")) or not guid(meta.get("epoch")): return false
		for field in ["created_at", "saved_at", "revision"]:
			if not integer(meta.get(field), 1 if field == "revision" else 0): return false
		if not meta.get("created_by") is String or not meta.get("saved_by") is String or not typed_fields(meta, ["restored"], TYPE_BOOL): return false
	return true

static func guid(value):
	return value is String and value.length() == 32 and value.is_valid_hex_number(false)

static func token():
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func decode(bytes):
	if bytes.is_empty() or bytes.size() > MAX_BYTES: return {"status": "corrupt"}
	var text = bytes.get_string_from_utf8()
	var json = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary: return {"status": "corrupt"}
	var data = json.data
	var schema = data.get("version")
	if integer(schema, SCHEMA + 1): return {"status": "future"}
	if schema == SCHEMA:
		var start = CHECKSUM_PREFIX.length()
		if not text.begins_with(CHECKSUM_PREFIX) or text.substr(start + 64, 2) != '",':
			return {"status": "corrupt"}
		if ("{" + text.substr(start + 66)).sha256_text() != text.substr(start, 64): return {"status": "corrupt"}
		data.erase("sha256")
	if not valid(data): return {"status": "corrupt"}
	return {"status": "ok", "world": data}

static func digest(bytes):
	var state = HashingContext.new()
	state.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty(): state.update(bytes)
	return state.finish().hex_encode()

static func read(path):
	if not FileAccess.file_exists(path):
		return {"status": "io" if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)) else "missing"}
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return {"status": "io"}
	var length = file.get_length()
	if length > MAX_BYTES: return {"status": "corrupt"}
	var bytes = file.get_buffer(length)
	if bytes.size() != length: return {"status": "io"}
	var result = decode(bytes)
	result.bytes = bytes
	return result

static func metadata(data, previous, now, restoring = false, legacy = false):
	var source = data.get("_save", {}) if data.get("version") == SCHEMA else {}
	var head = previous.get("_save", {}) if previous.get("version") == SCHEMA else {}
	# Dictionary.get defaults are evaluated eagerly: do not generate unused
	# cryptographic IDs on every normal periodic snapshot.
	var id = head.get("id", source.get("id"))
	var epoch = head.get("epoch", source.get("epoch"))
	if id == null: id = token()
	if restoring or epoch == null: epoch = token()
	return {
		"id": id,
		"epoch": epoch,
		"revision": maxi(int(source.get("revision", 0)), int(head.get("revision", 0))) + 1,
		"created_at": source.get("created_at", head.get("created_at", 0 if legacy else now)),
		"created_by": source.get("created_by", head.get("created_by", "unknown-v1" if legacy else APP)),
		"saved_at": now, "saved_by": APP,
		"restored": restoring or source.get("restored", false) or head.get("restored", false)
	}

static func encode(data, meta, timings: Dictionary = {}):
	# Shallow copy avoids re-copying all players on a periodic save. The host is synchronous.
	var started := Time.get_ticks_usec()
	var value = data.duplicate()
	value.version = SCHEMA
	value._save = meta
	# A legacy unknown field with this spelling must never be silently discarded.
	if value.has("sha256") or (data.version == 1 and data.has("_save")) or not valid(value): return PackedByteArray()
	timings.save_validation = int(timings.get("save_validation",0)) + Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	var payload = JSON.stringify(value, "", true, true)
	timings.save_serialize = Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	var checksum: String = payload.sha256_text()
	timings.save_checksum = Time.get_ticks_usec() - started
	return (CHECKSUM_PREFIX + checksum + '",' + payload.substr(1)).to_utf8_buffer()
