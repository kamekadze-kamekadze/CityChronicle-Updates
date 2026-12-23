extends SceneTree
const Life=preload("res://npc_life_047.gd")
const C=preload("res://npc_capacity_0471.gd")
const Save=preload("res://world_save.gd")
func book(world:Dictionary)->Dictionary:
	var b:Dictionary={}
	for a in world.npc_047.agents.values():C.reserve(b,a,1)
	return b
func _initialize():
	var world:Dictionary={"version":1,"seconds":0.0,"players":{}}
	Life.ensure(world,480,176,true)
	var ctx:Dictionary={"cafe_available":true,"cafe_owner":9,"cafe_price":275,"route_minutes":func(_a,_b):return 2}
	for m in range(485,511,5):Life.step(world,m,ctx)
	var result:Dictionary=Save.decode(Save.encode(world,Save.metadata(world,{},1800000000)))
	if result.status!="ok":printerr("FAIL envelope");quit(1);return
	var loaded:Dictionary=result.world
	if book(loaded)!=book(world):printerr("FAIL rebuilt book");quit(2);return
	var ids: Array=world.npc_047.agents.keys()
	var restored_ids: Array=loaded.npc_047.agents.keys()
	var different:=0
	for i in ids.size():
		if ids[i]!=restored_ids[i]:different+=1
	# Counterfactual diagnostic only: same decoded world, original order restored.
	var reordered:Dictionary=loaded.duplicate(true)
	var agents:Dictionary={}
	for id in ids:agents[id]=reordered.npc_047.agents[id]
	reordered.npc_047.agents=agents
	var diverge:=-1
	var reordered_matches:=true
	for m in range(515,541,5):
		Life.step(world,m,ctx);Life.step(loaded,m,ctx);Life.step(reordered,m,ctx)
		if JSON.parse_string(JSON.stringify(reordered.npc_047))!=JSON.parse_string(JSON.stringify(world.npc_047)):reordered_matches=false
		if diverge==-1 and JSON.parse_string(JSON.stringify(world.npc_047))!=JSON.parse_string(JSON.stringify(loaded.npc_047)):diverge=m
	print("P14_ROSTER_RELOAD moved_ids=",different,"/176 first_post_load_divergence=",diverge," restoring_order_matches_continuous=",reordered_matches," loaded_state=",JSON.stringify(loaded.npc_047).sha256_text()," book=",JSON.stringify(book(loaded)).sha256_text())
	var state_hash:=JSON.stringify(loaded.npc_047).sha256_text()
	var book_hash:=JSON.stringify(book(loaded)).sha256_text()
	if state_hash!="c2a7df6efcaaddd1798e8e5eaa64794c1dea1f9a9d2e1e02d6309ef507c8e539" or book_hash!="cb3431a0b4156c02bc776e9bf2bb2988786fd8018d96e205454442cbc7a02815":
		printerr("FAIL restored state differs from pinned P1.3");quit(3);return
	print("P14_ROSTER_RELOAD_PASS")
	quit()
