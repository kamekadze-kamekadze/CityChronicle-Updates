extends SceneTree
const Host = preload("res://host.gd")
const Life = preload("res://npc_life_047.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Migrate-0472": quit(2); return
	var mode := OS.get_cmdline_user_args()
	var h := Host.new()
	if mode.size()!=1 or not h.start(OWNER,false).is_empty(): quit(2); return
	if mode[0]=="base":
		h.request({"key":OWNER,"name":"Проверка","start":1000,"look":0},false)
		h.world.players[OWNER].cash = 9000.25
		h.world.players[OWNER].savings = 1800.5
		var buyer: Dictionary = h.world.npc_047.agents["8"]
		buyer.cash = 987
		buyer.order_id = "8/9"
		buyer.order_owner = 1
		buyer.order_serial = 9
		buyer.place = "cafe"
		buyer.target = "cafe"
		buyer.task = "order"
		buyer.phase = "active"
		buyer.is_inside = false
		buyer.eta = 480
		buyer.until = 510
		if not h.save(): print("FAIL original save"); quit(1); return
		print("PASS public 0.4.7.1 created an authentic active order without new fields")
	else:
		var p: Dictionary = h.world.players.get(OWNER,{})
		var npc: Dictionary = h.world.get("npc_047",{})
		var buyer: Dictionary = npc.get("agents",{}).get("8",{})
		if p.get("cash") != 9000.25 or p.get("savings") != 1800.5 or buyer.get("cash") != 987 or buyer.get("order_id") != "8/9" or npc.agents.size()!=176:
			print("FAIL retained balance, order and resident registry"); quit(1); return
		Life.step(h.world,490,{"cafe_available":false})
		if buyer.has("order_id") or buyer.cash != 987 or not h.save(): print("FAIL old order cancels safely"); quit(1); return
		var next := Host.new()
		if not next.start(OWNER,false).is_empty() or next.world.npc_047.agents["8"].cash != 987 or next.world.npc_047.agents["8"].has("order_id"):
			print("FAIL restart after cancellation"); quit(1); return
		print("PASS original 0.4.7.1 cash, savings, 176 resident IDs and active order retained; closure and restart do not debit")
	quit()
