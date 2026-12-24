extends RefCounted
## Main-thread, inclusive instrumentation, bounded history.
const LIMIT:=512
static var current:Dictionary={}
var rows:Array=[]
var total:=0
func begin(reason:String,id:int,hit:bool):
	current={"frame":Engine.get_process_frames(),"ticks_us":Time.get_ticks_usec(),"reason":reason,"resident_id":id+8,"retained_hit":hit,"stages_us":{},"loads":[]}
static func start()->int:
	return Time.get_ticks_usec() if not current.is_empty() else 0
static func end(label:StringName,t:int):
	if t:current.stages_us[label]=int(current.stages_us.get(label,0))+Time.get_ticks_usec()-t
static func load_exact(path:String)->Resource:
	if current.is_empty():return ResourceLoader.load(path)
	var cached:=ResourceLoader.has_cached(path)
	var t:=Time.get_ticks_usec()
	var value:=ResourceLoader.load(path)
	var spent:=Time.get_ticks_usec()-t
	current.loads.append({"path":path,"engine_cache_hit":cached,"us":spent})
	current.stages_us["resource_load"]=int(current.stages_us.get("resource_load",0))+spent
	return value
func finish():
	if current.is_empty():return
	current.wall_us=Time.get_ticks_usec()-int(current.ticks_us)
	if rows.size()<LIMIT:rows.append(current)
	else:rows[total%LIMIT]=current
	total+=1
	current={}
func snapshot()->Dictionary:
	var chronological:Array=rows.duplicate()
	if total>LIMIT:
		var i:=total%LIMIT
		chronological=rows.slice(i)+rows.slice(0,i)
	return {"total_events":total,"overwritten":maxi(total-LIMIT,0),"events":chronological,"unit":"inclusive CPU wall us; scopes and actual resource loads overlap, do not sum"}
