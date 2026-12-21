extends SceneTree
const Host = preload("res://host.gd")
const Routes = preload("res://npc_routes_047.gd")
const Commercial = preload("res://commercial_0461.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var fail := 0

func expect(ok: bool, detail: String):
	if not ok: fail += 1; print("FAIL ",detail)

func ask(h:Host,key:String,action:String) -> Dictionary:
	return h.request({"key":key,"seq":int(h.world.players[key].seq)+1,"action":action,"npc_view_047":true,"npc_contacts_047":true},key != OWNER)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-NPCAuthority047" or FileAccess.file_exists(Host.PATH):
		quit(2); return
	var h := Host.new()
	expect(h.start(OWNER,false).is_empty(),"host opened clean")
	for key in [OWNER,GUEST]:
		h.request({"key":key,"name":"Игрок","look":0,"start":1000},key != OWNER)
	expect(h.world.npc_047.agents.size() == 176,"no resident duplicates")
	var npc: Dictionary = h.world.npc_047.agents["0"]
	npc.place = "square"
	npc.target = "square"
	npc.from = "square"
	npc.phase = "active"
	npc.task = "rest"
	npc.is_inside = false
	var player: Dictionary = h.world.players[OWNER]
	player.place = "square"
	player.tx = -1000
	player.tz = -1000
	var far := ask(h,OWNER,"npc47:0:meet")
	var far_contacts: Array = far.npc_contacts_047.get("contacts",[])
	expect(far_contacts.is_empty(),"distant request cannot create acquaintance")
	var pos: Vector2 = h.npc_routes.position(npc,float(Commercial.minute(h.world)),h.roads)
	expect(pos.is_finite(),"reachable city anchor")
	h.world.players[OWNER].tx = pos.x * 4
	h.world.players[OWNER].tz = pos.y * 4
	var close := ask(h,OWNER,"npc47:0:meet")
	expect(not close.npc_contacts_047.get("contacts",[]).is_empty(),"actual nearby meeting creates contact")
	expect(close.npc_047.has("0") and close.npc_profiles_047.has("0"),"only observable public resident projection")
	if close.npc_profiles_047.has("0"):
		expect(not close.npc_profiles_047["0"].has("cash") and not close.npc_profiles_047["0"].has("traits"),"public snapshot omits NPC privacy fields")
	var guest: Dictionary = h.request({"key":GUEST,"npc_contacts_047":true},true)
	expect(guest.npc_contacts_047.get("contacts",[]).is_empty(),"no leak of somebody else's contact book")
	var h2 := Host.new()
	expect(h2.start(OWNER,false).is_empty(),"world restarts")
	var restored: Dictionary = h2.request({"key":OWNER,"npc_contacts_047":true},false)
	expect(restored.npc_contacts_047.get("contacts",[]).size() == 1,"contact and NPC identities survive restart")
	if fail == 0: print("PASS nearby authority, opt-in projection, private contacts and restart")
	quit(fail)
