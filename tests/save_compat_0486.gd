extends SceneTree
const Host = preload("res://host.gd")
const KEY := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize(): run.call_deferred()
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc486-compat"): quit(2); return
	var mode := OS.get_cmdline_user_args()
	if mode.size()!=1: quit(2);return
	var host := Host.new()
	assert(host.start(KEY,false).is_empty())
	if mode[0]=="seed":
		host.request({"key":KEY,"start":host.prices.start[0],"look":0})
		host.world.players[KEY].cash = 12345
		host.world.estate["1"] = {"owner":host.world.players[KEY].id,"listed":false}
		host.world.players[KEY].furniture = {"art":true}
		assert(host.save())
	elif mode[0]!="check":
		quit(2);return
	var result: Dictionary = host.world
	assert(result.players[KEY].cash==12345)
	assert(result.estate["1"].owner==result.players[KEY].id)
	assert(result.players[KEY].furniture.art)
	assert(result.npc_047.agents.size()==176)
	print("PASS 0485=>0486 world cash/property/furniture/176 NPC, mode=",mode[0])
	quit()
