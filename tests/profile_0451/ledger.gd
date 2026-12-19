extends SceneTree
const Bank = preload("res://bank_045.gd")
const Charts = preload("res://finance_charts_045.gd")
func _initialize():
	if ProjectSettings.get_setting("application/config/name") != "CityChronicle-QA-History-Profile":
		quit(2)
		return
	var p := {"id":1, "cash":1000, "seq":17}
	var begin := Time.get_ticks_usec()
	for n in range(1, 50001):
		var day := n / 120
		var expense := n % 2 == 0
		Bank.record(p, day, "expense:retail" if expense else "income:work", 100, "cash" if expense else "world", "world" if expense else "cash", "Операция")
		if n not in [100,1000,10000,50000]: continue
		var ingest := Time.get_ticks_usec() - begin
		var write: Array[int] = []
		var read: Array[int] = []
		var chart: Array[int] = []
		var history: Array[int] = []
		var bytes := 0
		var static_memory := 0
		for i in range(41):
			var t := Time.get_ticks_usec()
			var packed := JSON.stringify({"players":{"fixture":p}})
			var file := FileAccess.open("user://ledger-benchmark.json", FileAccess.WRITE)
			if file == null: quit(3); return
			file.store_string(packed)
			file.flush()
			file.close()
			var t1 := Time.get_ticks_usec()
			var decoded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://ledger-benchmark.json"))
			var t2 := Time.get_ticks_usec()
			var _charts := Charts.summarize(decoded.players.fixture, day)
			var t3 := Time.get_ticks_usec()
			var rows: Array = decoded.players.fixture.finance_045.history
			var _visible := rows.slice(maxi(0, rows.size()-12))
			var t4 := Time.get_ticks_usec()
			if i == 0: continue
			write.append(t1-t)
			read.append(t2-t1)
			chart.append(t3-t2)
			history.append(t4-t3)
			bytes = packed.to_utf8_buffer().size()
			static_memory = int(Performance.get_monitor(Performance.MEMORY_STATIC))
		write.sort()
		read.sort()
		chart.sort()
		history.sort()
		print(JSON.stringify({"operations":n,"size_bytes":bytes,"write_med_us":write[20],"read_med_us":read[20],"chart_med_us":chart[20],"history_slice_med_us":history[20],"godot_static_bytes":static_memory,"record_elapsed_us":ingest}))
		begin = Time.get_ticks_usec() - ingest
	quit()
