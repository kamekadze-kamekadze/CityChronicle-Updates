extends SceneTree
## Headless GDScript data-only benchmark; no claims about Android rendering or UI latency.
const App = preload("res://business_app_0463.gd")
const Money = preload("res://business_money_view_0464.gd")

func old_fixture(company: Dictionary, day: int, span: int) -> Array:
	# Legacy finances() renders a period summary; charts() also traversed all rows
	# through totals() once per bucket plus once more for a structure chart.
	var output := [App.totals(company, day, span)]
	var periods: Dictionary = company.periods
	var start := day - span + 1
	var last_snapshot := -1
	for key in periods:
		if int(key) < start and periods[key].has("balance"):
			last_snapshot = maxi(last_snapshot, int(key))
	var balance = periods.get(str(last_snapshot), {}).get("balance")
	var count := mini(12, span)
	for i in count:
		var first := start + span * i / count
		var until := start + span * (i + 1) / count
		var sample := App.totals(company, until - 1, until - first)
		for d in range(first, until):
			if periods.has(str(d)) and periods[str(d)].has("balance"): balance = periods[str(d)].balance
		sample.balance = balance
		output.append(sample)
	output.append(App.totals(company, day, span))
	return output

func current_fixture(company: Dictionary, day: int, span: int) -> Array:
	return [App.totals(company, day, span), Money.series(company, day, span)]

func _initialize() -> void:
	var company := {"periods":{}}
	for d in 365:
		company.periods[str(d)] = {
			"sales":750 + (d % 29),"wage":-(217 + (d % 19)),"cogs":500,"supplies":-500,"rent":-1190 if d % 7 == 0 else 0,
			"sales_count":1,"balance":1700 + 10 * d,"cashbox":d % 7 * 75}
	for _i in 30:
		old_fixture(company, 364, 365)
		current_fixture(company, 364, 365)
	var legacy: Array[int] = []
	var current: Array[int] = []
	for _i in 400:
		var start := Time.get_ticks_usec()
		var before := old_fixture(company, 364, 365)
		var middle := Time.get_ticks_usec()
		var after := current_fixture(company, 364, 365)
		var finish := Time.get_ticks_usec()
		if before[0].profit != after[0].profit or before[12].balance != after[1][11].balance:
			push_error("Expanded series disagrees with baseline fixture")
			quit(1)
			return
		legacy.append(middle - start)
		current.append(finish - middle)
	legacy.sort()
	current.sort()
	print("Synthetic 365 daily rows, 400 alternating samples, chart + full-period summary, µs: legacy median=%d p95=%d; new median=%d p95=%d" % [legacy[200], legacy[379], current[200], current[379]])
	quit()
