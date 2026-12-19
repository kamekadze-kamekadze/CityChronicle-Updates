extends SceneTree
const Bank = preload("res://bank_045.gd")
const Charts = preload("res://finance_charts_045.gd")
func _initialize():
	var player := {"id": 1, "cash": 500, "finance_045": {"serial": 1, "transfer_day": 150, "transfer_used": 42, "history": [{"id":1, "date":150, "type":"income:work", "result":"ok", "amount":150, "source":"world","target":"cash"}]}}
	for i in range(400):
		Bank.record(player, 150, "expense:retail", 3, "cash", "store", "test")
	Bank.record(player, 150, "transfer_out", 30, "player:1", "player:2", "test", "tx")
	var data := Charts.summarize(player, 150)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(player))
	var replay := Charts.summarize(restored, 150)
	var valid: bool = (data.income == [150, 150, 150] and data.outgo == [1200, 1200, 1200]
		and data.expenses.get("retail") == 1200 and replay.income == data.income and replay.outgo == data.outgo
		and restored.finance_045.history.size() == Bank.HISTORY_LIMIT and restored.finance_045.history.back().transaction_id == "tx"
		and restored.finance_045.serial == 402 and restored.finance_045.transfer_used == 42
		and Charts.summarize(restored, 181).outgo == [0, 0, 0])
	if valid: print("PASS bank history 0.4.5.1")
	else: printerr("FAIL bank history preserved period totals: ", data.income, " ", data.outgo)
	quit(0 if valid else 1)
