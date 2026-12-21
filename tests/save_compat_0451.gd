extends SceneTree
const Host = preload("res://host.gd")
const KEY = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
var host

func act(verb: String):
	return host.request({"key":KEY, "seq":int(host.world.players[KEY].seq)+1, "action":verb})

func _initialize():
	var args := OS.get_cmdline_user_args()
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-Upgrade-0451" or args.size() != 1:
		quit(2)
		return
	if FileAccess.file_exists(Host.PATH) == (args[0] == "seed"):
		quit(3)
		return
	host = Host.new()
	if not host.start(KEY, false).is_empty():
		quit(4)
		return
	if args[0] == "seed":
		host.request({"key":KEY,"start":1000,"look":1})
		var p: Dictionary = host.world.players[KEY]
		p.cash = 8500
		p.style = [1,2,3,1,2,0,1,2]
		p.household = {"id":"1","other":{"name":"Лада","cash":25},"children":[{"name":"Мира","born":0}],"fund":300,"due":100,"memory":[],"goal_045":5000}
		host.world.estate["1"] = {"owner":p.id,"listed":false}
		p.furniture = {"art":true}
		act("cafe")
		# This fixture must also run on the preceding source to produce a legacy world.
		if ResourceLoader.exists("res://commercial_0461.gd"): act("commercial:rent:41:0")
		act("business:open")
		act("business:stock")
		act("finance:deposit_open:500")
		act("finance:loan_open:1000")
		act("career:hire:barista")
		p.career_045.xp.barista = 40
		p.career_045.certificates.barista = true
		act("career:start")
		act("career:task:0")
	elif args[0] != "check":
		quit(6)
		return
	var me = host.request({"key":KEY}).get("me", {})
	var linked: bool = me.get("business_045", {}).has("commercial_unit")
	var passed: bool = me.get("cash") == (3310 if linked else 4500) and me.get("look") == 1 and me.get("style", []).map(func(v): return int(v)) == [1,2,3,1,2,0,1,2] and me.get("seq") == (9 if linked else 8)
	passed = passed and me.get("career_045", {}).get("active", {}).get("step") == 1 and me.career_045.xp.barista == 40 and me.career_045.certificates.barista and me.get("work_uniform") == "barista"
	passed = passed and me.finance_045.deposit.principal == 500 and me.finance_045.loan.balance == 1050 and me.finance_045.history.size() >= 2
	passed = passed and me.household.fund == 300 and me.household.goal_045 == 5000 and me.household.children[0].name == "Мира"
	passed = passed and me.business_045.stock and host.world.estate["1"].owner == me.id and me.furniture.art
	print("PASS save fixture 0.4.5 " + args[0] if passed else "FAIL save fixture 0.4.5 " + args[0])
	quit(0 if passed else 1)
