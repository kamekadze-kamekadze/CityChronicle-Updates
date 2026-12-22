extends SceneTree
const Monitor = preload("res://perf/performance_monitor.gd")
func old_points(m:Node,seconds:int)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for k in m._recent_count:
		var idx:=posmod(m._recent_head-m._recent_count+k,Monitor.HISTORY_SIZE)
		if float(m._recent[idx].t)>=m.elapsed-seconds:result.append(m._recent[idx])
	return result

func _initialize() -> void:
	var m := Monitor.new()
	m._recent.resize(Monitor.HISTORY_SIZE)
	for i in 2600:
		m._recent[m._recent_head] = {"t":float(i)*0.5}
		m._recent_head = (m._recent_head+1)%Monitor.HISTORY_SIZE
		m._recent_count = mini(m._recent_count+1,Monitor.HISTORY_SIZE)
	m.elapsed=1299.5
	for seconds in [1,30,60,300,900,10000]:
		var expected:Array[Dictionary]=[]
		for k in m._recent_count:
			var idx := posmod(m._recent_head-m._recent_count+k,Monitor.HISTORY_SIZE)
			if float(m._recent[idx].t)>=m.elapsed-seconds:expected.append(m._recent[idx])
		if m.graph_points(seconds)!=expected:
			push_error("Graph window lost data or order")
			m.free()
			quit(1)
			return
	var times=[]
	var before=[]
	for i in 3:
		var start:=Time.get_ticks_usec()
		for j in 3000:old_points(m,30)
		before.append(Time.get_ticks_usec()-start)
		start=Time.get_ticks_usec()
		for j in 3000:m.graph_points(30)
		times.append(Time.get_ticks_usec()-start)
	print("PASS wrapped ring exact; 3000 calls 30-second graph usec old=",before," new=",times)
	m.free()
	quit()
