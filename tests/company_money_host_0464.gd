extends SceneTree

const Host = preload("res://host.gd")
const ROOT := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const GUEST := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
var h
var failures := 0

class Fault extends Host:
	var fault := false
	func write_world_file(path, bytes):
		if fault and path == PATH: return false
		return super.write_world_file(path,bytes)

func verify(ok: bool, title: String):
	if not ok:
		print("FAIL ",title)
		failures += 1

func send(key: String, command: String, seq := -1) -> Dictionary:
	return h.request({"key":key,"company_0463":true,"seq":int(h.world.players[key].seq)+1 if seq < 0 else seq,"action":command},key != ROOT)

func owner() -> Dictionary: return h.world.players[ROOT]
func account() -> Dictionary: return owner().business_045.company

func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-MoneyHost0464" or FileAccess.file_exists(Host.PATH):
		quit(2)
		return
	h = Fault.new()
	verify(h.start(ROOT,false).is_empty(),"host started")
	for key in [ROOT,GUEST]:
		h.request({"key":key,"name":key.left(1),"start":1000,"look":0}, key != ROOT)
		h.world.players[key].cash = 20000
	owner().savings = 1500
	h.world.seconds = (780 - 480.0)/0.8
	send(ROOT,"business3:buy:0")
	send(ROOT,"business3:transfer:personal_bank_to_account:800")
	var seq := int(owner().seq)
	send(ROOT,"business3:transfer:personal_bank_to_account:800",seq)
	verify(account().balance == 800 and owner().savings == 700,"same sequence cannot debit twice")
	send(ROOT,"business3:hire_npc:1")
	send(ROOT,"business3:transfer:account_to_cashbox:700")
	verify(account().balance == 800 and account().cashbox == 0,"cashbox cannot take payroll reserve")
	send(ROOT,"business3:transfer:account_to_cashbox:200")
	h.fault = true
	var snapshot := account().duplicate(true)
	var refund := send(ROOT,"business3:transfer:account_to_personal_bank:120")
	verify(refund.has("rejected_seq") and account() == snapshot and owner().savings == 700,"failed save rolls back both balances and entries")
	h.fault = false
	send(ROOT,"business3:transfer:account_to_personal_bank:120")
	verify(account().balance == 480 and account().cashbox == 200 and owner().savings == 820,"confirmed balances")
	verify(owner().finance_045.history.back().type == "transfer" and owner().finance_045.history.back().target == "personal_bank","same movement recorded in personal bank")
	var stranger := send(GUEST,"business3:transfer:cashbox_to_account:1")
	verify(stranger.company_0463.company.is_empty() and not stranger.players[0].has("business_045") and account().cashbox == 200,"guest cannot read or access owner wallets")
	var new_host := Host.new()
	verify(new_host.start(ROOT,false).is_empty(),"valid world reloads")
	var saved: Dictionary = new_host.world.players[ROOT].business_045.company
	verify(saved.account_id == account().account_id and int(saved.balance) == int(account().balance) and int(saved.cashbox) == int(account().cashbox) and int(saved.serial) == int(account().serial) and saved.history[0].target == "personal_bank" and new_host.world.players[ROOT].savings == 820,"restart retains IDs, balances and audited records")
	if failures == 0: print("PASS company cashbox, protected wage reserve, replay/rollback, private snapshot and restore")
	quit(failures)
