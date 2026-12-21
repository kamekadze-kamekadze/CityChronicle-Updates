extends SceneTree
const Social = preload("res://npc_social_047.gd")
var failed := 0

func test(check: bool, what: String) -> void:
	if not check:
		printerr("FAIL ",what)
		failed += 1

func npc(id: int, task := "leisure", place := "park") -> Dictionary:
	return {"id":id,"name":"Житель %d" % id,"look":0,"style":[],"job":"Официант","work":"cafe","home":"yard",
		"phase":"active","task":task,"place":place,"needs":{"social":80},"traits":{"social":70,"kind":73},
		"paid_day":-1}

func _initialize() -> void:
	var state := {"agents":{"0":npc(0),"1":npc(1),"2":npc(2),"3":npc(3,"leisure","square")}}
	var owner := {"id":1,"cash":120}
	var guest := {"id":2,"cash":30}
	var world := {"npc_047":state,"players":{"owner":owner,"guest":guest}}
	test(Social.valid(state),"old state without social support")
	test(Social.interact(world,owner,0,"meet",20,false)=="Подойдите к жителю ближе","no remote interactions")
	test(not state.has("social"),"remote attempt has no side effect")
	test(Social.interact(world,owner,0,"meet",20,true)=="Приятно познакомиться!","first in-person introduction")
	test(Social.interact(world,owner,0,"talk",21,true)=="Поговорите чуть позже","duplicate interactions cool down")
	test(owner.friends.has("0") and owner.friends["0"].love==0 and owner.cash==120,"retains old contacts, doesn't create romance or monetary change")
	test(Social.player_view(world,owner).contacts.size()==1 and Social.player_view(world,guest).contacts.is_empty(),"contact isolation")
	var visible: Dictionary = Social.player_view(world,owner).contacts[0]
	test(not visible.has("cash") and not visible.has("traits") and not visible.has("home"),"no NPC private fields")
	guest.friends = {"3":{"bond":42,"times":{"meet":17}}}
	test(Social.player_view(world,guest).contacts[0].id == 3 and Social.player_view(world,guest).contacts[0].relationship == "Друг", "old contacts retained")
	test(Social.tick(world,40) and not Social.tick(world,41),"bounded social tick")
	test(not Social.city_view(world,40).is_empty() and Social.city_view(world,200).is_empty(),"genuine co-location and expiring visible event")
	var people: Dictionary = state.social.people
	test(Social.npc_relationship(world,2,0)=="Коллега" or Social.npc_relationship(world,0,1)=="Коллега" or Social.npc_relationship(world,1,2)=="Коллега","actual dialogue can create colleague relation")
	test(not people.get("3",{}).get("edges",{}).has("n0"),"no remote artificial relation")
	test(int(state.agents["0"].needs.social)<80,"social action changes actual need")
	test(Social.record_business(world,0,1,120,"served",85,1),"real purchase becomes memory")
	test(not Social.record_business(world,0,1,120,"served",85,1),"retry cannot duplicate opinion")
	test(Social.cafe_modifier(world,0,1)>0 and Social.cafe_modifier(world,0,2)==0,"real prior visit impacts only its shop")
	state.agents["0"].paid_day = 1
	test(Social.record_life(world,"wage",state.agents["0"],121,160),"wage completion becomes a remembered obligation")
	var reputation: int = people["0"].reputation
	test(not Social.record_life(world,"wage",state.agents["0"],121,160) and people["0"].reputation == reputation,"wage replay does not improve reputation twice")
	test(Social.record_life(world,"purchase",state.agents["0"],122,35),"real paid shopping recorded")
	for i in 40:
		Social.interact(world,owner,0,"talk",140+i*30,true)
	test(people["0"].memory.size() == Social.MemoryCap and int(people["0"].archive.get("talk",0)) > 0,"bounded details aggregate historical interactions")
	test(Social.player_view(world,owner).contacts[0].relationship == "Близкий друг","actual conversation grows familiarity/trust")
	for id in range(3,45):
		Social.record_business(world,0,id,300+id*30,"closed",0,0)
	test(people["0"].business.size()==Social.RelCap,"bounded unique establishments")
	test(Social.valid(state) and Social.valid(JSON.parse_string(JSON.stringify(state))),"valid social data round trips JSON")
	var broken := state.duplicate(true)
	broken.social.people["0"].edges["p1"].trust = -1
	test(not Social.valid(broken),"invalid persisted social score rejected")
	broken = state.duplicate(true)
	broken.social.people["0"].edges["n199"] = broken.social.people["0"].edges["p1"]
	test(not Social.valid(broken),"invalid NPC peer rejected")
	var now := 1440+500
	# Business events depend on actual estate rights as well as its own door schedule.
	world.estate = {"41":{"owner":1}}
	owner.business_045 = {"commercial_unit":41,"closed":false,"company":{"opening":480,"closing":900,"days":127,"staffing":{"vacancy":true}}}
	Social.tick(world,now)
	var open_events := Social.city_view(world,now)
	test(open_events.any(func(e: Dictionary): return e.kind=="business_open") and open_events.any(func(e: Dictionary): return e.kind=="vacancy"),"real opening and job listing")
	world.estate["41"].owner = 2
	Social.tick(world,now+20)
	var close_events := Social.city_view(world,now+20)
	test(close_events.any(func(e: Dictionary): return e.kind=="business_close"),"losing legitimate premises closes access")
	test(Social.valid(state),"valid event transitions persist")
	if failed == 0: print("PASS actual NPC contact, gated proximity, legacy compatibility, privacy, bounded memory and city events")
	quit(failed)
