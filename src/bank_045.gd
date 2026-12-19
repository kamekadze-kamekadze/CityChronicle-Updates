extends RefCounted
## Per-character optional products. Caller owns validation of the network command
## sequence and must persist this change atomically with the character's cash.
const MAX_AMOUNT = 5000
const MIN_DEPOSIT = 100
const MIN_LOAN = 1000
const MAX_LOAN = 3000
const TRANSFER_DAILY = 3000
const MIN_CASH_RESERVE = 1000
const HISTORY_LIMIT = 100
const ROLLUP_DAYS = 30
const EXPENSE_CATEGORIES = ["retail", "housing", "family", "work", "business", "services", "other"]
const TERM_DAYS = 7
const DEPOSIT_PERCENT = 2
const LOAN_PERCENT = 5
const CASH_LIMIT = 9007199254740000

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and value == int(value)

static func usable(book) -> bool:
	if not book is Dictionary or not book.get("history", []) is Array or not whole(book.get("serial", 0), 0, CASH_LIMIT - 4):
		return false
	for product in ["deposit", "loan"]:
		if not book.has(product):
			continue
		var spec = book[product]
		if not spec is Dictionary or not whole(spec.get("due"), 0, CASH_LIMIT):
			return false
		if product == "deposit" and not whole(spec.get("principal"), MIN_DEPOSIT, MAX_AMOUNT):
			return false
		if product == "loan" and not whole(spec.get("balance"), 1, MAX_LOAN * 2):
			return false
	return true

## Evicted details become bounded calendar-day summaries. They are display-only;
## serial, transfer caps and Host command sequence remain separate.
static func archive_history(book: Dictionary, row, day: int) -> void:
	var daily = book.get("daily_0451", {})
	if not daily is Dictionary: daily = {}
	if not row is Dictionary or row.get("result") != "ok" or not whole(row.get("date"), maxi(0, day - ROLLUP_DAYS + 1), day) or not whole(row.get("amount"), 1, CASH_LIMIT):
		return
	var bucket := str(int(row.date))
	var totals = daily.get(bucket, {})
	if not totals is Dictionary: totals = {}
	var kind := str(row.get("type", ""))
	var key := ""
	if kind.begins_with("income:") or kind == "deposit_interest":
		key = "income"
	elif kind.begins_with("expense:"):
		key = kind.trim_prefix("expense:")
		if not key in EXPENSE_CATEGORIES: key = "other"
	if key.is_empty(): return
	var old = totals.get(key, 0)
	var previous := int(old) if whole(old, 0, CASH_LIMIT) else 0
	totals[key] = mini(CASH_LIMIT, previous + int(row.amount))
	daily[bucket] = totals
	book.daily_0451 = daily

static func trim_daily(book: Dictionary, day: int) -> void:
	var daily = book.get("daily_0451", {})
	if not daily is Dictionary: return
	var mark = book.get("daily_day_0451", -1)
	if mark == day: return
	for key in daily.keys():
		if not key is String or not key.is_valid_int() or str(int(key)) != key or int(key) <= day - ROLLUP_DAYS or int(key) > day:
			daily.erase(key)
	book.daily_day_0451 = day

static func record(p: Dictionary, day: int, kind: String, amount: int, source: String, target: String, memo: String, transaction_id: String = "") -> void:
	var book = p.get("finance_045", {})
	if amount <= 0 or not usable(book):
		return
	var id = int(book.get("serial", 0)) + 1
	var rows: Array = book.get("history", [])
	var entry = {"id": id, "date": day, "type": kind, "amount": amount, "source": source, "target": target, "memo": memo, "result": "ok"}
	if not transaction_id.is_empty():
		entry.transaction_id = transaction_id
	if book.has("daily_0451"): trim_daily(book, day)
	while rows.size() >= HISTORY_LIMIT:
		archive_history(book, rows.pop_front(), day)
	rows.append(entry)
	book.history = rows
	book.serial = id
	p.finance_045 = book

static func apply(p: Dictionary, parts: PackedStringArray, day: int) -> String:
	var book = p.get("finance_045", {})
	var cash = p.get("cash")
	if not usable(book) or not (cash is float or cash is int) or not is_finite(cash) or cash < 0 or cash > CASH_LIMIT - 10000:
		return "Банковские данные недоступны"
	if parts.size() < 2 or parts[0] != "finance":
		return "Некорректное действие"
	var op = parts[1]
	var amount = 0
	if op == "deposit_close":
		if parts.size() != 2:
			return "Некорректное действие"
	elif parts.size() != 3 or parts[2].length() > 4 or not parts[2].is_valid_int():
		return "Введите целую сумму в рублях"
	else:
		amount = int(parts[2])
		if amount <= 0 or amount > MAX_AMOUNT or parts[2] != str(amount):
			return "Введите сумму от 1 до %d ₽" % MAX_AMOUNT
	match op:
		"deposit_open", "deposit_add":
			if (op == "deposit_open") == book.has("deposit"):
				return "Вклад уже открыт" if book.has("deposit") else "Сначала откройте вклад"
			var previous = int(book.get("deposit", {}).get("principal", 0))
			if amount < MIN_DEPOSIT or amount + previous > MAX_AMOUNT or cash < amount:
				return "Пополнение: от %d ₽, общий лимит %d ₽. Проверьте наличные." % [MIN_DEPOSIT, MAX_AMOUNT]
			p.cash = cash - amount
			book.deposit = {"principal": previous + amount, "due": day + TERM_DAYS}
			p.finance_045 = book
			record(p, day, op, amount, "cash", "deposit", "Срочный вклад")
			return "На вклад внесено %d ₽ • новый срок %d дней" % [amount, TERM_DAYS]
		"deposit_close":
			if not book.has("deposit"):
				return "Нет открытого вклада"
			var principal = int(book.deposit.principal)
			var interest = int(float(principal * DEPOSIT_PERCENT) / 100.0) if day >= int(book.deposit.due) else 0
			book.erase("deposit")
			p.finance_045 = book
			p.cash = cash + principal + interest
			record(p, day, op, principal, "deposit", "cash", "Возврат суммы вклада")
			record(p, day, "deposit_interest", interest, "bank", "cash", "Процент по вкладу")
			return "Вклад закрыт • возвращено %d ₽, проценты %d ₽" % [principal, interest]
		"loan_open":
			if book.has("loan") or book.get("loan_open_day") == day:
				return "Можно иметь только один заём и открывать не более одного в день"
			if amount < MIN_LOAN or amount > MAX_LOAN or cash < MIN_CASH_RESERVE:
				return "Заём %d–%d ₽ при запасе наличных от %d ₽" % [MIN_LOAN, MAX_LOAN, MIN_CASH_RESERVE]
			var fee = int(float(amount * LOAN_PERCENT + 99) / 100.0)
			book.loan = {"balance": amount + fee, "principal": amount, "due": day + TERM_DAYS}
			book.loan_open_day = day
			p.finance_045 = book
			p.cash = cash + amount
			record(p, day, op, amount, "bank", "cash", "Заём • к возврату %d ₽" % (amount + fee))
			return "Получено %d ₽ • к возврату %d ₽" % [amount, amount + fee]
		"loan_pay":
			if not book.has("loan"):
				return "Нет открытого займа"
			var balance = int(book.loan.balance)
			if amount > balance or cash < amount:
				return "Сумма больше долга или имеющихся наличных"
			balance -= amount
			p.cash = cash - amount
			if balance == 0:
				book.erase("loan")
			else:
				book.loan.balance = balance
			p.finance_045 = book
			record(p, day, op, amount, "cash", "bank", "Погашение займа")
			return "Внесено %d ₽ • осталось %d ₽" % [amount, balance]
	return "Неизвестная операция"


static func wallet_ok(cash) -> bool:
	return (cash is float or cash is int) and is_finite(cash) and cash >= 0 and cash <= CASH_LIMIT - 10000

## The caller resolves the recipient from the authoritative world, then commits
## both ledgers, both balances, and the authenticated command sequence together.
static func transfer(p: Dictionary, recipient: Dictionary, parts: PackedStringArray, day: int) -> String:
	if parts.size() != 4 or parts[0] != "finance" or parts[1] != "transfer":
		return "Некорректный перевод"
	var from_id = p.get("id")
	var to_id = recipient.get("id")
	if not whole(from_id, 1, CASH_LIMIT) or not whole(to_id, 1, CASH_LIMIT) or from_id == to_id or parts[2] != str(int(to_id)):
		return "Выберите другого игрока"
	if parts[3].length() > 4 or not parts[3].is_valid_int():
		return "Введите целую сумму в рублях"
	var amount = int(parts[3])
	if amount < 1 or amount > TRANSFER_DAILY or parts[3] != str(amount):
		return "Перевод: от 1 до %d ₽" % TRANSFER_DAILY
	var sender_book = p.get("finance_045", {})
	var recipient_book = recipient.get("finance_045", {})
	if not usable(sender_book) or not usable(recipient_book) or not wallet_ok(p.get("cash")) or not wallet_ok(recipient.get("cash")):
		return "Банковские данные недоступны"
	var cap_day = sender_book.get("transfer_day", 0)
	var cap_used = sender_book.get("transfer_used", 0)
	if not whole(cap_day, 0, CASH_LIMIT) or not whole(cap_used, 0, TRANSFER_DAILY) or day < int(cap_day):
		return "Лимит переводов недоступен"
	var spent = int(cap_used) if day == int(cap_day) else 0
	if spent + amount > TRANSFER_DAILY:
		return "Остаток дневного лимита • %d ₽" % (TRANSFER_DAILY - spent)
	if p.cash < amount:
		return "Недостаточно наличных"
	var sender_name = "player:%d" % int(from_id)
	var recipient_name = "player:%d" % int(to_id)
	var transaction_id = "transfer:%d:%d" % [int(from_id), int(sender_book.get("serial", 0)) + 1]
	p.cash -= amount
	recipient.cash += amount
	sender_book.transfer_day = day
	sender_book.transfer_used = spent + amount
	p.finance_045 = sender_book
	record(p, day, "transfer_out", amount, sender_name, recipient_name, "Перевод игроку", transaction_id)
	record(recipient, day, "transfer_in", amount, sender_name, recipient_name, "Перевод от игрока", transaction_id)
	return "Переведено %d ₽" % amount
