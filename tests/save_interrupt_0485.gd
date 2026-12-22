extends SceneTree
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize(): call_deferred("run")
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc485-interrupt"): quit(2); return
	var h := Host.new()
	if not h.start(Owner,false).is_empty(): push_error("failed to recover"); quit(1); return
	if OS.get_cmdline_user_args().has("write"):
		h.request({"key":Owner,"start":h.prices.start[0],"look":0})
		h.world.players[Owner].cash = 766
		if not h.save(): quit(3); return
		h.world.players[Owner].cash = 816
		h.world["qa_unknown_payload"] = "a".repeat(2500000)
		if not h.request_autosave(): quit(4); return
		print("KILL_READY worker_alive=",h.autosave_thread.is_alive())
		await create_timer(30).timeout
		quit(5)
	else:
		var p: Dictionary = Save.read(Host.PATH)
		var cash: int = int(p.get("world",{}).get("players",{}).get(Owner,{}).get("cash",-1))
		if p.status != "ok" or cash not in [766,816] or p.world.npc_047.agents.size()!=176: quit(6);return
		print("PASS forced process interruption: valid old or new primary; cash ",cash,", 176 NPCs")
		quit()
