extends RefCounted
## One census per five in-game minutes; updates are independent of render radius.
const CafeSlots := 6
const ShopSlots := 4
const Locations := ["square","park","lilac","east_exit","west_exit","quay","court","vista","gallery","arcade","roses","pines","camp","marina","peak"]
const RestPlaces := ["park","square","lilac","quay","court"]
const SocialPlaces := ["square","park","lilac","quay","court","vista"]

static func pool(task: String, place: String, private_job := false) -> Array:
	match task:
		"order","eat_cafe": return [0,CafeSlots] if place == "cafe" else []
		"eat": return [0,ShopSlots] if place in ["market","bakery"] else []
		"social": return [6,6] if place in SocialPlaces else []
		"leisure": return [12,6] if place in Locations else []
		"rest": return [18,4] if place in RestPlaces else []
		"work": return [24,1] if private_job else [25,40]
	return []

static func claim_key(a: Dictionary) -> String:
	var moving: bool = a.phase == "travel"
	return str(a.target if moving else a.place)

static func reserve(book: Dictionary, a: Dictionary, delta: int) -> void:
	var place := claim_key(a)
	var limits := pool(str(a.task),place,int(a.get("employment_owner",0)) > 0 and place == "cafe")
	if limits.is_empty(): return
	var slot := int(a.get("point_slot",-1))
	if not book.has(place): book[place] = {}
	var entries: Dictionary = book[place]
	var key := slot if slot >= int(limits[0]) and slot < int(limits[0])+int(limits[1]) else -1-int(limits[0])
	var value := int(entries.get(key,0))+delta
	if value <= 0: entries.erase(key)
	else: entries[key] = value

static func free_count(book: Dictionary, place: String, first: int, count: int) -> int:
	var entries: Dictionary = book.get(place,{})
	var occupied := int(entries.get(-1-first,0))
	for key in entries:
		if int(key) >= first and int(key) < first+count: occupied += 1
	return maxi(0,count-occupied)

static func vacancies(book: Dictionary, task: String, place: String, private_job: bool, id: int) -> Array:
	var limits := pool(task,place,private_job)
	if limits.is_empty(): return [-1]
	if free_count(book,place,int(limits[0]),int(limits[1])) == 0: return []
	var entries: Dictionary = book.get(place,{})
	var first := int(limits[0])
	var count := int(limits[1])
	var free: Array = []
	var preferred := 0 if first in [0,6] else posmod(id,count)
	for i in count:
		var slot := first + posmod(i+preferred,count)
		if not entries.has(slot): free.append(slot)
	# Residents already en route in old saves count against capacity without reassigning their paths.
	var legacy := mini(free.size(),int(entries.get(-1-first,0)))
	if legacy > 0: free.resize(free.size()-legacy)
	return free

static func defined_point(place: String, slot: int, base: Vector2) -> Vector2:
	if slot < 0 or slot >= 24: return Vector2.INF
	if slot < 6 and place == "cafe":
		# Two lines of marked waiting positions away from the entrance x=-6 and counter.
		return Vector2(-8.25 + (slot % 2)*1.0, -1.75+int(slot/2)*0.75)
	if slot < 6 and place in ["market","bakery"]:
		return base+Vector2((-1.45 if slot%2==0 else 1.45),0.65+int(slot/2)*0.9)
	if slot in range(6,12):
		var anchor := Vector2(-3.4,2.75) if place=="square" else Vector2(-2.9,13.5) if place=="park" else base+Vector2(-2.0,-0.75)
		return anchor+Vector2(0.87*(slot%2),1.05*int((slot-6)/2))
	if slot in range(12,18):
		var anchor := Vector2(3.75,2.6) if place=="square" else Vector2(2.25,13.6) if place=="park" else base
		return anchor+Vector2(0.86*((slot-12)%3-1),1.05*int((slot-12)/3))
	if slot in range(18,22) and place in RestPlaces:
		# Outdoor standing rest pads, separate from social/leisure pads and paths.
		var anchor := Vector2(5.8,3.1) if place=="square" else base+Vector2(1.6,-0.65)
		return anchor+Vector2(0.9*(slot%2),0.9*int((slot-18)/2))
	return Vector2.INF
