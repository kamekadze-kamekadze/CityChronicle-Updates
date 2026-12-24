extends SceneTree
## Mechanical unit tests only; artificial rows are never reported as game benchmarks.
func _initialize():
	var m=load("res://diagnostics/deep/live_matrix.gd").new()
	var bad:Array=[]
	var base={"frames":10,"wall_ms":200.0,"p95_ms":23.0,"p99_ms":24.0,"start_condition":{},"end_condition":{},"thermal_start":null,"thermal_end":null,"gpu_median_ms":15.0,"gpu_samples":10}
	var opt:Dictionary=base.duplicate(true);opt.wall_ms=180.0;opt.p99_ms=21.0;opt.gpu_median_ms=13.0
	for rep in 3:
		for kind in ["stock","npc","cafe","stock"]:
			m.summary.runs.append({"config":{"name":kind,"cache_class":"warm_process_fresh_scene","rep":rep,"cafe":kind=="cafe"},"ok":true,"phases":{"inside_cafe":base if kind=="stock" else opt}})
	m.analyze()
	var npc=m.summary.contrasts.filter(func(g):return g.group=="npc/inside_cafe")[0]
	var cafe=m.summary.contrasts.filter(func(g):return g.group=="cafe/inside_cafe")[0]
	if npc.usable_repeats!=3 or not npc.all_three_wall_improvements_exceed_drift or not npc.thermal_unconfirmed or npc.median_wall_saving_ms!=2.0 or npc.median_gpu_saving_ms!=2.0 or npc.median_p99_saving_ms!=3.0:bad.append("matched three-way medians")
	if cafe.usable_repeats!=0 or cafe.median_wall_saving_ms!=null:bad.append("unexercised factor")
	var drift:Dictionary=base.duplicate(true);drift.wall_ms=250.0
	if m.compare_rows(base,opt,drift).comparable:bad.append("reject control drift")
	var mismatched:Dictionary=opt.duplicate(true);mismatched.end_condition.visible_ids=[5]
	if m.compare_rows(base,mismatched,base).comparable:bad.append("reject roster drift")
	var overheated:Dictionary=opt.duplicate(true);overheated.thermal_end=4
	if m.compare_rows(base,overheated,base).comparable:bad.append("reject severe thermals")
	m.free();print("LIVE_MATRIX_STATS errors=",bad);quit(0 if bad.is_empty() else 1)
