extends RefCounted
const Telemetry = preload("res://perf/performance_monitor.gd")
const Fashion = preload("res://fashion.gd")
const Housing = preload("res://housing.gd")
const City = preload("res://city.gd")
const Business = preload("res://business_045.gd")
const Company = preload("res://business_company_0463.gd")
const Commercial = preload("res://commercial_0461.gd")
const CafeWorkplace = preload("res://cafe_workplace_0464.gd")
const Bank = preload("res://bank_045.gd")
const Career = preload("res://career_045.gd")
const Life = preload("res://life.gd")
const NpcLife = preload("res://npc_life_047.gd")
const NpcRoutes = preload("res://npc_routes_047.gd")
const NpcSocial = preload("res://npc_social_047.gd")
const NpcHousing = preload("res://npc_housing_047.gd")
const NpcEmployment = preload("res://npc_employment_047.gd")
const Workforce = preload("res://workforce_0463.gd")
var npc_routes := NpcRoutes.new()

var labor_market = preload("res://labor_045.gd").new()
var community = preload("res://community.gd").new()
var listener = TCPServer.new()
var clients = []
var online = {}
var votes = {}
var prices = preload("res://price_config.gd").load_prices()
var world = {"players": {}, "seconds": 0.0, "version": 1}
var code = Crypto.new().generate_random_bytes(4).hex_encode()
var owner = ""
var interval = 0.0
var snapshot = 0.0
var dirty = false
const PATH = "user://quarter.json"
const BACKUP_COUNT = 6
const BEFORE_PATH = "user://before.json"

const Save = preload("res://world_save.gd")
const AutoSave = preload("res://autosave_worker_0485.gd")
const LAST_PATH = "user://quarter-last-good.json"
const LEGACY_PATH = "user://quarter-v1.json"
const ARCHIVE_PREFIX = "quarter-recovery-"
const ARCHIVE_LIMIT = 6
var saved_at := 0
var save_error := ""
var loaded_primary := false
var primary_uncertain := false
# These snapshots have already passed decode. The fast path still re-reads
# and compares the exact bytes, so external changes cannot bypass validation.
var committed_bytes := PackedByteArray()
var committed_meta := {}
var reserved_bytes := PackedByteArray()
var autosave_thread: Thread
var autosave_pending := false
var autosave_diagnostics := {"active":0,"queued":0,"coalesced":0,"errors":0,"completed":0,"save_snapshot":0,"save_main_thread_wait":0,"location_submitted":0,"location_completed":0,"location_errors":0,"location_prepare_us":0,"location_worker_us":0,"domestic_submitted":0,"domestic_completed":0,"domestic_errors":0,"domestic_prepare_us":0,"domestic_worker_us":0}
var autosave_requested_at := 0
# Explicitly enabled by the local single-player entry point only. Network
# hosts retain their original synchronous transactional protocol.
var async_location_commands := false
# In local mode the existing durable command gate also covers audited domestic
# interactions. Network/relay protocols and financial APIs remain unchanged.
var pending_location_commit: Dictionary = {}
var rejected_location_seq: Variant = null
var deferred_location_dt := 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and autosave_thread != null:
		autosave_thread.wait_to_finish()

func request_autosave() -> bool:
	var started := Time.get_ticks_usec()
	if primary_uncertain: return false
	_poll_autosave()
	if primary_uncertain: return false
	if autosave_thread != null:
		autosave_pending = true
		autosave_diagnostics.queued = 1
		autosave_diagnostics.coalesced += 1
		return true
	autosave_pending = false
	autosave_diagnostics.queued = 0
	if committed_bytes.is_empty() or committed_meta.is_empty(): return save()
	var snapshot_started := Telemetry.span_start()
	var copy: Dictionary = world.duplicate(true)
	Telemetry.span_end(&"save_snapshot",snapshot_started)
	return _start_snapshot_worker(copy, started)

# The caller must own a detached snapshot; the worker never reads live world data.
func _start_snapshot_worker(copy: Dictionary, started: int) -> bool:
	var previous := {"version":Save.SCHEMA,"_save":committed_meta}
	var meta: Dictionary = Save.metadata(copy, previous, int(Time.get_unix_time_from_system()))
	var path := ProjectSettings.globalize_path(PATH)
	var backup := ProjectSettings.globalize_path(LAST_PATH)
	autosave_diagnostics.save_snapshot = Time.get_ticks_usec() - started
	autosave_thread = Thread.new()
	autosave_requested_at = Time.get_ticks_usec()
	var error := autosave_thread.start(AutoSave.run.bind(copy,meta,committed_bytes,reserved_bytes,path,backup), Thread.PRIORITY_LOW)
	if error != OK:
		autosave_thread = null
		if pending_location_commit.is_empty(): autosave_diagnostics.errors += 1
		else: autosave_diagnostics[pending_location_commit.get("kind","location") + "_errors"] += 1
		save_error = "Не удалось запланировать автосохранение. Сохраните мир вручную."
		return false
	autosave_diagnostics.active = 1
	return true

func _poll_autosave() -> void:
	if autosave_thread != null and not autosave_thread.is_alive(): _join_autosave()

func _join_autosave() -> void:
	if autosave_thread == null: return
	var t := Time.get_ticks_usec()
	var wait_started := Telemetry.span_start()
	var result: Dictionary = autosave_thread.wait_to_finish()
	autosave_diagnostics.save_main_thread_wait = Time.get_ticks_usec() - t
	Telemetry.span_end(&"save_main_thread_wait",wait_started)
	autosave_diagnostics.job_elapsed_us = Time.get_ticks_usec() - autosave_requested_at
	autosave_thread = null
	autosave_diagnostics.active = 0
	autosave_diagnostics.merge(result.timings_us,true)
	if result.has("reserved"): reserved_bytes = result.reserved
	var command := pending_location_commit
	pending_location_commit = {}
	if not result.ok:
		dirty = bool(command.get("was_dirty", true))
		if not command.is_empty(): rejected_location_seq = command.seq
		save_error = result.error
		primary_uncertain = result.uncertain or primary_uncertain
		if command.is_empty(): autosave_diagnostics.errors += 1
		else: autosave_diagnostics[command.get("kind","location") + "_errors"] += 1
		return
	var meta: Dictionary = result.meta
	if not command.is_empty():
		# The staged location command is the only mutating work while this
		# writer is active. It is now durable; publish it atomically to gameplay.
		world = command.world
		history = command.history
		dirty = false
	# Ordinary periodic saves never swap the live world for their older snapshot.
	world.version = Save.SCHEMA
	world._save = meta
	saved_at = int(meta.saved_at)
	loaded_primary = true
	committed_meta = meta.duplicate()
	committed_bytes = result.bytes
	save_error = ""
	if command.is_empty():
		autosave_diagnostics.completed += 1
	else:
		var kind: String = command.get("kind","location")
		autosave_diagnostics[kind + "_completed"] += 1
		autosave_diagnostics[kind + "_worker_us"] = int(result.timings_us.get("save_total",0))



static func backup_path(slot):
	if slot < BACKUP_COUNT: return "user://backup%d.json" % slot
	if slot == BACKUP_COUNT: return BEFORE_PATH
	if slot == BACKUP_COUNT + 1: return LAST_PATH
	return LEGACY_PATH

static func valid_world(data):
	return Save.valid(data)

static func parse_save(bytes):
	return Save.decode(bytes).get("world")

func start(key, lan = true):
	_join_autosave()
	autosave_pending = false
	owner = key
	loaded_primary = false
	primary_uncertain = false
	committed_bytes.clear()
	committed_meta.clear()
	reserved_bytes.clear()
	var entry = Save.read(PATH)
	match entry.status:
		"future": return "Сохранение создано в более новой версии игры. Файл не изменён."
		"ok":
			world = entry.world
			loaded_primary = true
			if world.version == 1:
				if not save(): return "Не удалось обновить формат. Исходный мир не изменён."
			else:
				saved_at = int(world._save.saved_at)
				committed_meta = world._save.duplicate()
				committed_bytes = entry.bytes
		"missing":
			for slot in range(BACKUP_COUNT + 3):
				if FileAccess.file_exists(backup_path(slot)):
					return "Файл мира отсутствует. Проверьте резервные копии в меню"
			if FileAccess.file_exists(PATH + ".tmp") or archive_count() > 0:
				return "Есть следы прежнего мира. Новый мир не создан."
		_:
			return "Ошибка чтения сохранения. Проверьте резервные копии в меню."
	if not world.has("estate"): world.estate = {}
	if lan and listener.listen(8787, "0.0.0.0") != OK: return "Не удалось открыть порт 8787"
	prepare_living_city()
	return ""

func prepare_living_city() -> void:
	var minute := Commercial.minute(world)
	# Preserve any already-persisted wardrobe and original resident wallet.
	if not world.has("fashion"): Fashion.shop(world, Residents.COUNT, int(minute / 1440))
	if NpcLife.ensure(world,minute,Residents.COUNT,not loaded_primary and world.players.is_empty()): dirty = true
	if NpcHousing.reconcile(world,minute): dirty = true

func npc_trip_minutes(from: String, target: String, resident_id: int, from_room := 0, to_room := 0, from_slot := -1, to_slot := -1) -> int:
	return npc_routes.duration(from,target,roads,resident_id,from_room,to_room,from_slot,to_slot)

func living_city_step(minute: int) -> void:
	var perf_started := Telemetry.span_start()
	_living_city_profiled(minute)
	Telemetry.span_end(&"npc_ai", perf_started)

func _living_city_profiled(minute: int) -> void:
	var now := Time.get_ticks_msec()
	var connected: Array = []
	for key in online:
		if (key == owner or int(online[key]) >= now) and world.players.has(key): connected.append(int(world.players[key].id))
	var context := Company.npc_context(world,minute,connected)
	context.route_minutes_for = npc_trip_minutes
	context.route_capacity = npc_trip_minutes
	context.prices = prices
	if CafeWorkplace.operator_id_at(world.estate,minute) > 0: context.work_closed = ["cafe"]
	context.cafe_preferences = func(id: int, employer: int): return NpcSocial.cafe_modifier(world,id,employer)
	context.event = func(kind: String, actor: Dictionary, game_minute: int, amount: int):
		NpcSocial.record_life(world,kind,actor,game_minute,amount)
		if kind == "wage": NpcEmployment.record_work(actor,game_minute)
	NpcHousing.reconcile(world,minute)
	var recruitment_epoch := int(minute / 15)
	if int(world.npc_047.get("recruitment_epoch",-1)) < recruitment_epoch:
		world.npc_047.recruitment_epoch = recruitment_epoch
		Workforce.advance_resident_recruitment(world,minute)
	var positions := {}
	var pending_applicants := {}
	for player in world.players.values():
		if not Workforce.available(player,world,minute): continue
		var staffing := Workforce.state_for(Workforce.company_for(player))
		var current: Dictionary = staffing.get("contract",{})
		if current.get("kind") == "resident":
			positions[str(int(current.id)-1000)] = {"owner":int(player.id),"contract":current}
		if not staffing.get("vacancy",false): continue
		for id in staffing.get("resident_applicants",{}): pending_applicants[str(int(id)-1000)] = true
		var offer: Dictionary = staffing.get("resident_offer",{})
		if not offer.is_empty(): pending_applicants[str(int(offer.candidate)-1000)] = true
	context.resident_contracts = positions
	context.resident_applicants = pending_applicants
	NpcEmployment.tick(world,minute,context)
	# Pure city progress follows the existing periodic autosave. Network reads
	# do not force a disk commit for every simulation tick. Purchases below
	# still commit atomically before reporting any business revenue.
	NpcLife.step(world,minute,context)
	NpcSocial.tick(world,minute)

func living_agent_near(player: Dictionary, id: int) -> bool:
	if (player.get("place","") == "home" and int(player.get("room",0)) > 0) or player.has("commercial_inside"): return false
	var agent: Dictionary = world.get("npc_047",{}).get("agents",{}).get(str(id),{})
	if agent.is_empty() or agent.get("is_inside",false) or agent.get("task","") == "household": return false
	var owner_place := str(player.get("place",""))
	var fallback = City.PLACES.get(owner_place,["",Vector2.INF])[1]
	var center := Vector2(float(player.get("tx", fallback.x * 4)),float(player.get("tz",fallback.y * 4))) / 4.0
	var point: Vector2 = npc_routes.position(agent,480.0 + world.seconds * 0.8,roads)
	return center.is_finite() and point.is_finite() and center.distance_squared_to(point) <= 3.5 * 3.5

static func archive_count():
	var count = 0
	for name in DirAccess.get_files_at(ProjectSettings.globalize_path("user://")):
		if name.begins_with(ARCHIVE_PREFIX) and name.ends_with(".json"): count += 1
	return count

func archive_original(bytes):
	var count = 0
	for name in DirAccess.get_files_at(ProjectSettings.globalize_path("user://")):
		if not name.begins_with(ARCHIVE_PREFIX) or not name.ends_with(".json"): continue
		count += 1
		var file = FileAccess.open("user://" + name, FileAccess.READ)
		if file and file.get_length() == bytes.size() and file.get_buffer(bytes.size()) == bytes: return true
	return count < ARCHIVE_LIMIT and write_world_file("user://" + ARCHIVE_PREFIX + Save.token() + ".json", bytes)

func restore_backup(data, key):
	_join_autosave()
	autosave_pending = false
	if key.is_empty() or not valid_world(data) or not data.players.has(key):
		return "Копия мира недоступна"
	if not online.is_empty() or listener.is_listening() or not clients.is_empty():
		return "Выйдите в главное меню перед восстановлением"
	var entry = Save.read(PATH)
	if entry.status == "future": return "Сохранение новой версии нельзя заменить"
	if entry.status == "io": return "Не удалось прочитать текущий файл мира"
	var head = entry.get("world", {})
	if entry.status == "ok" and not head.players.has(key):
		return "Копия не принадлежит текущему миру"
	var last = Save.read(LAST_PATH)
	var recent = last.get("world", {})
	if not recent.get("players", {}).has(key): recent = {}
	if head.get("version") == Save.SCHEMA and recent.get("version") == Save.SCHEMA and head._save.id != recent._save.id:
		recent = {}
	if head.is_empty(): head = recent
	if data.get("version") == Save.SCHEMA and head.get("version") == Save.SCHEMA and data._save.id != head._save.id:
		return "Копия относится к другому миру"
	var restored = data.duplicate(true)
	for player_key in restored.players:
		for source in [head, recent]:
			var player = source.get("players", {}).get(player_key)
			if player: restored.players[player_key].seq = max(restored.players[player_key].seq, player.seq)
	var now = int(Time.get_unix_time_from_system())
	var meta = Save.metadata(restored, head, now, true, restored.version == 1)
	var bytes = Save.encode(restored, meta)
	if bytes.is_empty(): return "Копия повреждена"
	if entry.status == "ok":
		# Keep the exact healthy prior snapshot as the existing undo slot.
		if Save.read(BEFORE_PATH).status == "future" or not write_world_file(BEFORE_PATH, entry.bytes):
			return "Не удалось сохранить текущий мир"
	else:
		# The next successful autosave will rotate LAST_PATH. Preserve the
		# newest still-readable progress first, even if the primary was lost.
		if not recent.is_empty():
			var undo = Save.read(BEFORE_PATH)
			var undo_meta = undo.get("world", {}).get("_save", {})
			var recent_meta = recent.get("_save", {})
			var keep_undo = not undo_meta.is_empty() and undo_meta.id == recent_meta.get("id") and undo_meta.revision >= recent_meta.get("revision", 0)
			if not keep_undo and (undo.status == "future" or not write_world_file(BEFORE_PATH, last.bytes)):
				return "Не удалось сохранить последнюю исправную копию"
		if entry.status == "corrupt" and (not entry.has("bytes") or not archive_original(entry.bytes)):
			return "Не удалось архивировать повреждённый оригинал. Основной файл не изменён."
	if not write_world_file(PATH, bytes):
		return "Не удалось проверить итог восстановления. Вернитесь в меню и откройте мир заново." if primary_uncertain else "Ошибка восстановления"
	restored.version = Save.SCHEMA
	restored._save = meta
	world = restored
	saved_at = now
	loaded_primary = true
	committed_meta = meta.duplicate()
	committed_bytes = bytes
	history.clear()
	code = Crypto.new().generate_random_bytes(4).hex_encode()
	return ""

func save(path = PATH):
	var perf_started := Telemetry.span_start()
	_join_autosave()
	autosave_pending = false
	autosave_diagnostics.queued = 0
	var result = _save_profiled(path)
	Telemetry.span_end(&"save", perf_started)
	return result

func _save_profiled(path = PATH):
	var primary = path == PATH
	if primary_uncertain: return false
	var previous = {"status": "missing"}
	if primary:
		if not committed_bytes.is_empty() and verify_bytes(PATH, committed_bytes):
			previous = {"status": "ok", "world": {"version": Save.SCHEMA, "_save": committed_meta}, "bytes": committed_bytes}
		else:
			previous = Save.read(PATH)
			if not committed_bytes.is_empty() and previous.status == "ok":
				save_error = "Файл мира изменился вне этой игры. Откройте мир заново."
				return false
	if primary and (previous.status not in ["ok", "missing"] or (previous.status == "missing" and loaded_primary)):
		save_error = "Основной файл больше недоступен; проверьте резервные копии"
		return false
	var old = previous.get("world", {})
	var now = int(Time.get_unix_time_from_system())
	var legacy = not old.is_empty() and old.version == 1
	var meta = Save.metadata(world, old, now, false, legacy) if primary else world.get("_save", {})
	if meta.is_empty(): meta = Save.metadata(world, {}, now)
	var bytes = Save.encode(world, meta)
	if bytes.is_empty() or bytes.size() > Save.MAX_BYTES:
		save_error = "Состояние мира не прошло проверку"
		return false
	if previous.status == "ok":
		if legacy:
			var keep_original = write_world_file(LEGACY_PATH, previous.bytes) if not FileAccess.file_exists(LEGACY_PATH) else (
				verify_bytes(LEGACY_PATH, previous.bytes) or archive_original(previous.bytes))
			if not keep_original:
				save_error = "Не удалось сохранить оригинал перед миграцией"
				return false
		if reserved_bytes.is_empty() or not verify_bytes(LAST_PATH, reserved_bytes):
			var good = Save.read(LAST_PATH)
			if good.status == "future":
				save_error = "Резервная копия из новой версии защищена"
				return false
			reserved_bytes = good.get("bytes", PackedByteArray())
		if reserved_bytes != previous.bytes:
			if not write_world_file(LAST_PATH, previous.bytes):
				save_error = "Не удалось сохранить предыдущую копию"
				return false
			reserved_bytes = previous.bytes
	if not write_world_file(path, bytes):
		if not primary_uncertain: save_error = "Ошибка записи. Последняя исправная копия сохранена."
		return false
	if primary:
		world.version = Save.SCHEMA
		world._save = meta
		saved_at = now
		loaded_primary = true
		committed_meta = meta.duplicate()
		committed_bytes = bytes
		save_error = ""
	return true

func write_world_file(path, bytes):
	var tmp = ProjectSettings.globalize_path(path + ".tmp")
	var target = ProjectSettings.globalize_path(path)
	var f = FileAccess.open(tmp, FileAccess.WRITE)
	if not f: return false
	f.store_buffer(bytes)
	f.flush()
	var ok = f.get_error() == OK
	f.close()
	if not ok or not verify_bytes(tmp, bytes): return false
	if DirAccess.rename_absolute(tmp, target) != OK: return false
	if verify_bytes(target, bytes): return true
	if path == PATH:
		primary_uncertain = true
		save_error = "Не удалось подтвердить запись. Откройте мир заново."
	return false

static func verify_bytes(path, bytes):
	var file = FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() == bytes.size() and file.get_buffer(bytes.size()) == bytes

func tick(dt):
	_poll_autosave()
	if not pending_location_commit.is_empty():
		# Rendering/UI continue while the staged command is written. Preserve
		# elapsed simulation time and apply it after the commit/rollback.
		deferred_location_dt += float(dt)
		return
	if deferred_location_dt > 0.0:
		dt += deferred_location_dt
		deferred_location_dt = 0.0
	if primary_uncertain: return
	var rental_minute = Housing.Market.minute(world)
	var prev = int(world.seconds / 30)
	world.seconds += dt * (3 if accelerated() else 1)
	var steps = int(world.seconds / 30) - prev
	var new_minute: int = Commercial.minute(world)
	var economy_started := Telemetry.span_start() if new_minute != rental_minute else 0
	if new_minute != rental_minute:
		if world.has("npc_047"):
			# Batch rent preflights without copying an idle world. Successful
			# housing movements persist both wallets and the lease together.
			if int(new_minute / 15) > int(rental_minute / 15) and Housing.Market.rent_due(world,new_minute):
				var prior: Dictionary = world.duplicate(true)
				if Housing.Market.settle(world):
					NpcHousing.reconcile(world,new_minute,true)
					if save(): dirty = false
					else: world = prior
		else:
			Housing.Market.settle(world)
	Telemetry.span_end(&"economy",economy_started)
	if world.has("npc_047") and not online.is_empty() and int(new_minute / 5) > int(rental_minute / 5):
		living_city_step(new_minute)
	if not online.is_empty() and int(new_minute / 15) > int(rental_minute / 15):
		var cafe_modifier := int(labor_market.cafe_modifier(new_minute,world.players))
		var ready := Company.ready_operator(world,new_minute,cafe_modifier)
		if not ready.is_empty():
			var operator: Dictionary = ready.player
			var prior: Dictionary = operator.business_045.duplicate(true)
			var prior_npc: Dictionary = world.get("npc_047",{}).duplicate(true)
			var firm_started := Telemetry.span_start()
			var firm_changed := Company.tick(world,new_minute,cafe_modifier,ready)
			Telemetry.span_end(&"economy",firm_started)
			if firm_changed:
				if not save():
					operator.business_045 = prior
					if not prior_npc.is_empty(): world.npc_047 = prior_npc
				else: dirty = false
	var needs_started := Telemetry.span_start() if steps > 0 else 0
	if steps > 0:
		for id in online:
			if id == owner or online[id] >= Time.get_ticks_msec():
				Life.advance(world.players[id], steps)
				community.progress(world.players[id], steps, 480 + int(world.seconds * 0.8))
				Messages.incoming(world.players[id], 480 + int(world.seconds * 0.8))
				Household.advance(world.players[id], steps, 480 + int(world.seconds * 0.8))
	if steps > 0 and not online.is_empty():
		for id in world.players:
			if not online.has(id) and world.players[id].has("household"):
				Household.advance(world.players[id], steps, 480 + int(world.seconds * 0.8))
	Telemetry.span_end(&"needs",needs_started)
	interval += dt
	snapshot += dt
	# Finish mutations and any synchronous durable operations first. Starting
	# a queued writer at the beginning of this same tick made rent/business
	# saves join a freshly started worker, and the five-minute backup could
	# also wait on an autosave the host had just launched.
	var periodic_due:bool = interval >= 5
	var queued_due := autosave_pending
	if periodic_due: interval = 0
	# A backup is noncritical; keep its deadline pending until the single
	# writer is idle instead of blocking the main thread on it.
	if snapshot >= 300 and autosave_thread == null:
		var slot = (int(world.get("slot", 0)) + 1) % BACKUP_COUNT
		var old_copy = Save.read(backup_path(slot))
		if not dirty and old_copy.status != "future" and save(backup_path(slot)):
			world.slot = slot
		snapshot -= 300
	if periodic_due or (queued_due and autosave_thread == null):
		if periodic_due:Telemetry.marker(&"autosave")
		var auto_started := Telemetry.span_start()
		request_autosave()
		Telemetry.span_end(&"autosave",auto_started)
	var now = Time.get_ticks_msec()
	if listener.is_listening() and listener.is_connection_available() and clients.size() < 16:
		clients.append({"peer": listener.take_connection(), "buf": PackedByteArray(), "until": now + 4000})
	for c in clients.duplicate():
		var peer = c.peer
		peer.poll()
		if now > c.until or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			clients.erase(c)
			continue
		var n = peer.get_available_bytes()
		if n <= 0: continue
		if c.buf.size() + n > 12288:
			clients.erase(c)
			continue
		var packet = peer.get_data(n)
		if packet[0] != OK:
			clients.erase(c)
			continue
		c.buf.append_array(packet[1])
		# Locate the ASCII HTTP header without decoding an incomplete UTF-8 body.
		var raw = c.buf.get_string_from_ascii()
		var boundary = raw.find("\r\n\r\n")
		if boundary < 0: continue
		var length = -1
		for line in raw.left(boundary).split("\r\n"):
			if line.to_lower().begins_with("content-length:"): length = int(line.get_slice(":", 1).strip_edges())
		if length < 0 or c.buf.size() < boundary + 4 + length: continue
		var q = JSON.parse_string(c.buf.slice(boundary + 4, boundary + 4 + length).get_string_from_utf8())
		var result = {"error": "Ошибка запроса"}
		if q is Dictionary and q.get("key") != owner and q.get("invite") == code:
			result = request(q, true)
		else: result.error = "Проверьте код приглашения"
		var body = JSON.stringify(result)
		var headers = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.to_utf8_buffer().size()
		peer.put_data((headers + body).to_utf8_buffer())
		clients.erase(c)

func accelerated():
	return not online.is_empty() and online.size() == votes.size()

func _player_only_domestic(action: String) -> bool:
	# These verbs call Life.apply / the fixed home-light branch only. Flat
	# actions below also run NPC housing reconciliation and therefore keep
	# the full detached-world copy and rollback path.
	return action in ["home_light","rest","nap","wash","toilet","make","watch","cook","soup","snack","tidy","open"]

func _domestic_commit_action(action: String) -> bool:
	return _player_only_domestic(action) or (action.begins_with("flat:") and action.get_slice(":",3) in ["do","interact","use","mop","repair","level"])

func _can_stage_location(key: String, action: String, remote: bool) -> bool:
	if not async_location_commands or remote or key != owner or listener.is_listening() or online.size() != 1 or dirty or autosave_thread != null or committed_bytes.is_empty() or committed_meta.is_empty():
		return false
	return _domestic_commit_action(action) or City.PLACES.has(action) or action.begins_with("go:") or action in ["old_lobby","leave_flat","enter_flat","ride"] or action.begins_with("porch:") or action.begins_with("taxi:") or (action.begins_with("commercial:") and action.get_slice(":",1) in ["enter","leave","visit"])

func request(q, remote = false):
	_poll_autosave()
	if primary_uncertain: return {"error": save_error}
	if not pending_location_commit.is_empty():
		# Never expose or acknowledge the staged, not-yet-durable command.
		# This path is unavailable to network/relay games.
		if remote or q.get("key") != owner: return {"error":"Мир занят сохранением"}
		return {"save_pending":true,"me":world.players[owner].duplicate(true)}
	var meta = world.get("_save", {})
	if q.has("seq") and not meta.is_empty():
		var epoch = q.get("world_epoch")
		if (epoch != null and epoch != meta.epoch) or (remote and meta.get("restored", false) and epoch == null):
			return {"error": "Мир восстановлен. Подключитесь заново, используя новое приглашение."}
	var now = Time.get_ticks_msec()
	for k in online.keys():
		if online[k] < now and k != owner:
			online.erase(k)
			votes.clear()
	var key = q.get("key", "")
	if not key is String or key.length() != 48: return {"error": "Ошибка ключа"}
	if not online.has(key) and online.size() >= 5: return {"error": "В квартале уже пять игроков"}
	var users = world.players
	if not users.has(key):
		if q.has("seq") or q.get("resume", false) == true:
			return {"error": "Персонаж отсутствует в сохранённом мире. Проверьте копию у хозяина"}
		var name_text = str(q.get("name", "")).strip_edges().left(18)
		if name_text == "": name_text = "Игрок %d" % (users.size() + 1)
		var capital = q.get("start")
		var valid_capital = false
		if Save.integer(capital):
			for amount in prices.start:
				if capital == amount:
					valid_capital = true
					break
		if not valid_capital or not Save.integer(q.get("look"), 0, 2):
			return {"error": "Проверьте параметры"}
		# First admission has no prior sequence/snapshot to acknowledge. Keep
		# the identity, cash, connection slot and votes untouched until idle.
		# Null me also lets older relay clients forward this to their retry path.
		if remote and autosave_thread != null:
			return {"join_pending":true,"me":null}
		var previous_dirty: bool = dirty
		users[key] = {"id": users.size() + 1, "name": name_text, "look": q.look, "cash": q.start, "place": "square", "energy": 80, "hunger": 45, "room": 0, "shift": false, "seq": 0, "msg": "Вы на площади"}
		dirty = true
		if remote:
			Life.prepare(users[key])
			# This is still the ordinary atomic write (no running worker to
			# join). Publish the online slot and first snapshot only on success.
			if not save():
				users.erase(key)
				dirty = previous_dirty
				return {"error":save_error}
			dirty = false
	if not online.has(key): votes.clear()
	online[key] = now + 6000
	if not world.has("npc_047"): prepare_living_city()
	var p = users[key]
	Life.prepare(p)
	var rejected_seq = null
	if key == owner and rejected_location_seq != null and q.get("seq") == rejected_location_seq:
		rejected_seq = rejected_location_seq
		rejected_location_seq = null
	var transfer_action = q.get("action","")
	var transfer_requested: bool = transfer_action is String and transfer_action.length() <= 100 and transfer_action.begins_with("business3:transfer:")
	# An acknowledged command must still be durable. While the periodic
	# writer owns the save files, leave this command entirely unapplied and
	# return the previous sequence. The existing network protocol retries
	# until it receives the matching sequence or an explicit rejection.
	var save_pending: bool = not dirty and autosave_thread != null and q.get("seq") == p.seq + 1
	if save_pending and async_location_commands and not remote and key == owner and not listener.is_listening() and online.size() == 1:
		return {"save_pending":true,"me":p.duplicate(true)}
	if q.get("seq") == p.seq + 1 and not save_pending and rejected_seq == null:
		var action = str(q.get("action", ""))
		# World commands can change money, inventory and more than one player.
		# Ordinary coordinate updates and session votes keep the lightweight path.
		# Leaving a visited home can change occupancy even on a movement command.
		var transactional = action not in ["fast", "normal"] and (not action.begins_with("go:") or p.has("return_room") or p.has("commercial_inside"))
		var stage := _can_stage_location(key,action,remote)
		var stage_started := Time.get_ticks_usec()
		var previous = world if stage else world.duplicate(true) if transactional else {}
		var previous_history = history if stage else history.duplicate(true) if transactional else {}
		if stage:
			var snapshot_span := Telemetry.span_start()
			# Build the candidate on a detached world; clients and controls
			# continue seeing the previous live player until the write succeeds.
			world = world.duplicate(true)
			history = history.duplicate(true)
			users = world.players
			p = users[key]
			Telemetry.span_end(&"save_snapshot",snapshot_span)
		var previous_voice = community.voice
		var previous_voice_serial = community.serial
		var was_dirty = dirty
		if action == "test_cash_30":
			if key != owner:
				p.msg = "Только для владельца мира"
			elif p.get("test_cash_30", false):
				p.msg = "Тестовые деньги уже получены"
			else:
				p.cash += 1000000
				p.test_cash_30 = true
				p.msg = "Тест квартиры • +1 000 000 ₽ наличными"
		elif action == "fast":
			votes[key] = true
			p.msg = "Голос за ускорение принят"
		elif action == "normal":
			votes.clear()
			p.msg = "Обычная скорость"
		elif transfer_requested:
			var outcome := Company.transfer_money(p,transfer_action,world)
			outcome.seq = int(q.seq)
			outcome.action = transfer_action
			p.company_transfer_0465 = outcome
			p.msg = outcome.detail
		else:
			p.erase("pose")
			p.msg = act(p, action)
			if world.has("npc_047") and action.get_slice(":",0) in ["rent","estate","commercial","family","flat","housing","visit","home","leave_flat","enter_flat"]:
				NpcHousing.reconcile(world,Commercial.minute(world),true)
		if transactional and not action.begins_with("finance:") and action != "family:switch" and not action.begins_with("family:successor:"):
			record_cash_movements(previous.players, users, key, action)
		p.seq += 1
		dirty = true
		if stage:
			var candidate: Dictionary = world
			var candidate_history: Dictionary = history
			world = previous
			history = previous_history
			users = world.players
			p = users[key]
			dirty = was_dirty
			var kind := "domestic" if _domestic_commit_action(action) else "location"
			pending_location_commit = {"world":candidate,"history":candidate_history,"seq":q.seq,"was_dirty":was_dirty,"kind":kind}
			if _start_snapshot_worker(candidate,stage_started):
				autosave_diagnostics[kind + "_submitted"] += 1
				autosave_diagnostics[kind + "_prepare_us"] = Time.get_ticks_usec()-stage_started
				save_pending = true
				# Return a small, honest response: no new sequence or location.
				return {"save_pending":true,"me":p.duplicate(true)}
			pending_location_commit = {}
			rejected_seq = q.seq
		elif transactional and not save():
			rejected_seq = q.seq
			world = previous
			history = previous_history
			community.voice = previous_voice
			community.serial = previous_voice_serial
			users = world.players
			p = users[key]
			dirty = was_dirty
			if primary_uncertain: return {"error": save_error}
		elif transactional:
			dirty = false
	if dirty and rejected_seq == null: dirty = not save()
	if primary_uncertain: return {"error": save_error}
	var players = []
	var working_minute: int = 480 + int(world.seconds * 0.8)
	var occupied = []
	var cafe_workplace := CafeWorkplace.snapshot(world, working_minute, online.keys().map(func(k): return users[k]), p.place == "cafe")
	for k in online:
		var view = users[k].duplicate()
		for field in ["friends", "lineage", "street_talk", "encounter", "career_045", "finance_045", "business_045", "cafe_staff_day_045", "commercial_inside", "company_pickup_0463", "company_transfer_0465"]: view.erase(field)
		if view.has("household"): view.erase("household")
		var uniform := "barista" if int(view.id) == cafe_workplace.player_id else Career.work_uniform(users[k], working_minute)
		view.erase("work_uniform")
		if not uniform.is_empty(): view.work_uniform = uniform
		players.append(view)
	for address in world.get("estate", {}):
		if world.estate[address].get("lease", {}).has("tenant"): occupied.append(float(address))
	for u in users.values():
		if u.room: occupied.append(float(u.room))
		if u.has("return_room"): occupied.append(float(u.return_room))
	var response = {"fashion": world.fashion, "voice": community.voice, "chat": world.get("chat", []), "post": world.get("post", []), "estate": Commercial.view_for(world.get("estate", {}), int(p.id)), "fast": accelerated(), "votes": votes.size(), "voted": votes.has(key), "me": p, "players": players, "occupied": occupied, "minutes": 480 + int(world.seconds * 0.8), "prices": prices, "world_epoch": world.get("_save", {}).get("epoch", ""), "world_revision": world.get("_save", {}).get("revision", 0)}
	if p.has("company_transfer_0465"):
		response.me = p.duplicate()
		response.me.erase("company_transfer_0465")
		var receipt: Dictionary = p.company_transfer_0465
		if transfer_requested and rejected_seq == null and receipt.get("action") == transfer_action and receipt.get("seq") == q.get("seq"):
			response.company_transfer_0465 = receipt.duplicate()
	var own_uniform := "barista" if int(p.id) == cafe_workplace.player_id else Career.work_uniform(p, working_minute)
	if not own_uniform.is_empty():
		response.me = response.me.duplicate()
		response.me.work_uniform = own_uniform
	var own_business := Business.book(p)
	if own_business.has("company"):
		response.me = response.me.duplicate()
		response.me.business_045 = own_business.duplicate()
		response.me.business_045.erase("company")
	if world.has("npc_047") and q.get("npc_view_047",false) == true:
		var view := npc_routes.snapshot(world,p,480.0 + world.seconds * 0.8,roads)
		var public_profiles := {}
		var owned_staff := Workforce.state_for(Workforce.company_for(p))
		var owned_apps: Dictionary = owned_staff.get("resident_applicants",{}) if Workforce.available(p,world,working_minute) else {}
		for resident_id in view:
			var resident: Dictionary = world.npc_047.agents.get(resident_id,{})
			if resident.is_empty(): continue
			public_profiles[resident_id] = {"id":int(resident.id),"name":("%s %s" % [resident.name,resident.get("surname","")]).strip_edges(),"job":resident.get("job",""),"look":resident.look,"style":resident.style,"age":resident.age,"hireable":owned_apps.has(str(int(resident.id)+1000))}
		response.npc_047 = view
		response.npc_profiles_047 = public_profiles
		response.npc_city_047 = NpcSocial.city_view(world,working_minute)
	if q.get("npc_contacts_047",false) == true or str(q.get("action","")).begins_with("npc47:"):
		response.npc_contacts_047 = NpcSocial.player_view(world,p)
	if q.get("company_0463", false) == true or str(q.get("action","")).begins_with("business3:"):
		var reachable: Array = []
		for visible in players:
			if visible.id != p.id: reachable.append({"id":int(visible.id),"name":str(visible.name)})
		response.company_0463 = Company.view(p,world,working_minute,reachable)
	response.cafe_public_anna_0464 = cafe_workplace.public_anna
	if p.place == "cafe": response.business_worker_0463 = cafe_workplace.worker
	if q.get("labor_market", false) == true: response.labor_market = labor_market.snapshot(response.minutes, users)
	if p.place == "cafe":
		var offers: Array = []
		for other_key in online:
			var other: Dictionary = users[other_key]
			var plan := Business.book(other)
			if other_key != key and other.place == "cafe" and not plan.has("company") and plan.get("staff") == p.id and plan.get("stock", false) and Business.can_operate(other, world.estate, working_minute):
				offers.append({"id":other.id, "name":other.name})
		response.business_offers = offers
		response.cafe_modifier = labor_market.cafe_modifier(working_minute, users)
	if save_pending:
		response.save_pending = true
	if rejected_seq != null:
		response.rejected_seq = rejected_seq
		response.me = response.me.duplicate()
		response.me.msg = "Не удалось сохранить мир. Операция отменена"
	return response

var roads

func _init(existing_roads = null):
	# Local game already built and indexed the authoritative grid. Use that
	# exact object instead of constructing/discarding a quarter-million cells.
	roads = existing_roads if existing_roads != null else preload("res://paths.gd").new()
const Supplies = preload("res://supplies.gd")
const Interior = preload("res://interior.gd")
const STRUCTURAL_TOOLS := ["wall", "door", "window", "remove", "shift", "run", "door_run", "renew"]
var history = {}

func record_cash_movements(before: Dictionary, after: Dictionary, actor_key: String, action: String):
	var day := int((480 + world.seconds * 0.8) / 1440)
	var changes: Array = []
	for key in after:
		if not before.has(key): continue
		var old: Dictionary = before[key]
		var now: Dictionary = after[key]
		var cash_delta = now.cash - old.cash
		var savings_delta = now.get("savings", 0) - old.get("savings", 0)
		var family_delta = now.get("household", {}).get("fund", 0) - old.get("household", {}).get("fund", 0)
		if cash_delta == 0 and savings_delta == 0 and family_delta == 0: continue
		changes.append([key, cash_delta, savings_delta, family_delta])
	var actor: Dictionary = after[actor_key]
	if action.get_slice(":",0) == "business3":
		var op := action.get_slice(":",1)
		if op == "transfer":
			var routes: Dictionary = Company.Money.ROUTES
			var route: String = action.get_slice(":",2)
			if not routes.has(route): return
			var info: Array = routes[route]
			for change in changes:
				if change[0] != actor_key: continue
				var amount = abs(change[1] if "personal_cash" in info else change[2])
				if Bank.whole(amount,1,Bank.CASH_LIMIT):
					var rows: Array = Company.read_company(Business.book(actor)).get("history",[])
					Bank.record(actor,day,"transfer",int(amount),info[0],info[1],str(actor.msg),str(rows[0].get("transaction_id","")) if not rows.is_empty() else "")
			return
		if op in ["fund","withdraw"]:
			for change in changes:
				if change[0] != actor_key or not Bank.whole(abs(change[1]),1,Bank.CASH_LIMIT): continue
				Bank.record(actor,day,"transfer",int(abs(change[1])),"cash" if op == "fund" else "company","company" if op == "fund" else "cash",str(actor.msg))
			return
	var category := "other"
	match action.get_slice(":", 0):
		"estate", "commercial", "rent", "build", "flat", "supply", "delivery": category = "housing"
		"community", "career", "shift", "serve": category = "work"
		"business", "business3": category = "business"
		"family": category = "family"
		"food", "groceries", "bread", "wear", "order_decor": category = "retail"
		"recover", "checkup", "mail": category = "services"
	for change in changes:
		var key: String = change[0]
		var now: Dictionary = after[key]
		var net = change[1] + change[2] + change[3]
		var source := "cash" if net < 0 else "city"
		var target := "cash" if net > 0 else "city"
		if key != actor_key:
			if net > 0: source = "player:%d" % int(actor.id)
			elif net < 0: target = "player:%d" % int(actor.id)
		var memo := str(actor.msg)
		if key != actor_key: memo = "Изменение по операции другого жителя"
		if net == 0 and change[1] != 0:
			var internal := "bank_account" if change[2] != 0 else "family_fund"
			Bank.record(now, day, "transfer", int(abs(change[1])), "cash" if change[1] < 0 else internal, internal if change[1] < 0 else "cash", memo)
		elif net != 0:
			# Legacy fractional balances are untouched; record whole-ruble movements only.
			if Bank.whole(abs(net), 1, Bank.CASH_LIMIT):
				Bank.record(now, day, ("income:" if net > 0 else "expense:") + category, int(abs(net)), source, target, memo)

func snapshot_decor(p):
	return [p.get("plans", {}).duplicate(true), p.get("layouts", {}).duplicate(true), p.get("furniture", {}).duplicate(true)]

func renovate(p, a):
	if p.place != "home" or not p.room: return "Войдите в квартиру"
	var id = str(int(p.id))
	var property_owner = world.get("estate", {}).get(str(int(p.room)), {}).get("owner", -1)
	var may_alter_structure: bool = property_owner == -1 or property_owner == p.id
	var structural: bool = a.begins_with("build:") and a.get_slice(":", 1) in STRUCTURAL_TOOLS
	if structural and not may_alter_structure: return "Для изменения конструкции нужен собственник"
	if not history.has(id) or history[id].room != p.room:
		history[id] = {"room": p.room, "undo": [], "redo": []}
	var h = history[id]
	if a in ["build:undo", "build:redo"]:
		var undo = a == "build:undo"
		var stack = h.undo if undo else h.redo
		if stack.is_empty(): return "История пуста"
		var entry = stack.back()
		if entry[5] and not may_alter_structure: return "Для изменения конструкции нужен собственник"
		var diff = entry[1]
		if p.cash + diff < 0: return "Недостаточно денег"
		var doors = entry[4]
		if Supplies.count(p, "door") + doors < 0: return "Нужен дверной блок"
		var material = entry[2]
		if material != "":
			var balance = Supplies.count(p, material) + entry[3]
			if balance < 0: return "Нужны материалы"
			p.supplies[material] = balance
		if doors: p.supplies.door = Supplies.count(p, "door") + doors
		var opposite = h.redo if undo else h.undo
		opposite.append([snapshot_decor(p), - diff, material, - entry[3], - doors, entry[5]])
		stack.pop_back()
		p.plans = entry[0][0]
		p.layouts = entry[0][1]
		p.furniture = entry[0][2]
		p.cash += diff
		if entry[5]: Housing.Market.sync_facade(p, world)
		return "Отменено" if undo else "Повторено"
	var material = Supplies.need(a) if a.begins_with("build:") else ""
	var units = 1
	var parts = a.split(":")
	var doors = int(a.begins_with("build:door_run:"))
	if doors and Supplies.count(p, "door") < 1: return "Телефон → Строймагазин • нужен дверной блок"
	if (a.begins_with("build:run:") or doors) and parts.size() == 7:
		material = "wall"
		units = int(parts[5]) - int(int(parts[6]) >= 0)
	if a.begins_with("build:remove:") and parts.size() == 6:
		var old = Interior.section(Interior.design(p, Housing.Market.active_address(p)), "%s,%d,%d" % [parts[2], int(parts[3]), int(parts[4])])
		if old in ["wall", "door", "window"]:
			material = old
			units = -1
	if material != "" and Supplies.count(p, material) < units: return "Телефон → Строймагазин • нужно купить " + Supplies.GOODS[material][0]
	var before = snapshot_decor(p)
	var cash = p.cash
	var result = Interior.edit(p, a.split(":")) if a.begins_with("build:") else Interior.apply(p, a, prices)
	if before != snapshot_decor(p):
		if structural: Housing.Market.sync_facade(p, world)
		if material != "":
			if not p.has("supplies"): p.supplies = {}
			p.supplies[material] = Supplies.count(p, material) - units
			if units < 0: result += " • возвращено 1"
			result += " • остаток %d" % p.supplies[material]
		if doors: p.supplies.door = Supplies.count(p, "door") - doors
		h.undo.append([before, cash - p.cash, material, units, doors, structural])
		if h.undo.size() > 12: h.undo.pop_front()
		h.redo.clear()
	return result

const Residents = preload("res://residents.gd")
const Household = preload("res://household.gd")
const Messages = preload("res://messages.gd")
func act(p, a):
	var result = apply_action(p, a)
	if p.get("place") != "cafe": p.erase("company_pickup_0463")
	if p.has("commercial_inside"):
		var unit := int(p.commercial_inside)
		if not Commercial.UNITS.has(unit) or p.place != Commercial.UNITS[unit][3] or not Commercial.may_visit(world.get("estate", {}), unit, int(p.id), Commercial.minute(world)):
			p.erase("commercial_inside")
	if p.has("return_room") and p.place != "home":
		if p.get("upstairs", false): Housing.Market.switch_level(p)
		p.room = p.return_room
		p.finish = p.return_finish
		p.erase("return_room")
		p.erase("return_finish")
		history.erase(str(int(p.id)))
	return result

func apply_action(p, a):
	if a.begins_with("mail:"): return Messages.act(p, a, 480 + int(world.seconds * 0.8))
	if a.begins_with("commercial:"): return Commercial.apply(p, a, world)
	if a.begins_with("business3:"):
		var connected_ids: Array = []
		var now := Time.get_ticks_msec()
		for account in online:
			if world.players.has(account) and (account == owner or int(online[account]) >= now):
				connected_ids.append(int(world.players[account].id))
		return Company.apply(p,a,world,labor_market.cafe_modifier(Commercial.minute(world),world.players),connected_ids)
	if a.begins_with("business:"):
		var book := Business.book(p)
		var legacy_op: String = a.get_slice(":",1)
		if legacy_op == "work":
			var employer := Business.find_player(world.players,a.get_slice(":",2))
			if Business.book(employer).has("company"): return "Откройте приложение «Бизнес» для договорной смены"
		elif book.has("company") and legacy_op not in ["open","close","bind"]:
			return "Счёт и управление перенесены в приложение «Бизнес»"
		if book.has("company") and legacy_op in ["open","bind"] and book.company.tenure == "rented":
			return "Для возобновления аренды используйте приложение «Бизнес»"
		var minute := 480 + int(world.seconds * 0.8)
		if a.begins_with("business:work:"):
			var proprietor := Business.find_player(world.players, a.get_slice(":", 2))
			var connected := false
			for account in online:
				if world.players[account].get("id") == proprietor.get("id"): connected = true
			if not connected: return "Владелец стойки недоступен"
		return Company.legacy_checkout(p,a,world,minute,int(labor_market.cafe_modifier(minute,world.players)))
	if a.begins_with("finance:"):
		var day := int((480 + world.seconds * 0.8) / 1440)
		var parts := str(a).split(":")
		if parts.size() >= 2 and parts[1] == "transfer":
			if parts.size() != 4: return "Некорректный перевод"
			var recipient := Business.find_player(world.players, parts[2])
			# Only accept payments to a player the sender can select in the live bank screen.
			var connected := false
			for account in online:
				if world.players[account].get("id") == recipient.get("id"): connected = true
			if not connected: return "Игрок недоступен"
			return Bank.transfer(p, recipient, parts, day)
		return Bank.apply(p, parts, day)
	if a.begins_with("career:"): return Career.apply(p, a, 480 + int(world.seconds * 0.8), prices)
	if a.begins_with("community:"): return community.act(self, p, a, 480 + int(world.seconds * 0.8))
	if a.begins_with("family:successor:") and Household.generation_ready(p, 480 + int(world.seconds * 0.8)):
		if not save("user://before.json"): return "Не удалось сохранить копию"
	if a.begins_with("family:"):
		var joining = a.begins_with("family:join:") and not p.has("household")
		var response = Household.act(p, a, 480 + int(world.seconds * 0.8))
		if joining and p.has("household"):
			var idx = int(p.household.id)
			if world.has("fashion"):
				var partner = p.household.other
				partner.style = Fashion.dressed(partner.style, world.fashion[idx])
				partner.closet = []
				for bit in range(12):
					if int(world.boutique[idx][1]) & (1 << bit):
						partner.closet.append("wear%d%d" % [bit / 3, bit % 3 + 1])
			for rec in world.get("estate", {}).values():
				if rec.get("lease", {}).get("tenant", "") == p.household.id: rec.erase("lease")
		return response
	if a.begins_with("npc47:"):
		var fields := str(a).split(":", true, 4)
		if fields.size() != 3 or not Commercial.safe_id(fields[1]) or not world.has("npc_047"): return "Нет собеседника"
		var resident_id := int(fields[1])
		return NpcSocial.interact(world,p,resident_id,fields[2],Commercial.minute(world),living_agent_near(p,resident_id))
	if a.begins_with("introduce:"):
		var args = a.split(":")
		if args.size() != 4: return "Нет собеседника"
		for part in args.slice(1):
			if not part.is_valid_int() or part.length() > 5: return "Нет собеседника"
		if world.has("npc_047"):
			var resident_id := int(args[1]) + 8
			return NpcSocial.interact(world,p,resident_id,"meet",Commercial.minute(world),living_agent_near(p,resident_id))
		return Residents.introduce(p, int(args[1]), 480 + int(world.seconds * 0.8), Vector2(int(args[2]), int(args[3])) / 4)
	if a.begins_with("smalltalk:"):
		if world.has("npc_047"):
			var fields := str(a).split(":")
			if fields.size() != 5 or not fields[1].is_valid_int() or fields[1].length() > 5 or not Commercial.safe_id(fields[2]) or int(fields[2]) >= 4: return "Нет собеседника"
			var hit := int(fields[1])
			var resident_id := -hit-1 if hit < 0 else hit+8
			if hit < -Residents.CAST.size() or resident_id >= Residents.COUNT: return "Нет собеседника"
			return NpcSocial.interact(world,p,resident_id,"info" if int(fields[2]) == 1 else "talk",Commercial.minute(world),living_agent_near(p,resident_id))
		return preload("res://street_chat.gd").reply(p,a.split(":"),Commercial.minute(world))
	if a.begins_with("social:"):
		var fields := str(a).split(":")
		var current: Array = []
		if world.has("npc_047") and fields.size() == 3 and Commercial.safe_id(fields[1]) and fields[2] != "knock":
			var resident: Dictionary = world.npc_047.agents.get(fields[1],{})
			if not resident.is_empty():
				var target := str(resident.place)
				var near := living_agent_near(p,int(resident.id))
				current = [target, str(resident.get("task","")),str(resident.from),0.0]
				if near: current.append(npc_routes.position(resident,480.0 + world.seconds * 0.8,roads))
		return Residents.act(p,a,Commercial.minute(world),current)
	if a.begins_with("wear:"): return Fashion.wear(p, a.trim_prefix("wear:"))
	if a.begins_with("outfit:"): return Residents.outfit(p, a.trim_prefix("outfit:"))
	if a == "home_light" and p.place == "home" and p.room:
		p.lighting = (int(p.get("lighting", 0)) + 1) % 3
		return ["Свет выключен", "Включены бра", "Бра и потолочный свет"][p.lighting]
	if a.begins_with("order_decor:"):
		var k = a.trim_prefix("order_decor:")
		if not Interior.product(k) or p.get("furniture", {}).has(k): return "Проверьте заказ"
		if k.contains("~") and not Interior.owns_plot(p): return "Нужна квартира со свободным планом"
		var price = Interior.price(k)
		if p.cash < price: return "Недостаточно денег"
		if not p.has("furniture"): p.furniture = {}
		p.furniture[k] = true
		if p.has("wear"): p.wear.erase(k)
		p.cash -= price
		history.erase(str(int(p.id)))
		return Interior.name_of(k) + " • на складе"
	if a.begins_with("supply:") or a.begins_with("delivery:"): return Supplies.buy(p, a)
	if a.begins_with("build:") or (a.begins_with("flat:") and a.get_slice(":", 3) in ["place", "buy", "sell", "store", "fine", "finebuy"]): return renovate(p, a)
	if a.begins_with("estate:") or a.begins_with("rent"): history.erase(str(int(p.get("id", -1))))
	if a.begins_with("flat:"):
		var changes_level: bool = a.get_slice(":", 3) == "level"
		var previous_level := Interior.active_floor(p) if changes_level else -1
		var result := str(Interior.apply(p, a, prices))
		# Decor history snapshots both floors. Never apply a snapshot
		# created on the other level or sync the wrong facade on undo.
		if changes_level and previous_level != Interior.active_floor(p): history.erase(str(int(p.id)))
		return result
	if not world.has("estate"): world.estate = {}
	if a == "house_stairs":
		if p.place != "home" or p.room < 30 or not world.estate.get(str(int(p.room)), {}).get("upper", false): return "Нет лестницы"
		if world.estate[str(int(p.room))].has("stair"): return "Подойдите к лестнице в доме"
		history.erase(str(int(p.id)))
		return Housing.Market.switch_level(p)
	if a.begins_with("estate:"):
		return Housing.trade(p, a, world, prices)
	if a == "old_lobby":
		p.place = "lobby"
		p.tx = 24
		p.tz = 9
		return "Дом №7 • выберите этаж"
	if a.begins_with("porch:") and a.get_slice(":", 1).is_valid_int():
		return Housing.porch(p, int(a.get_slice(":", 1)))
	if a == "leave_flat" and p.place == "home" and p.room > 5:
		return Housing.porch(p, Housing.building(p.room))
	if a == "enter_flat" and p.place == "porch" and p.room > 5 and Housing.building(p.room) == p.porch:
		return Housing.enter(p)
	if a.begins_with("rent") and a.substr(4).is_valid_int():
		return Housing.trade(p, "estate:rent:" + a.substr(4), world, prices, true)
	if a.begins_with("finish:") and p.place == "home" and p.room and a.get_slice(":", 1) in ["0", "1", "2", "3"]:
		p.finish = int(a.get_slice(":", 1))
		var estate = world.estate.get(str(int(p.room)), {})
		if estate.get("owner", -1) == p.id: estate.finish = p.finish
		return "Интерьер • " + Housing.FINISH[p.finish]
	if a in ["mobile:deposit", "mobile:withdraw"]:
		return City.apply(p, a.get_slice(":", 1), prices, true)
	if a.begins_with("taxi:"):
		var id = a.get_slice(":", 1)
		if not City.TAXI.has(id) or not p.has("tx") or not p.has("tz"): return "Нет заказа"
		var x = City.TAXI[id]
		if not (int(p.tx / 4.0) in City.TAXI.values() and int(p.tx) % 4 == 0): return "Нет заказа"
		if id in City.NORTH or id == "gallery":
			if p.tz != 20: return "Нет заказа"
			p.tx = -122 if id == "gallery" else x * 4
			p.tz = -52 if id == "gallery" else -80
		else:
			if p.tx == x * 4 or p.tz != (50 if x * 4 > p.tx else 20): return "Нет заказа"
			p.tx = x * 4
		p.place = City.place_at(Vector2(p.tx / 4.0, p.tz / 4.0))
		return "Такси прибыло • " + City.PLACES[id][0]
	if a == "ride":
		if not City.LINES.has(p.place): return "Сначала подойдите к остановке"
		p.erase("tx")
		p.erase("tz")
		p.place = City.LINES[p.place]
		return "Вы вышли • " + City.PLACES[p.place][0]
	if a.begins_with("go:") and a.count(":") == 2:
		var cell = Vector2i(int(a.get_slice(":", 1)), int(a.get_slice(":", 2)))
		if not roads.grid.region.has_point(cell) or roads.grid.is_point_solid(cell): return "Путь закрыт"
		p.tx = cell.x
		p.tz = cell.y
		p.place = City.place_at(Vector2(cell) / 4)
		return City.PLACES[p.place][0] if City.PLACES.has(p.place) else "Улица"
	if City.PLACES.has(a):
		p.erase("tx")
		p.erase("tz")
		p.place = a
		return City.PLACES[a][0]
	if City.SERVICES.get(p.place, {}).has(a): return City.apply(p, a, prices)
	if p.place == "square" and a == "bench":
		p.pose = "sit"
		p.comfort = 95
		p.energy = max(p.energy, 80)
		return "Отдых на скамейке"
	if p.place == "cafe":
		var public_staff := CafeWorkplace.operator_id_at(world.get("estate", {}), Commercial.minute(world)) <= 0
		if a == "talk" and not public_staff: return "Анна здесь не работает"
		if a == "shift" and not p.shift:
			if p.hunger >= 95 and p.cash >= prices.food: return "Сначала пообедайте в кафе"
			if p.energy < 20: return "Отдохните на площади"
			p.shift = true
			return "Анна: Подайте кофе за третий столик" if public_staff else "Задание кафе: подайте кофе за третий столик"
		if a == "serve" and p.shift:
			p.shift = false
			p.cash += prices.pay
			p.energy -= 20
			p.clean = max(0, p.clean - 15)
			p.fun = max(0, p.fun - 10)
			p.hunger = min(100, p.hunger + 15)
			return "Смена завершена • +%d ₽" % prices.pay
		if a == "food":
			if p.cash < prices.food: return "Недостаточно денег"
			p.cash -= prices.food
			p.hunger = max(0, p.hunger - 45)
			return "Обед в кафе"
	if p.place == "home":
		if p.get("plans", {}).get(str(int(p.room)), {}).has("tiles") and a in ["rest", "nap", "wash", "toilet", "make", "watch", "cook", "soup", "snack", "tidy"]: return "Коснитесь предмета в квартире"
		if a == "rest" and p.room:
			p.pose = "sleep"
			p.made = false
			p.comfort = 100
			p.energy = 100
			return "Вы отдохнули дома"
	return Life.apply(p, a, prices)
