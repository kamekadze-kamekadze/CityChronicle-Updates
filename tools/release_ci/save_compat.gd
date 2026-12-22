extends SceneTree
const KEY := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize(): run.call_deferred()
func run():
	var args:=OS.get_cmdline_user_args()
	var host=load("res://host.gd").new()
	if not host.start(KEY,false).is_empty():quit(2);return
	if args[0]=="seed":
		host.request({"key":KEY,"start":host.prices.start[0],"look":0})
		host.world.players[KEY].cash=12345
		host.world.estate["1"]={"owner":host.world.players[KEY].id,"listed":false}
		host.world.players[KEY].furniture={"art":true}
		if not host.save():quit(3);return
	var world:Dictionary=host.world
	if world.players[KEY].cash!=12345 or world.estate["1"].owner!=world.players[KEY].id or not world.players[KEY].furniture.art or world.npc_047.agents.size()!=176:
		printerr("Save compatibility failed");quit(4);return
	print("PASS previous/new APK synthetic save ",args[0]);quit()
