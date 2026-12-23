extends SceneTree
## Headless; all state is temporary. BASE_DIGEST is captured using untouched P1.3.
## Ordinary untyped book callers keep their exact int(key) coercion semantics.
const Life = preload("res://npc_life_047.gd")
const Save = preload("res://world_save.gd")
const City = preload("res://city.gd")
const C = preload("res://npc_capacity_0471.gd")
const TASKS := ["order","eat_cafe","eat","social","leisure","rest","work","sleep","unknown"]
const PLACES := ["cafe","market","bakery","park","square","gallery","home"]
const BASE_DIGEST := "36ca56064f4724b6b80ad18d6eb4984ef39e2e63784eeaa73f71a3a71b883187"
var failed := false
var capacity_script: Script = C

func check(condition: bool, label: String) -> void:
	if not condition:
		if not failed: printerr("P14_FAIL ",label)
		failed = true

func actor(id: int, slot: int, target: String = "cafe") -> Dictionary:
	return {"id":id,"phase":"travel","task":"order","place":"square","target":target,"point_slot":slot}

func test_book(typed: bool) -> void:
	var book := {}
	for slot in 5: add(book,actor(slot,slot),1,typed)
	# Two contenders are processed in Host order, each sees the preceding write.
	var choices := C.vacancies(book,"order","cafe",false,7)
	check(choices == [5],"last café position")
	add(book,actor(7,choices[0]),1,typed)
	check(C.vacancies(book,"order","cafe",false,8).is_empty(),"no second winner")
	# Duplicate holders (possible old save): releasing one does not reopen slot.
	add(book,actor(9,5),1,typed); add(book,actor(7,5),-1,typed)
	check(C.free_count(book,"cafe",0,6) == 0,"duplicate release")
	add(book,actor(9,5),-1,typed)
	check(C.vacancies(book,"order","cafe",false,8) == [5],"cancel/rebook")
	add(book,actor(8,5),1,typed)
	add(book,actor(8,5),-1,typed)
	add(book,actor(7,-1),1,typed)
	check(C.vacancies(book,"order","cafe",false,8).is_empty(),"legacy claim")
	# Remove the object with outstanding claims; no external cache may outlive it.
	var old_venue: WeakRef
	if book.cafe is Object:old_venue=weakref(book.cafe)
	book.erase("cafe")
	if old_venue!=null:check(old_venue.get_ref()==null,"erased venue released, not retained by global cache")
	check(C.vacancies(book,"order","cafe",false,8) == [0,1,2,3,4,5],"object removed")
	add(book,actor(10,3),1,typed)
	check(C.free_count(book,"cafe",0,6) == 5,"recreate venue")
	if typed:
		var venue=book.cafe
		if venue is Dictionary:check(venue.get_typed_key_builtin()==TYPE_INT,"int keys")
		else:
			for group in venue.pools.values():check(group.get_typed_key_builtin()==TYPE_INT,"int group keys")

func add(book: Dictionary, a: Dictionary, delta: int, typed: bool) -> void:
	if typed: capacity_script.call("reserve",book,a,delta,true)
	else: C.reserve(book,a,delta)

func census(actors: Array, typed: bool) -> Dictionary:
	var book := {}
	for a in actors: add(book,a,1,typed)
	return book

func canonical(book: Dictionary, place: String) -> Dictionary:
	var venue=book.get(place,{})
	if venue is Dictionary:return venue
	var result:Dictionary={}
	for group in venue.pools.values():
		for slot in group:result[slot]=group[slot]
	return result

func same_counts(a: Dictionary, b: Dictionary) -> bool:
	for p in PLACES:
		if canonical(a,p) != canonical(b,p): return false
	return true

func churn(typed: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49614
	var actors: Array = []
	for i in 176: actors.append(actor(i,-1))
	var book := census(actors,typed)
	var trace: Array = []
	var peak_places := 0
	var peak_keys := 0
	for tick in 8192:
		var ix := rng.randi_range(0,actors.size()-1)
		var a: Dictionary = actors[ix]
		add(book,a,-1,typed)
		a.task = TASKS[rng.randi_range(0,TASKS.size()-1)]
		a.target = PLACES[rng.randi_range(0,PLACES.size()-1)]
		a.place = PLACES[rng.randi_range(0,PLACES.size()-1)]
		a.phase = "travel" if tick & 1 else "active"
		a.employment_owner = int(tick % 5 == 0)
		var p := C.claim_key(a)
		var slots := C.vacancies(book,a.task,p,p=="cafe" and a.employment_owner>0,ix)
		a.point_slot = slots[0] if not slots.is_empty() and tick % 11 else -1
		add(book,a,1,typed)
		if tick % 32 == 0 or tick == 8191:
			var rebuilt := census(actors,typed)
			check(same_counts(book,rebuilt),"incremental vs full census tick %s"%tick)
			if typed: check(same_counts(book,census(actors,false)),"canonical held claims vs independent flat census tick %s"%tick)
			var key_count := 0
			for place in book: key_count += canonical(book,place).size()
			peak_places = maxi(peak_places,book.size()); peak_keys = maxi(peak_keys,key_count)
			check(key_count<=actors.size() and book.size()<=PLACES.size(),"bounded live occupancy")
			var observations := []
			for place in PLACES:
				for task in TASKS:
					var priv: bool = tick%3 == 0 and place=="cafe"
					var pool := C.pool(task,place,priv)
					var available := C.free_count(book,place,pool[0],pool[1]) if not pool.is_empty() else -1
					observations.append([available,C.vacancies(book,task,place,priv,ix)])
			trace.append([observations,JSON.stringify(actors).sha256_text()])
		if tick%1024 == 1023:
			# The save stores actors, not the dictionary. JSON changes numbers to
			# floats as on load. Rebuild and continue WITHOUT using the prior book.
			actors = JSON.parse_string(JSON.stringify(actors))
			var restored := census(actors,typed)
			check(same_counts(restored,book),"serialized occupancy on reload")
			book = restored
	return [JSON.stringify(trace).sha256_text(),peak_places,peak_keys]

func customers(w: Dictionary) -> Array:
	var result := []
	var used := {}
	for a in w.npc_047.agents.values():
		if a.task == "order":
			var slot := int(a.point_slot)
			check(slot>=0 and slot<6 and not used.has(slot),"real café customer slot conflict")
			used[slot] = true
			result.append([int(a.id),slot])
	return result

func cafe_lifecycle() -> void:
	# Fixed venues cannot be deleted by gameplay. The real lifecycle is closure
	# of a trading café with active bookings and later reopening by the Host.
	var w := {"version":1,"seconds":0.0,"players":{}}
	Life.ensure(w,620,10)
	for a in w.npc_047.agents.values():
		for k in a.needs: a.needs[k] = 5
		a.needs.hunger=100; a.needs.thirst=100; a.needs.fun=100
		a.traits.curious=90; a.traits.thrifty=20; a.work=""; a.until=620
		a.last_cafe=-180; a.place="square"; a.target="square"; a.cash=1000
	var ctx := {"cafe_available":true,"cafe_owner":9,"cafe_price":275,"closed":["market","bakery"],"route_minutes":func(_a,_b):return 2}
	Life.step(w,630,ctx)
	var active := customers(w)
	check(active.size()>0 and active.size()<=6,"real café admitted customers")
	var meta: Dictionary=Save.metadata(w,{},1800000000)
	var bytes: PackedByteArray=Save.encode(w,meta)
	var result: Dictionary=Save.decode(bytes)
	check(result.status=="ok","production save envelope with active bookings")
	if result.status!="ok":return
	var loaded: Dictionary=result.world
	check(customers(loaded)==active,"booked IDs and points restored")
	ctx.cafe_available=false
	Life.step(w,635,ctx); Life.step(loaded,635,ctx)
	check(customers(w).is_empty() and customers(loaded).is_empty(),"actual café closed")
	for a in loaded.npc_047.agents.values():
		check(a.cash==1000 and not a.has("order_id"),"no charge or retained order on closure")
	ctx.cafe_available=true
	var trace: Array=[active]
	var reopened := false
	for m in range(640,3521,5):
		Life.step(w,m,ctx); Life.step(loaded,m,ctx)
		check(JSON.parse_string(JSON.stringify(w.npc_047)) == JSON.parse_string(JSON.stringify(loaded.npc_047)),"live vs disk-loaded continued simulation at %s"%m)
		var now := customers(loaded)
		if not now.is_empty():
			trace.append([m,now]);reopened=true;break
	check(reopened,"real café rebooking after reopen without injecting occupants")
	var digest := JSON.stringify(trace).sha256_text()
	print("P14_LIFECYCLE ",trace," digest=",digest)
	check(digest=="4f0940cd51c33006e0591a0aacde73313f7f43d65559cf8e0ca4c5743b18414a","P1.3 lifecycle oracle")

func arbitrary_ranges() -> void:
	var flat: Dictionary={}
	var local: Dictionary={}
	for slot in range(-1,10):
		var a:=actor(slot,slot)
		add(flat,a,1,false);add(local,a,1,true)
	for start in range(-10,71):
		for width in [-1,0,1,4,6,17,40,80]:
			check(C.free_count(flat,"cafe",start,width)==C.free_count(local,"cafe",start,width),"arbitrary range %s:%s"%[start,width])

func _initialize() -> void:
	cafe_lifecycle()
	var mixed := {"cafe":{"0":1,0:1,2:1,3:1,4:1,5:1}}
	check(C.free_count(mixed,"cafe",0,6)==0 and C.vacancies(mixed,"order","cafe",false,4).is_empty(),"generic duplicate int-coercible key counts")
	var pool := C.pool("work","cafe",true)
	pool[0] = 999
	check(C.pool("work","cafe",true)==[24,1],"independent mutable public pool")
	test_book(false)
	var generic := churn(false)
	print("P14_GENERIC_ORACLE ",generic)
	check(generic[0] == BASE_DIGEST,"pinned P1.3 observations")
	var arity := 0
	for method in capacity_script.get_script_method_list():
		if method.name == "reserve": arity=method.args.size()
	if arity != 4:
		check(false,"integer bucket constructor not implemented")
	else:
		var bookable: Dictionary=capacity_script.get_script_constant_map()["BOOKABLE"]
		for task in Life.TASKS:
			var any_pool := false
			for place in City.PLACES:
				for priv in [false,true]:
					if not C.pool(task,place,priv).is_empty(): any_pool=true
			check(bookable.has(task)==any_pool,"reserve fast filter vs pool domain: %s"%task)
		arbitrary_ranges()
		test_book(true)
		var optimized := churn(true)
		check(generic==optimized,"typed and generic churn/reload parity")
		print("P14_PRODUCTION_ORACLE ",optimized)
	if not failed: print("P14_CAPACITY_PARITY_PASS")
	quit(1 if failed else 0)
