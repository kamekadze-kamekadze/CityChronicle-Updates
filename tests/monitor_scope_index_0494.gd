extends SceneTree
const Monitor=preload("res://perf/performance_monitor.gd")
func _initialize():
	var all:=Monitor.SCOPES.duplicate();all.append(&"not_a_scope")
	assert(Monitor.SCOPE_INDEX.size()==Monitor.SCOPES.size())
	for key in all:assert(Monitor.SCOPES.find(key)==Monitor.SCOPE_INDEX.get(key,-1))
	var old:Array[int]=[];var new:Array[int]=[]
	for trial in 5:
		var sum_a:=0
		var t:=Time.get_ticks_usec()
		for j in 10000:
			for key in all:sum_a+=Monitor.SCOPES.find(key)
		old.append(Time.get_ticks_usec()-t)
		var sum_b:=0
		t=Time.get_ticks_usec()
		for j in 10000:
			for key in all:sum_b+=int(Monitor.SCOPE_INDEX.get(key,-1))
		new.append(Time.get_ticks_usec()-t)
		assert(sum_a==sum_b)
	print("MONITOR_SCOPE_0494 old_us=",old," new_us=",new," lookups=",10000*all.size())
	quit()
