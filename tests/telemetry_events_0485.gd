extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var m := root.get_node("PerformanceMonitor")
	m.set_process(false)
	m.clear_history()
	m._apply_context({"phase":"play","location":"Тест","scene":"main","profile":"ultra","action":""})
	for i in range(6):
		m._sample_frame(70.0)
		for j in range(20): m._sample_frame(16.66)
	m._sample_frame(1100.0)
	var r: Dictionary = m.report()
	assert(r.event_count == 7 and r.events.size() == 7 and r.pending_event_windows == 7)
	assert(r.events[0].window_state == "pending" and r.events[-1].window_state == "active")
	assert(r.events[-1].event_id == 7 and r.events[-1].peak_frame_id > r.events[0].peak_frame_id)
	assert(r.threshold_counts[-1] == 1 and r.steady_summary.samples == r.summary.samples)
	m._sample_frame(1200.0)
	assert(r.events[-1].peak_ms == 1100.0)
	m._finish_event(true)
	m._complete_windows(true)
	r = m.report()
	assert(r.event_count == r.events.size()+r.dropped_events and r.pending_event_windows == 0)
	print("PASS 0485 exports all active/pending/finalized events, stable checkpoint identity")
	quit(0)
