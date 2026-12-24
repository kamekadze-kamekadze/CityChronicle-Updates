extends RefCounted
## Read and decode each real rig, motion library and shared PBR catalog before
## CharacterVisual asks for it. SceneTree and skeleton binding stay on main.
## Size is bounded by the closed set of authored resources, never resident IDs.
const Pro=preload("res://professional_character_049.gd")
const Dir:=Pro.VARIANTS
const SHARED:=[
	Pro.HAIR_PREPARED_PATH,Dir+"prepared_garments_0496.res",Dir+"prepared_headwear_0496_glasses.res",
	Dir+"prepared_headwear_0496_hat_1.res",Dir+"prepared_headwear_0496_hat_2.res",Dir+"prepared_headwear_0496_hat_3.res",
	Dir+"skin_face_normalized.png",Dir+"skin_blush_normalized.png",Dir+"hair_neutral.png",Dir+"scalp_neutral.png",
	Dir+"iris_brown.png",Dir+"iris_blue.png",Dir+"iris_green.png",Dir+"iris_dark.png","res://benchmark/character482_assets/normal_weave.png"]
const MAX_IN_FLIGHT:=2
var queue:Array[String]=[]
var pending:Dictionary={}
var loaded:Dictionary={}
var failed:Dictionary={}
var families:Dictionary={}
var base_ready:=false

func _push(p:String)->void:
	if not loaded.has(p) and not failed.has(p) and not pending.has(p) and p not in queue:queue.append(p)

func request(look:Dictionary,lod:int)->bool:
	if not base_ready:
		for path in SHARED:_push(path)
	var family:=Pro.variant_key(look)
	var key:=family+("/full" if lod==0 else "/lod")
	if not families.has(key):
		var full:=lod==0
		var path: String
		var motion: String
		if family=="female_young":
			path=Pro.FULL if full else Pro.LOD
			motion=Pro.MOTION
		else:
			path=Dir+family+("/arianna_483.glb" if full else "/arianna_483_lod.glb")
			motion=Dir+family+"/motion.res"
		families[key]=[path,motion]
		_push(path);_push(motion)
	for p in families[key]:
		if not loaded.has(p):return false
	return base_ready and failed.is_empty()

func poll()->void:
	for p:String in pending.keys():
		var status:=ResourceLoader.load_threaded_get_status(p)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		pending.erase(p)
		if status!=ResourceLoader.THREAD_LOAD_LOADED:
			failed[p]=status;continue
		# Never wait on an in-progress load on the render thread.
		var held:=ResourceLoader.load_threaded_get(p)
		if held:loaded[p]=held
		else:failed[p]=status
	while pending.size()<MAX_IN_FLIGHT and not queue.is_empty():
		var p:String=queue.pop_front()
		var err:=ResourceLoader.load_threaded_request(p,"",false)
		if err==OK:pending[p]=true
		else:failed[p]=err
	if not base_ready:
		base_ready=true
		for p in SHARED:
			if not loaded.has(p):
				base_ready=false;break
