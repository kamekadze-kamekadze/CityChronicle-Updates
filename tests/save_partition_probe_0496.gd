extends SceneTree
const Host=preload("res://host.gd")
const Save=preload("res://world_save.gd")
const Owner:="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
class Partition:
	var cached:Dictionary={}
	var hits:=0
	var copies:=0
	func capture(world:Dictionary)->Dictionary:
		var live=world.get("npc_047")
		if not live is Dictionary:return world.duplicate(true)
		if cached.is_empty() or live.get("minute")!=cached.get("minute") or live!=cached:
			cached=live.duplicate(true);copies+=1
		else:hits+=1
		var rest:=world.duplicate()
		rest.erase("npc_047")
		var detached:=rest.duplicate(true)
		detached.npc_047=cached
		return detached
func _initialize():run.call_deferred()
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc496-save-partition") or FileAccess.file_exists(Host.PATH):quit(2);return
	var h:=Host.new()
	if not h.start(Owner,false).is_empty():quit(3);return
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	var result:Array=[]
	for rep in 3:
		var partition:=Partition.new()
		var old_cost:Array=[]
		var candidate_cost:Array=[]
		var unchanged_cost:Array=[]
		var changed_cost:Array=[]
		var prior:Dictionary={}
		for i in 60:
			if (i%5!=0 if "--realistic" in OS.get_cmdline_user_args() else i%5==0):h.world.npc_047.minute+=5
			elif i%7==0:
				var a:Dictionary=h.world.npc_047.agents[str(i%176)]
				a.cash=int(a.cash)+1
			h.world.seconds+=1.0
			var reference:Dictionary
			var candidate:Dictionary
			var hits_before:=partition.hits
			for side in ([0,1] if i%2==0 else [1,0]):
				var t:=Time.get_ticks_usec()
				if side==0:
					reference=h.world.duplicate(true);old_cost.append(Time.get_ticks_usec()-t)
				else:
					candidate=partition.capture(h.world);var cost:=Time.get_ticks_usec()-t;candidate_cost.append(cost)
					if partition.hits>hits_before:unchanged_cost.append(cost)
					else:changed_cost.append(cost)
			var meta:Dictionary=Save.metadata(reference,{},123456)
			if candidate!=reference or Save.encode(candidate,meta)!=Save.encode(reference,meta):printerr("FAIL same-world bytes ",i);quit(4);return
			if not prior.is_empty():
				var held:Dictionary=prior.snapshot
				if Save.encode(held,prior.meta)!=prior.bytes:printerr("FAIL old snapshot mutated ",i);quit(5);return
			prior={"snapshot":candidate,"meta":meta,"bytes":Save.encode(candidate,meta)}
			# A concurrent worker must never observe this subsequent live mutation.
			h.world.players[Owner].cash+=1
		result.append({"rep":rep,"old_us":old_cost,"candidate_us":candidate_cost,"hits":partition.hits,"copies":partition.copies,"unchanged_us":unchanged_cost,"changed_us":changed_cost})
	print("SAVE_PARTITION_0496 ",JSON.stringify(result))
	quit()
