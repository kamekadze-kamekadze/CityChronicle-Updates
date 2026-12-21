extends SceneTree

const Host = preload("res://host.gd")
const OWNER := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

func ask(h, key: String, cmd: String, seq := -1) -> Dictionary:
	return h.request({"key":key,"seq":int(h.world.players[key].seq)+1 if seq < 0 else seq,
		"action":cmd,"company_0463":true},key != OWNER)

func _initialize() -> void:
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-TransferReceipt0465" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	var h = Host.new()
	if not h.start(OWNER,false).is_empty(): quit(2); return
	for key in [OWNER,GUEST]:
		h.request({"key":key,"name":"Игрок","look":0,"start":1000},key != OWNER)
	h.world.players[OWNER].cash = 20000
	h.world.players[OWNER].savings = 900
	ask(h, OWNER, "business3:buy:0")
	var cmd := "business3:transfer:personal_bank_to_account:250"
	var first := ask(h,OWNER,cmd)
	var seq := int(first.me.seq)
	var posted: Dictionary = first.get("company_transfer_0465",{})
	if posted.get("state") != "success" or int(posted.get("seq",-1)) != seq or posted.get("action") != cmd or str(posted.get("transaction_id","")).is_empty():
		print("FAIL precise first transfer acknowledgement"); quit(1); return
	ask(h,OWNER,"normal") # changes the generic message/sequence after the first receipt
	var replay := ask(h,OWNER,cmd,seq)
	if replay.get("company_transfer_0465",{}) != posted or replay.company_0463.company.balance != 250 or replay.me.savings != 650:
		print("FAIL acknowledged retry reused the wrong command"); quit(1); return
	var wrong := ask(h,OWNER,"business3:transfer:personal_bank_to_account:251",seq)
	if wrong.has("company_transfer_0465"):
		print("FAIL receipt attributed to mismatched action"); quit(1); return
	var other: Dictionary = h.request({"key":GUEST,"company_0463":true},true)
	if other.has("company_transfer_0465") or other.players.any(func(p): return p.has("company_transfer_0465")):
		print("FAIL receipt leaked"); quit(1); return
	var denied := ask(h,OWNER,"business3:transfer:account_to_personal_bank:251")
	if denied.get("company_transfer_0465",{}).get("state") != "declined" or denied.company_0463.company.balance != 250 or not str(denied.me.msg).contains("Недостаточно"):
		print("FAIL actionable denial"); quit(1); return
	var restart = Host.new()
	if not restart.start(OWNER,false).is_empty(): quit(2);return
	var recovered := ask(restart,OWNER,"business3:transfer:account_to_personal_bank:251",int(denied.me.seq))
	if recovered.get("company_transfer_0465",{}).get("state") != "declined":
		print("FAIL durable acknowledgement"); quit(1); return
	print("PASS durable typed acknowledgement, unrelated sequence, owner privacy, restart and actionable denial")
	quit()
