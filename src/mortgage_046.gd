extends RefCounted
## Read-only estimate of fictional CityChronicle payments. Not a transaction API.

const PREVIEW_DOWN_PAYMENT_BPS := 1000
const PREVIEW_MONTHS := 36
const PREVIEW_MONTHLY_RATE_BPS := 160
const PREVIEW_SCHEMA := 1
const MAX_MONEY := 1000000000
const MAX_MONTHS := 120
const BASIS := 10000

## Approved illustration defaults, not a loan offer. No quotes are stored.
static func example(price, cash) -> Dictionary:
	if not valid_int(price, 1, MAX_MONEY):
		return invalid_quote()
	@warning_ignore("integer_division")
	var down_payment: int = (price * PREVIEW_DOWN_PAYMENT_BPS + BASIS - 1) / BASIS
	return quote(price, down_payment, PREVIEW_MONTHS, PREVIEW_MONTHLY_RATE_BPS, cash)

static func quote(price, down_payment, months, monthly_rate_bps, cash) -> Dictionary:
	if not valid_int(price, 1, MAX_MONEY) or not valid_int(down_payment, 0, price):
		return invalid_quote()
	if not valid_int(months, 1, MAX_MONTHS) or not valid_int(monthly_rate_bps, 0, BASIS) or not valid_int(cash, 0, MAX_MONEY):
		return invalid_quote()
	var principal: int = price - down_payment
	var term: int = mini(months, principal)
	var remaining := principal
	var total_interest := 0
	var schedule: Array[Dictionary] = []
	if term > 0:
		@warning_ignore("integer_division")
		var tranche := principal / term
		var extra_units := principal % term
		for month in range(1, term + 1):
			var principal_part := tranche + int(month <= extra_units)
			@warning_ignore("integer_division")
			var interest: int = (remaining * monthly_rate_bps + BASIS / 2) / BASIS
			remaining -= principal_part
			total_interest += interest
			schedule.append({"month": month, "payment": principal_part + interest, "principal": principal_part, "interest": interest, "remaining": remaining})
	return {
		"ok": true, "schema": PREVIEW_SCHEMA, "status": "preview_only", "can_originate": false,
		"property_price": price, "down_payment": down_payment,
		"outstanding_principal": principal, "payment_history": [],
		"affordable": cash >= down_payment, "cash_after_down": cash - down_payment,
		"principal": principal, "requested_months": months, "term": term, "monthly_rate_bps": monthly_rate_bps,
		"first_payment": schedule[0].payment if term > 0 else 0, "last_payment": schedule[-1].payment if term > 0 else 0,
		"total_interest": total_interest, "total_installments": principal + total_interest,
		"total_price": price + total_interest, "schedule": schedule,
	}

## Outstanding principal immediately after N scheduled installments; -1 for invalid input.
static func payoff_after(preview: Dictionary, payments_made: int) -> int:
	if not preview.get("ok", false) or not preview.get("schedule") is Array:
		return -1
	var schedule: Array = preview.schedule
	if payments_made < 0 or payments_made > schedule.size():
		return -1
	return preview.principal if payments_made == 0 else schedule[payments_made - 1].remaining

static func valid_int(value, low: int, high: int) -> bool:
	return typeof(value) == TYPE_INT and value >= low and value <= high

static func invalid_quote() -> Dictionary:
	return {"ok": false, "can_originate": false, "error": "invalid_input"}

