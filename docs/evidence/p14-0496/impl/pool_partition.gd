extends SceneTree
## Group-size optimization requires disjoint pool ranges at each venue. Shared,
## identical pools (e.g. eat_cafe/order) are intentional. Test future definitions.
const C=preload("res://npc_capacity_0471.gd")
const L=preload("res://npc_life_047.gd")
const City=preload("res://city.gd")
func _initialize():
	var checks:=0
	var distinct:=0
	var tasks:Array=L.TASKS.duplicate()
	for t in C.BOOKABLE:
		if not t in tasks: tasks.append(t)
	for venue in City.PLACES:
		var roots:Dictionary={}
		var assigned:Dictionary={}
		for task in tasks:
			for priv in [false,true]:
				checks+=1
				var pool:=C.pool(task,venue,priv)
				if pool.is_empty():continue
				var first:int=pool[0]
				var width:int=pool[1]
				var expected:int=(C.CafeSlots if venue=="cafe" else C.ShopSlots) if first==0 else int(C.GROUP_WIDTHS.get(first,0))
				if first<0 or width<=0 or width!=expected or int(roots.get(first,width))!=width:
					printerr("P14_PARTITION_FAIL inconsistent pool width ",[venue,task,priv,pool,expected]);quit(1);return
				roots[first]=width
				for slot in range(first,first+width):
					if int(assigned.get(slot,first))!=first:
						printerr("P14_PARTITION_FAIL partially overlapping ranges ",[venue,slot,task,priv]);quit(2);return
					assigned[slot]=first
		distinct+=roots.size()
	print("P14_POOL_PARTITION_PASS combinations=",checks," disjoint venue groups=",distinct)
	quit()
