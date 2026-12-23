extends SceneTree
const REPORT_PATH = "res://diagnostics/graphics_report.gd"
var failed := 0
func expect(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL ",label)
func sample(role: String, ms: float, rep: int) -> Dictionary:
	var frames := []
	frames.resize(100)
	frames.fill(ms)
	return {"pair_id":"shadow_%d"%rep, "factor":"shadow", "case":role, "role":role, "repetition":rep, "order":rep*3+["baseline","variant","restored"].find(role), "affected":8 if role=="variant" else 0, "condition_key":"world-seed-time-camera", "renderer":"mobile","render_size":[1440,648],"thermal_start":1,"thermal_end":1,"valid":true,"resolution_verified":true,"state_verified":true,"output_size":[1440,648],"fps_cap":60,"adaptive":0,"minute":780,"frame_ms":frames,"gpu_render_ms":frames,"cpu_render_ms":[null],"draws":[12],"primitives":[120],"shadow_primitives":[0]}
func _initialize() -> void:
	if not ResourceLoader.exists(REPORT_PATH):
		printerr("FAIL graphics diagnostics report writer is missing"); quit(1); return
	var report: Variant=load(REPORT_PATH)
	var f:=[];f.resize(100);f.fill(10.0);f[99]=100.0
	var s:Dictionary=report.summarize({"frame_ms":f,"cpu_render_ms":[0.0,null],"gpu_render_ms":[null,4.0],"shadow_primitives":[0]})
	expect(is_equal_approx(s.fps,100000.0/1090) and s.low1==10.0 and s.p99==10.0 and s.max==100.0,"FPS, long frame retained, nearest-rank P99")
	expect(s.cpu_render_ms==null and s.gpu_render_ms==4.0 and s.shadow_primitives==0,"missing timers vs real zero counter")
	expect(report.summarize({"frame_ms":[0,10]}).fps==null,"never silently drop invalid wall sample")
	expect(report.summarize({"frame_ms":[10,10]}).low1==null,"short sample suppresses noisy 1% low")
	var runs:Array=[]
	for i in 3:runs.append_array([sample("baseline",25,i),sample("variant",20,i),sample("restored",25,i)])
	var malformed: Array = []
	for field in ["resolution_verified","state_verified","fps_cap","adaptive","output_size"]:
		malformed=runs.duplicate(true)
		for i in [1,4,7]:malformed[i].erase(field)
		expect(report.analyze(malformed).ranking.is_empty(),"missing "+field+" must fail closed")
	for field in ["output_size","fps_cap","adaptive","state_verified"]:
		malformed=runs.duplicate(true)
		for i in [1,4,7]:malformed[i][field]={"output_size":[100,100],"fps_cap":30,"adaptive":1,"state_verified":false}[field]
		expect(report.analyze(malformed).ranking.is_empty(),"mismatched "+field+" must fail closed")
	var analysis:Dictionary=report.analyze(runs)
	expect(analysis.ranking.size()==1 and analysis.ranking[0].frame_gain_ms==5.0 and analysis.ranking[0].gpu_gain_ms==5.0,"three matched triples ranked")
	runs[1].render_size=[800,600];runs[4].thermal_end=4;runs[7].affected=0
	expect(report.analyze(runs).ranking.is_empty(),"wrong resolution, thermal change and no-op excluded")
	runs=[sample("baseline",25,1),sample("variant",30,1),sample("restored",33,1)]
	expect(report.analyze(runs).ranking.is_empty(),"baseline drift excluded")
	var more: Array=[]
	for i in 3:
		for factor in ["wall","gpu"]:
			for role in ["baseline","variant","restored"]:
				var r=sample(role,(12.0 if factor=="wall" else 15.0) if role=="variant" else 16.0,i)
				r.factor=factor;r.pair_id=factor+str(i)
				r.gpu_render_ms=r.frame_ms.duplicate()
				r.gpu_render_ms.fill((12.0 if factor=="gpu" else 15.0) if role=="variant" else 16.0)
				r.pss_mib=[510.0,520.0,701.0]
				more.append(r)
	var ar: Dictionary=report.analyze(more)
	expect(ar.has("gpu_ranking") and ar.gpu_ranking.size()==2 and ar.gpu_ranking[0].factor=="gpu" and ar.ranking[0].factor=="wall","distinct timing rankings under FPS limit")
	expect(report.summarize(more[0]).get("peak_pss_mib")==701.0,"peak memory is maximum sampled, not median")
	for rr in more:
		if rr.role=="variant":
			rr.frame_ms=rr.frame_ms.duplicate();rr.frame_ms.fill(20.0)
	expect(report.analyze(more).ranking[0].frame_gain_ms<0,"negative effects preserved")
	for rr in more:rr.thermal_start=null
	expect(report.analyze(more).ranking.is_empty() and report.analyze(more).pairs[0].heat_unknown,"unknown heat preliminary")
	var scales: Array=[]
	for i in 3:
		for role in ["baseline","variant","restored"]:
			var rr=sample(role,20.0 if role=="variant" else 25.0,i)
			rr.factor="render_scale_60pct";rr.output_size=[1440,648];rr.scale=0.6 if role=="variant" else 1.0
			if role=="variant":rr.render_size=[864,389]
			scales.append(rr)
	var scale_result: Dictionary=report.analyze(scales)
	expect(scale_result.get("scale_comparisons",[]).size()==1 and scale_result.ranking.is_empty(),"deliberate scale A/B/A is shown separately, never ranked as fixed-size effect")
	scales[0].output_size=[1800,800]
	expect(report.analyze(scales).get("scale_comparisons",[]).is_empty(),"scale test still requires identical output surface")
	# Two independent condition groups: render HTML should label each scene.
	var mixed: Array=[]
	for j in 3:
		for role in ["baseline","variant","restored"]:
			for minute in [780,1320]:
				var rr=sample(role,25.0 if role!="variant" else (20.0 if minute==780 else 23.0),j)
				rr.minute=minute;rr.condition_key="scene "+str(minute);rr.pair_id=str(minute)+str(j)
				mixed.append(rr)
	var mixed_html:String=report.render_html({"runs":mixed})
	expect(mixed_html.contains("13:00") and mixed_html.contains("22:00"),"rank tables distinguished by condition/day/night")
	var data={"metadata":{"label":"</script><img src=x>"},"runs":runs}
	var html:String=report.render_html(data)
	expect(not html.contains("<img src=x>") and html.contains("data-encoding='gzip+base64'") and html.contains("33"),"HTML is standalone, safe and contains raw data")
	var regex:=RegEx.new()
	regex.compile("<script id='graphics-diagnostic-data' type='application/octet-stream' data-encoding='gzip[+]base64'>([^<]+)</script>")
	var encoded:RegExMatch=regex.search(html)
	expect(encoded!=null,"raw block is inert gzip/base64")
	if encoded:
		var raw:=Marshalls.base64_to_raw(encoded.get_string(1)).decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
		expect(raw==JSON.stringify(data,"",true,true),"lossless full-precision raw JSON roundtrip")
		expect(JSON.parse_string(raw).metadata.label==data.metadata.label,"escaped markup preserved as data")
	var w:Dictionary=report.write_report(data);var w2:Dictionary=report.write_report(data)
	expect(w.ok and w2.ok and w.path!=w2.path,"distinct nonoverwriting local HTML")
	if w.ok: expect(FileAccess.get_file_as_string(w.path)==html,"file matches rendered HTML")
	if failed==0:print("PASS graphics_diagnostic_report")
	quit(1 if failed else 0)
