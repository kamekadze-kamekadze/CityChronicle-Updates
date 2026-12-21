extends SceneTree
const Host = preload("res://host.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

class Fault extends Host:
	var fault := false
	func write_world_file(path, bytes):
		if fault and path == PATH: return false
		return super.write_world_file(path,bytes)

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-NPCRent047" or FileAccess.file_exists(Host.PATH): quit(2); return
	var h := Fault.new()
	if not h.start(OWNER,false).is_empty(): quit(2); return
	h.request({"key":OWNER,"start":1000,"look":0,"name":"Собственник"},false)
	h.world.npc_047.agents["8"].cash = 650
	h.world.estate["1"] = {"owner":1,"lease":{"tenant":"8","rate":300,"next":495,"paid":0}}
	var old_cash: float = h.world.players[OWNER].cash
	if not h.save(): print("FAIL rental fixture save"); quit(1); return
	h.fault = true
	h.world.seconds = (494.75-480.0)/0.8
	h.tick(0.5)
	if h.world.players[OWNER].cash != old_cash or h.world.npc_047.agents["8"].cash != 650 or h.world.estate["1"].lease.paid != 0:
		print("FAIL disk failure changed rent, wallet or rights"); quit(1); return
	h.fault = false
	h.world.seconds = (509.75-480.0)/0.8
	h.tick(0.5)
	if h.world.players[OWNER].cash != old_cash + 300 or h.world.npc_047.agents["8"].cash != 350 or h.world.estate["1"].lease.paid != 1:
		print("FAIL authoritative tenant not debited exactly once"); quit(1); return
	var first_next: int = h.world.estate["1"].lease.next
	h.world.seconds = (524.75-480.0)/0.8
	h.tick(0.5)
	if h.world.players[OWNER].cash != old_cash + 300:
		print("FAIL immediate replay generated recurring rent"); quit(1); return
	h.world.npc_047.agents["8"].cash = 15
	h.world.seconds = (float(first_next)-480.25)/0.8
	h.tick(0.5)
	if h.world.players[OWNER].cash != old_cash + 300 or h.world.npc_047.agents["8"].cash != 15 or h.world.estate["1"].lease.tenant != "8":
		print("FAIL unaffordable rent caused money creation/debt/housing loss"); quit(1); return
	var reload := Host.new()
	if not reload.start(OWNER,false).is_empty() or int(reload.world.estate["1"].lease.paid) != 1 or reload.world.players[OWNER].cash != old_cash+300:
		print("FAIL persisted rent transfer missing"); quit(1); return
	print("PASS authoritative NPC rent conserves money, no replay, no forced eviction, disk rollback and restart")
	quit()
