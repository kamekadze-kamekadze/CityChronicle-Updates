extends RefCounted
## Exact immutable paths used by the stock LOD2 prewarm outside the visible ring.
const Pro=preload("res://professional_character_049.gd")
const LIMIT:=2
const HOLD:=8
var pending:Dictionary={}
var held:Dictionary={}
var failed:Dictionary={}
var attempted:Dictionary={}
var covered:Dictionary={}
var requests:=0
var completed:=0
var pending_peak:=0
var collect_us:=0
var request_us:=0
var issued_frame:=-1
var issued:=0
func poll():
	for path in pending.keys():
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var t:=Time.get_ticks_usec()
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var resource:=ResourceLoader.load_threaded_get(path)
			if resource:
				if held.size()>=HOLD:held.erase(held.keys()[0])
				held[path]=resource;completed+=1
			else:failed[path]=true
		else:
			if status==ResourceLoader.THREAD_LOAD_FAILED:ResourceLoader.load_threaded_get(path)
			failed[path]=true
		pending.erase(path)
		collect_us+=Time.get_ticks_usec()-t
func drain():
	if pending.is_empty():return
	var tree:=Engine.get_main_loop() as SceneTree
	if tree:tree.process_frame.connect(_drain_tick.bind(self),CONNECT_ONE_SHOT)
func _drain_tick(keeper):
	keeper.poll()
	keeper.drain()
func ready(look:Dictionary)->bool:
	var key:=Pro.variant_key(look)
	var base:=Pro.VARIANTS+key
	var paths:Array[String]=[Pro.LOD if key=="female_young" else base+"/arianna_483_lod.glb",Pro.MOTION if key=="female_young" else base+"/motion.res"]
	if int(look.get("hat",0))==0 and int(look.get("hair_shape",0))!=0:
		paths.append(Pro.HAIR_PREPARED_PATH)
		paths.append(base+"/hair_"+str(look.hair_shape)+"/arianna_483_lod.glb")
	var all_ready:=true
	for path in paths:
		if failed.has(path):continue
		if pending.has(path):all_ready=false;continue
		if ResourceLoader.has_cached(path) or attempted.has(path):continue
		if issued_frame!=Engine.get_process_frames():
			issued_frame=Engine.get_process_frames();issued=0
		all_ready=false
		if pending.size()>=LIMIT or issued>=LIMIT:continue
		var t:=Time.get_ticks_usec()
		var err:=ResourceLoader.load_threaded_request(path,"",false,ResourceLoader.CACHE_MODE_REUSE)
		request_us+=Time.get_ticks_usec()-t
		issued+=1;attempted[path]=true
		if err==OK:
			requests+=1;pending[path]=true;pending_peak=maxi(pending_peak,pending.size())
		else:failed[path]=true
	return all_ready
func stats()->Dictionary:
	return {"requests":requests,"completed":completed,"failed":failed.size(),"pending":pending.size(),"held":held.size(),"pending_peak":pending_peak,"request_us":request_us,"collect_us":collect_us}
