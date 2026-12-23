extends RefCounted
const Telemetry = preload("res://perf/performance_monitor.gd")
## Authority supplies the existing city navigation grid. Cached routes are never saved
## or sent to peers, and an unreachable entrance never produces a straight-line trip.
const City = preload("res://city.gd")
const Capacity = preload("res://npc_capacity_0471.gd")
const Posture = preload("res://npc_posture_047.gd")
const NpcHousing = preload("res://npc_housing_047.gd")
const StaticCatalog = preload("res://npc_static_route_catalog_0494.gd")
const CACHE_LIMIT := 768
# Estimates frequently outlive evicted geometry. Integers are cheap compared
# with all cell/corner arrays; keep a separately bounded revision-scoped cache.
const DURATION_CACHE_LIMIT := 4096
const MAX_ROWS := 32
const VISIBLE_RADIUS := 30.0
const GAME_MINUTES_PER_SECOND := 0.8
const METERS_PER_MINUTE := 1.9
const ENTRANCES := {
	"cafe":Vector2(-6,0.25),"home":Vector2(6,2.1),"market":Vector2(-24,15.75),
	"bakery":Vector2(-14,15.75),"bank":Vector2(14,15.75),"clinic":Vector2(24,15.75),
	"atelier":Vector2(23,-28),"yard":Vector2(-23,-28),"square":Vector2(2.3,2.7),
	"park":Vector2(-1.0,14.1)
}
const TASKS := {
	"sleep":"Спит","meal_home":"Дома","eat_cafe":"Обедает","hygiene":"Дома","rest_home":"Отдыхает дома","household":"Дома",
	"work":"На работе","food":"Ищет еду","eat":"Ест","meal":"Обедает",
	"drink":"Пьёт","buy":"Покупки","shop":"Покупки","cafe":"Посетитель кафе",
	"order":"Ждёт заказ","coffee":"Посетитель кафе","social":"Общается",
	"wait":"Ожидает","rest":"Отдыхает","leisure":"Гуляет","culture":"На прогулке","idle":"Отдыхает"
}
var cache: Dictionary = {}
var route_keys: Array[Vector4i] = []
var duration_cache: Dictionary = {}
var duration_keys: Array[Vector4i] = []
var entrances: Dictionary = {}
var active_grid: AStarGrid2D
var active_revision := -1
var catalog_capture: Dictionary = {}
var catalog_enabled := true
var catalog_matches := false
var catalog_hits := 0
const CATALOG_CAPTURE_LIMIT := 1024
var catalog_capture_requested := DisplayServer.get_name() == "headless" and "--record-route-catalog-0494" in OS.get_cmdline_user_args()


# Per-resident resolution memo holds only scalar endpoints and a key into
# the existing bounded geometry cache, never another large route copy.
const SAMPLE_MEMO_LIMIT := 256
var sample_memo: Dictionary = {}
var resolved_key := Vector4i.ZERO
var resolved_valid := false

func reset_for(roads) -> void:
	if active_grid == roads.grid and active_revision == roads.revision: return
	active_grid = roads.grid
	active_revision = roads.revision
	catalog_matches = catalog_enabled and not catalog_capture_requested and roads.has_method("catalog_fingerprint") and roads.catalog_fingerprint() == StaticCatalog.FINGERPRINT
	cache.clear()
	route_keys.clear()
	duration_cache.clear()
	duration_keys.clear()
	entrances.clear()
	sample_memo.clear()

static func accommodation(place: String, room: int) -> Vector2:
	if room < 1 or room > NpcHousing.MAX_UNIT or NpcHousing.home_alias(room) != place: return Vector2.INF
	return NpcHousing.home_anchor(room)

static func endpoint_key(place: String, room: int) -> String:
	var point := accommodation(place,room)
	return "%s@%d,%d" % [place,roundi(point.x*4),roundi(point.y*4)] if point.is_finite() else place

func entrance(place: String, roads, id := 0, room := 0, point_slot := -1) -> Variant:
	reset_for(roads)
	if not City.PLACES.has(place): return null
	var slot := posmod(id, 4)
	var key := "%s/%d/%d" % [endpoint_key(place,room),slot if point_slot < 0 or point_slot >= 24 else 0,point_slot if point_slot < 24 else -1]
	if entrances.has(key): return entrances[key]
	var porch := accommodation(place,room)
	var base: Vector2 = porch if porch.is_finite() else ENTRANCES.get(place, City.PLACES[place][1])
	if room == 0 and point_slot >= 0 and point_slot < 24:
		var exact := Posture.park_approach(point_slot-18) if place == "park" and point_slot >= 18 else Capacity.defined_point(place,point_slot,base)
		if exact.is_finite():
			var target := Vector2i((exact*4.0).round())
			entrances[key] = target if active_grid.region.has_point(target) and not active_grid.is_point_solid(target) else null
			return entrances[key]
	var offset := Vector2([-0.45,0.0,0.45,0.0][slot], [0.0,0.50,0.0,-0.45][slot])
	var origin := Vector2i(((Posture.park_approach(slot) if place == "park" and not porch.is_finite() else base+offset)*4.0).round())
	# Most entrance cells are walkable. A short neighborhood search avoids O(city)
	# nearest scans when a scenario introduces an unavailable entrance.
	var cell: Variant = null
	var distance := INF
	for ring in range(0,13):
		for x in range(-ring,ring+1):
			for z in range(-ring,ring+1):
				if maxi(absi(x),absi(z)) != ring: continue
				var pt := origin + Vector2i(x,z)
				if not active_grid.region.has_point(pt) or active_grid.is_point_solid(pt): continue
				var d := pt.distance_squared_to(origin)
				if d < distance:
					distance = d
					cell = pt
		if cell != null: break
	entrances[key] = cell
	return cell

static func route_record(cells:Array[Vector2i])->Dictionary:
	if cells.is_empty():return {}
	var corners:=PackedVector2Array([Vector2(cells[0])/4.0])
	var lengths:=PackedFloat32Array([0.0])
	var total:=0.0
	var previous:Vector2i=cells[0]
	var direction:=Vector2i.ZERO
	for i in range(1,cells.size()):
		var cell:Vector2i=cells[i]
		var next_direction:=cell-previous
		if i>1 and next_direction!=direction:
			var point:=Vector2(previous)/4.0
			total+=corners[-1].distance_to(point)
			corners.append(point);lengths.append(total)
		previous=cell
		direction=next_direction
	if cells.size()>1:
		var point:=Vector2(previous)/4.0
		total+=corners[-1].distance_to(point)
		corners.append(point);lengths.append(total)
	return {"cells":cells,"corners":corners,"distance":total,"lengths":lengths}
static func reverse_route_record(prior:Dictionary)->Dictionary:
	if prior.is_empty():return {}
	var cells:Array[Vector2i]=prior.cells.duplicate()
	cells.reverse()
	var corners:PackedVector2Array=prior.corners.duplicate()
	corners.reverse()
	var lengths:=PackedFloat32Array([0.0])
	var total:=0.0
	for i in range(1,corners.size()):
		total+=corners[i-1].distance_to(corners[i])
		lengths.append(total)
	return {"cells":cells,"corners":corners,"distance":total,"lengths":lengths}

func route(from: String, target: String, roads, id := 0, from_room := 0, to_room := 0, from_slot := -1, to_slot := -1) -> Dictionary:
	var perf_started := Telemetry.span_start()
	var result = _route_profiled(from, target, roads, id, from_room, to_room, from_slot, to_slot)
	Telemetry.span_end(&"pathfinding", perf_started)
	return result

func _route_profiled(from: String, target: String, roads, id := 0, from_room := 0, to_room := 0, from_slot := -1, to_slot := -1) -> Dictionary:
	reset_for(roads)
	resolved_valid = false
	var a = entrance(from,roads,id,from_room,from_slot if from_slot < 24 else -1)
	var b = entrance(target,roads,id,to_room,to_slot if to_slot < 24 else -1)
	if a == null or b == null: return {}
	resolved_key = Vector4i(a.x,a.y,b.x,b.y)
	resolved_valid = true
	return _route_cells(a,b)

static func decode_catalog(key: Vector4i, data) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if data == null or not data is Array or data.size()%3!=0: return cells
	var cell := Vector2i(key.x,key.y)
	cells.append(cell)
	for i in range(0,data.size(),3):
		var direction := Vector2i(data[i],data[i+1])
		var run_length:=int(data[i+2])
		if direction==Vector2i.ZERO or maxi(absi(direction.x),absi(direction.y))!=1 or run_length<=0 or cells.size()+run_length>249885: return []
		for j in run_length:
			cell += direction
			cells.append(cell)
	if cells[-1]!=Vector2i(key.z,key.w):return []
	return cells

# Build the exact runtime route record from the trusted RLE corpus in one
# pass. The previous path expanded every cell, then scanned that array
# again to rediscover segment boundaries already represented in the runs.
# Preserve the actual directed cell array, float32 cumulative segment
# lengths, rounding and the cache's reverse-path behavior.
static func catalog_record(key: Vector4i, data: Variant) -> Dictionary:
	if data == null:return {"valid":true,"record":{}}
	if not data is Array or data.size()%3!=0:return {"valid":false,"record":{}}
	var cell:=Vector2i(key.x,key.y)
	var cells:Array[Vector2i]=[cell]
	var corners:=PackedVector2Array([Vector2(cell)/4.0])
	var lengths:=PackedFloat32Array([0.0])
	var total:=0.0
	var prior_direction:=Vector2i.ZERO
	for i in range(0,data.size(),3):
		var direction:=Vector2i(data[i],data[i+1])
		var run_length:=int(data[i+2])
		if direction==Vector2i.ZERO or maxi(absi(direction.x),absi(direction.y))!=1 or run_length<=0 or cells.size()+run_length>249885:return {"valid":false,"record":{}}
		if i>0 and direction!=prior_direction:
			var point:=Vector2(cell)/4.0
			total+=corners[-1].distance_to(point)
			corners.append(point);lengths.append(total)
		for _j in run_length:
			cell+=direction
			cells.append(cell)
		prior_direction=direction
	if cell!=Vector2i(key.z,key.w):return {"valid":false,"record":{}}
	if cells.size()>1:
		var point:=Vector2(cell)/4.0
		total+=corners[-1].distance_to(point)
		corners.append(point);lengths.append(total)
	return {"valid":true,"record":{"cells":cells,"corners":corners,"distance":total,"lengths":lengths}}

func _route_cells(a: Vector2i, b: Vector2i) -> Dictionary:
	# Plans that map to the same walkable cells share the route. Walking is
	# symmetric on this unweighted grid, so a known return path needs no A*.
	var key := Vector4i(a.x,a.y,b.x,b.y)
	if cache.has(key): return cache[key]
	var reverse := Vector4i(b.x,b.y,a.x,a.y)
	var result := {}
	if cache.has(reverse):
		var prior: Dictionary = cache[reverse]
		result = reverse_route_record(prior)
	else:
		var decoded:Dictionary={}
		if catalog_matches and StaticCatalog.PATHS.has(key):decoded=catalog_record(key,StaticCatalog.PATHS[key])
		if decoded.get("valid",false):
			catalog_hits+=1
			result=decoded.record
		else:
			var cells:Array[Vector2i]=active_grid.get_id_path(a,b)
			if catalog_capture_requested and (catalog_capture.size()<CATALOG_CAPTURE_LIMIT or catalog_capture.has(key)):catalog_capture[key]=cells
			result=route_record(cells)
	cache[key] = result
	route_keys.append(key)
	if route_keys.size() > CACHE_LIMIT: cache.erase(route_keys.pop_front())
	return result

func duration(from: String, target: String, roads, id := 0, from_room := 0, to_room := 0, from_slot := -1, to_slot := -1) -> int:
	var perf_started := Telemetry.span_start()
	var result := _duration_profiled(from,target,roads,id,from_room,to_room,from_slot,to_slot)
	Telemetry.span_end(&"pathfinding",perf_started)
	return result

func _duration_profiled(from: String, target: String, roads, id: int, from_room: int, to_room: int, from_slot: int, to_slot: int) -> int:
	reset_for(roads)
	var a = entrance(from,roads,id,from_room,from_slot if from_slot < 24 else -1)
	var b = entrance(target,roads,id,to_room,to_slot if to_slot < 24 else -1)
	if a == null or b == null: return -1
	var key := Vector4i(a.x,a.y,b.x,b.y)
	if duration_cache.has(key): return int(duration_cache[key])
	var info := _route_cells(a,b)
	var estimate := -1 if info.is_empty() else maxi(1,ceili(float(info.distance)/METERS_PER_MINUTE))
	duration_cache[key] = estimate
	duration_keys.append(key)
	if duration_keys.size() > DURATION_CACHE_LIMIT: duration_cache.erase(duration_keys.pop_front())
	return estimate


# Keep the navigation result which was already resolved to select nearby
# residents. A snapshot may then forecast only its selected walking rows
# without repeating entrance lookup, route cache lookup and bsearch.
static func _forecast(corners: PackedVector2Array,lengths: PackedFloat32Array,meter: float,idx: int,pace: float) -> Array:
	var motion := []
	if pace > 0.001:
		for j in range(idx,mini(idx+4,corners.size())):
			var seconds := (lengths[j]-meter)/pace
			motion.append([corners[j].x,corners[j].y,seconds])
			if seconds >= 1.3: break
	return motion

func _sample_route(agent: Dictionary, from: String, target: String, roads, id: int)->Dictionary:
	reset_for(roads)
	var from_room := int(agent.get("from_home_id",0))
	var to_room := int(agent.get("target_home_id",0))
	var from_slot := int(agent.get("from_point_slot",-1))
	var to_slot := int(agent.get("point_slot",-1))
	var memo: Array = sample_memo.get(id,[])
	if not memo.is_empty() and memo[0]==from and memo[1]==target and memo[2]==from_room and memo[3]==to_room and memo[4]==from_slot and memo[5]==to_slot and cache.has(memo[6]):
		return cache[memo[6]]
	var info := route(from,target,roads,id,from_room,to_room,from_slot,to_slot)
	if resolved_valid:
		if not sample_memo.has(id) and sample_memo.size()>=SAMPLE_MEMO_LIMIT:
			sample_memo.erase(sample_memo.keys().front())
		sample_memo[id]=[from,target,from_room,to_room,from_slot,to_slot,resolved_key]
	else:
		sample_memo.erase(id)
	return info

func sample(agent: Dictionary, minute: float, roads, look_ahead := false, retain_forecast := false) -> Dictionary:
	var place := str(agent.get("place","square"))
	var from := str(agent.get("from",place))
	var target := str(agent.get("target",place))
	var id := int(agent.get("id",0))
	var start := float(agent.get("start",minute))
	var eta := float(agent.get("eta",minute))
	if agent.get("phase") == "travel" and eta > start:
		var info := _sample_route(agent,from,target,roads,id)
		if not info.is_empty():
			var fraction := clampf((minute-start)/(eta-start),0.0,1.0)
			var corners: PackedVector2Array = info.corners
			var lengths: PackedFloat32Array = info.lengths
			if corners.size() == 1 or fraction >= 1.0:
				return {"p":corners[-1],"fraction":fraction,"walking":false,"next":[]}
			var meter := fraction*float(info.distance)
			var idx := clampi(lengths.bsearch(meter,false),1,lengths.size()-1)
			var pos := corners[idx-1].lerp(corners[idx],inverse_lerp(lengths[idx-1],lengths[idx],meter))
			var motion := []
			var pace := float(info.distance)/(eta-start)*GAME_MINUTES_PER_SECOND
			if look_ahead:
				motion = _forecast(corners,lengths,meter,idx,pace)
			var walking := fraction < 1.0 and pace > 0.01
			var result := {"p":pos,"fraction":fraction,"walking":walking,"next":motion}
			if retain_forecast and walking:
				result["_forecast"] = [corners,lengths,meter,idx,pace]
			return result
	var arrived_room := int(agent.get("place_home_id",0))
	# Pre-field worlds still resume an invisible legally assigned home.
	if arrived_room == 0 and bool(agent.get("is_inside",false)) and agent.get("task") in NpcHousing.HOME_TASKS and str(agent.get("home","")) == place:
		arrived_room = int(agent.get("home_id",0))
	var stopped = entrance(place,roads,id,arrived_room,int(agent.get("place_point_slot",-1)))
	if stopped == null: stopped = entrance(place,roads,id,arrived_room)
	if stopped == null: return {"p":Vector2.INF,"fraction":1.0,"walking":false,"next":[]}
	return {"p":Vector2(stopped)/4.0,"fraction":1.0,"walking":false,"next":[]}

func position(agent: Dictionary, minute: float, roads) -> Vector2:
	return sample(agent,minute,roads).p

func snapshot(world: Dictionary, player: Dictionary, minute: float, roads) -> Dictionary:
	var population: Dictionary = world.get("npc_047",{}).get("agents",{})
	var here: Vector2 = City.PLACES.get(player.get("place","square"),City.PLACES.square)[1]
	if player.has("tx") and player.has("tz"): here = Vector2(float(player.tx),float(player.tz))/4.0
	var limit_sq := VISIBLE_RADIUS*VISIBLE_RADIUS
	var nearby: Array = []
	var family := {}
	var conversation := {}
	for p in world.get("players",{}).values():
		family[str(p.get("household",{}).get("id",""))] = true
		for member in p.get("lineage",[]):
			if member is Dictionary: family[str(member.get("id",""))] = true
	if player.get("place") == "home" and int(player.get("room",0)) > 0:
		return {} # Player is already in an instanced home, not in the street viewport.
	for token in population:
		var a: Dictionary = population[token]
		if family.has(token) or (a.get("is_inside",false) and a.get("phase") != "travel"): continue
		var x := sample(a,minute,roads,false,true)
		var pos: Vector2 = x.p
		if not pos.is_finite(): continue
		var d := pos.distance_squared_to(here)
		if a.get("phase") == "active" and a.get("task") == "social" and int(a.get("point_slot",-1)) in range(6,12):
			conversation["%s/%d" % [a.place,int(a.point_slot)]] = pos
		if d < limit_sq: nearby.append([d,token,x])
	nearby.sort_custom(func(a,b): return a[0] < b[0] if a[0] != b[0] else int(a[1]) < int(b[1]))
	var view := {}
	var reserved_seats := {}
	for item in nearby.slice(0,MAX_ROWS):
		var a: Dictionary = population[item[1]]
		var x: Dictionary = item[2]
		# Only retained on-screen routes need a short client interpolation forecast.
		if x.walking:
			var f: Array = x._forecast
			x.next = _forecast(f[0],f[1],f[2],f[3],f[4])
		var pos: Vector2 = x.p
		var traveling: bool = a.get("phase") == "travel"
		var goal := str(a.get("target",a.get("place","square"))) if traveling else str(a.get("place","square"))
		var move: Array = x.next
		var task := str(a.get("task","idle"))
		var label := "В пути" if x.walking else "У входа" if traveling else str(TASKS.get(task,"В городе"))
		var assigned := int(a.get("point_slot",-1))
		var slot := assigned-18 if assigned in range(18,22) else posmod(int(a.get("id",0)),4)
		var seat := not traveling and goal == "park" and task == "rest" and pos.distance_squared_to(Posture.park_approach(slot)) <= 1.0 and not reserved_seats.has(slot)
		if seat: reserved_seats[slot] = true
		var action := Posture.choose(task,goal,seat) if not traveling else "idle"
		var heading := 0.0
		var fixed := seat or (not traveling and assigned in range(0,6) and task in ["order","eat_cafe","eat"])
		var heading_known := false
		if not traveling and task == "social" and assigned in range(6,12):
			var partner: Vector2 = conversation.get("%s/%d" % [goal,assigned^1],Vector2.INF)
			if partner.is_finite() and pos.distance_to(partner) <= 1.2:
				heading = atan2(partner.x-pos.x,partner.y-pos.y)
				fixed = true
				heading_known = true
			else: action = "idle"
		elif not traveling and task == "order" and assigned in range(0,6):
			heading = PI
			heading_known = true
		if seat:
			heading = Posture.seat_heading(slot)
			heading_known = true
		var uniform := ""
		if not x.walking and task == "work":
			uniform = {"Бариста":"barista","Курьер":"courier","Продавец":"clerk","Экономист":"office","Бухгалтер":"office","Уборщик":"cleaner"}.get(a.get("job",""),"")
		view[item[1]] = [goal,label,str(a.get("from",goal)),x.fraction,[pos.x,pos.y],x.walking,false,
			move[0].slice(0,2) if not move.is_empty() else [pos.x,pos.y],float(move[0][2]) if not move.is_empty() else 0.0,
			("%s %s" % [a.get("name",""),a.get("surname","")]).strip_edges(),int(a.get("look",0)),a.get("style",[]),int(a.get("age",24)),uniform,move,action,heading if heading_known else null,fixed]
	return view

static func bounded(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= low and float(value) <= high

static func valid_public_row(row: Variant) -> bool:
	if not row is Array or row.size() < 14: return false
	if not City.PLACES.has(row[0]) or not City.PLACES.has(row[2]) or not row[1] is String: return false
	if not row[4] is Array or row[4].size()!=2 or not bounded(row[4][0],-64.0,98.0) or not bounded(row[4][1],-44.0,70.0): return false
	if not row[5] is bool or not row[6] is bool or not row[7] is Array or row[7].size()!=2: return false
	if not bounded(row[7][0],-64,98) or not bounded(row[7][1],-44,70) or not bounded(row[8],0,3600.0): return false
	if not row[9] is String or row[9].length()>161 or not bounded(row[10],0,2) or not row[11] is Array or row[11].size()>8 or not bounded(row[12],0,125) or not row[13] is String: return false
	for index in row[11]:
		if not bounded(index,0,255): return false
	if row.size() > 14:
		if not row[14] is Array or row[14].size()>4: return false
		var previous := -1.0
		for trip in row[14]:
			if not trip is Array or trip.size()!=3 or not bounded(trip[0],-64,98) or not bounded(trip[1],-44,70) or not bounded(trip[2],0,3600.0) or float(trip[2])<previous: return false
			previous = float(trip[2])
	if row.size()>15 and row[15] not in Posture.MODES: return false
	if row.size()>16 and row[16] != null and not bounded(row[16],-PI,PI): return false
	if row.size()>17 and not row[17] is bool: return false
	if row.size()>18: return false
	return true

static func motion(row: Array, elapsed: float) -> Array:
	var origin := Vector2(float(row[4][0]),float(row[4][1]))
	if not bool(row[5]) or row.size() < 9: return [origin,Vector2.ZERO]
	var points: Array = row[14] if row.size() > 14 else [[row[7][0],row[7][1],row[8]]]
	var begin := 0.0
	var t := maxf(0.0,elapsed)
	for point in points:
		var end := float(point[2])
		var target := Vector2(float(point[0]),float(point[1]))
		if t <= end and end > begin + 0.001:
			var speed := (target-origin)/(end-begin)
			return [origin+speed*(t-begin),speed]
		origin = target
		begin = end
	return [origin,Vector2.ZERO]
