extends RefCounted
## Two company wallets and two pre-existing personal wallets. Only the host calls apply.
const Rules = preload("res://commercial_0461.gd")
const CAP := 1000000000
const ROUTES := {
	"personal_cash_to_account":["personal_cash","account","fund"],
	"personal_bank_to_account":["personal_bank","account","fund"],
	"account_to_personal_bank":["account","personal_bank","withdraw"],
	"account_to_cashbox":["account","cashbox","transfer"],
	"cashbox_to_account":["cashbox","account","transfer"],
}
const MODES := ["account","cashbox"]

static func hydrate(c: Dictionary, owner_id: int, minute: int) -> void:
	if not c.has("cashbox"): c.cashbox = 0
	if not c.has("account_id"): c.account_id = "LIPA-%d" % owner_id
	# Historical creation time wasn't captured in 0.4.6.3. Null is not a fabricated date.
	if not c.has("opened_minute"): c.opened_minute = minute if minute >= 0 else null
	if not c.has("sale_destination"): c.sale_destination = "account"

static func valid(c: Dictionary, owner_id := 0) -> bool:
	if c.has("cashbox") and not Rules.integer(c.cashbox,0,CAP): return false
	if c.has("account_id") and (not c.account_id is String or c.account_id.length() > 26 or (owner_id > 0 and c.account_id != "LIPA-%d" % owner_id)): return false
	if c.get("opened_minute") != null and not Rules.integer(c.opened_minute,0): return false
	return c.get("sale_destination","account") in MODES

static func value(p: Dictionary, c: Dictionary, endpoint: String) -> Variant:
	match endpoint:
		"personal_cash": return p.get("cash")
		"personal_bank": return p.get("savings",0)
		"account": return c.get("balance")
		"cashbox": return c.get("cashbox",0)
	return null

static func set_value(p: Dictionary, c: Dictionary, endpoint: String, amount: Variant) -> void:
	match endpoint:
		"personal_cash": p.cash = amount
		"personal_bank": p.savings = amount
		"account": c.balance = amount
		"cashbox": c.cashbox = amount

static func transfer_error(p: Dictionary, c: Dictionary, info: Array, amount: int, reserved: int) -> String:
	var source: String = info[0]
	var target: String = info[1]
	var from = value(p,c,source)
	var to = value(p,c,target)
	if amount < 1 or amount > CAP: return "Некорректная сумма перевода"
	if not (from is int or from is float) or not (to is int or to is float): return "Перевод не выполнен: счёт недоступен"
	if not is_finite(from) or not is_finite(to) or from < 0 or to < 0: return "Перевод не выполнен: счёт недоступен"
	if from < amount: return "Недостаточно средств на счёте отправителя"
	if source == "account" and from - amount < reserved: return "Недостаточно доступных средств: %d ₽ зарезервировано на зарплату" % reserved
	if to + amount > (Rules.CAP if target.begins_with("personal_") else CAP): return "Перевод не выполнен: превышен лимит счёта получателя"
	return ""

static func transfer(p: Dictionary, c: Dictionary, info: Array, amount: int, reserved: int) -> bool:
	if not transfer_error(p,c,info,amount,reserved).is_empty(): return false
	var source: String = info[0]
	var target: String = info[1]
	set_value(p,c,source,value(p,c,source) - amount)
	set_value(p,c,target,value(p,c,target) + amount)
	return true
