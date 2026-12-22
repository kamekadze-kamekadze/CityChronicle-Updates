extends RefCounted
## Cache only values derived from authoritative player snapshot + navigation
## revision. No gameplay state is owned by this presentation helper.
const MAX_GOALS := 32
var goals:Dictionary={}
var hits:=0
var misses:=0
var refresh_signature:Array=[]
var refresh_valid:=false

func clear()->void:
	goals.clear()
	refresh_signature.clear()
	refresh_valid=false

func target(roads, p:Dictionary)->Vector2i:
	var id:Variant=p.get("id")
	var key:Array=[p.get("place"),p.has("tx"),p.get("tx"),p.get("tz"),roads.revision]
	var entry:Variant=goals.get(id)
	if entry is Dictionary and entry.key==key:
		hits+=1
		return entry.goal
	misses+=1
	var goal:Vector2i=roads.target(p)
	if not goals.has(id) and goals.size()>=MAX_GOALS:goals.erase(goals.keys()[0])
	goals[id]={"key":key,"goal":goal}
	return goal

## Use exact deep equality, not stringify/hash of every estate snapshot.
## Store detached values only when UI-relevant state changes.
func refresh_needed(signature:Array)->bool:
	if refresh_valid and refresh_signature==signature:return false
	refresh_signature=signature.duplicate(true)
	refresh_valid=true
	return true
