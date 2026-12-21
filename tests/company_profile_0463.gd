extends SceneTree
const Company = preload("res://business_company_0463.gd")
const Workforce = preload("res://workforce_0463.gd")
const UI = preload("res://business_app_0463.gd")
const Shop = preload("res://business_045.gd")

func _initialize() -> void:
	var h := Company.initial({})
	var stats := []
	for n in range(1000):
		var start := Time.get_ticks_usec()
		Company.ledger(h,n,"fund",1,"Синтетическая операция")
		stats.append(Time.get_ticks_usec()-start)
	stats.sort()
	var profile := {"ledger":{"samples":stats.size(),"median_us":stats[stats.size()/2],"p95_us":stats[int(stats.size()*0.95)],"bytes":JSON.stringify(h).to_utf8_buffer().size(),"history":h.history.size(),"days":h.periods.size()}}
	stats.clear()
	for n in range(250):
		var start := Time.get_ticks_usec()
		var values := UI.totals(h,999,365)
		if values.revenue != 0:
			quit(1)
			return
		stats.append(Time.get_ticks_usec()-start)
	stats.sort()
	profile["annual_totals"] = {"samples":stats.size(),"median_us":stats[stats.size()/2],"p95_us":stats[int(stats.size()*0.95)]}
	var model := []
	for clerk in Workforce.candidates():
		var wage: int = clerk.wage
		var profit := Shop.STAFFED_SALES-Shop.STOCK_COST-wage
		model.append({"name":clerk.name,"wage":wage,"net_per_batch":profit,"rent_5_batches":5*profit-1190})
	profile["modeled"] = model
	if h.history.size()!=Company.HISTORY or h.periods.size()!=Company.PERIODS:
		quit(1)
		return
	print("DATA ",JSON.stringify(profile))
	print("PASS bounded financial history and reproducible headless profile")
	quit(0)
