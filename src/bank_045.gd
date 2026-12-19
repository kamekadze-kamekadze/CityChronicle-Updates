extends RefCounted
## Per-character optional products. Caller owns validation of the network command
## sequence and must persist this change atomically with the character's cash.
const MAX_AMOUNT = 5000
const MIN_DEPOSIT = 100
const MIN_LOAN = 1000
const MAX_LOAN = 3000
const MIN_CASH_RESERVE = 1000
const HISTORY_LIMIT = 100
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

static func record(p: Dictionary, day: int, kind: String, amount: int, source: String, target: String, memo: String) -> void:
	var book = p.get("finance_045", {})
	if amount <= 0 or not usable(book):
		return
	var id = int(book.get("serial", 0)) + 1
	var rows: Array = book.get("history", [])
	rows.append({"id": id, "date": day, "type": kind, "amount": amount, "source": source, "target": target, "memo": memo, "result": "ok"})
	if rows.size() > HISTORY_LIMIT:
		rows = rows.slice(rows.size() - HISTORY_LIMIT)
		# Preserve any existing in-memory views of the list.
		if book.has("history"):
			book.history.assign(rows)
			rows = book.history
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
