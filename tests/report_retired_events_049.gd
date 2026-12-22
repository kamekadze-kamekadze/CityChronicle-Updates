extends SceneTree
const Export=preload("res://perf/performance_export.gd")
func _initialize():run.call_deferred()
func run():
	var m=root.get_node("PerformanceMonitor")
	m.set_process(false)
	m.clear_history()
	m._apply_context({"phase":"play","location":"Тест","scene":"main","profile":"ultra","action":"","game_minute_of_day":1350,"night_factor":1.0})
	for i in range(497):
		m._sample_frame(70.0)
		for j in range(22):m._sample_frame(16.67)
	m._finish_event(true)
	m._complete_windows(true)
	var r:Dictionary=m.report()
	var decoded=Export.extract_payload(Export.html_text(r))
	if r.event_count!=497 or decoded.events.size()!=128 or decoded.get("retired_event_summaries",[]).size()!=369:
		printerr("FAIL retired summaries lost: event_count=",r.event_count," detailed=",decoded.events.size());quit(1);return
	var ids:Dictionary={}
	for e in decoded.events+decoded.retired_event_summaries:ids[e.event_id]=true
	assert(ids.size()==497)
	assert(decoded.retired_event_summaries[0].event_id==1 and not decoded.retired_event_summaries[0].has("window"))
	assert(decoded.retired_event_summaries[0].game_minute_of_day==1350)
	assert(decoded.retired_event_dropped==0)
	# Simulate compact archive overflow and a non-zero timed-slice origin.
	var original_t := float(m._retired_event_summaries[10].t)
	m._retired_event_dropped=1
	assert(m.start_duration(1))
	m._manual_start=original_t-0.1
	m._manual_started_at="2026-12-22T00:00:00Z"
	m._finish_duration("Тест")
	var timed:Dictionary=m._timed_report
	assert(timed.event_count==null and int(timed.event_count_lower_bound)>0)
	var first:Dictionary=timed.retired_event_summaries[0]
	assert(float(first.t)>=0.0 and float(first.t)<0.5 and is_equal_approx(float(m._retired_event_summaries[10].t),original_t))
	m._report_service.finish()
	m.clear_history()
	assert(m.report().retired_event_summaries.is_empty())
	print("PASS all 497 event identities retained, bounded old window summaries, no stale history")
	quit(0)
