extends RefCounted
## Private diagnostic, timing includes every interval while recording. GPU samples
## are last-published viewport counters, not frame-correlated timestamps.
const STORAGE=preload("res://perf/android_report_storage.gd")
var phases:Dictionary={}
var samples:Array[Dictionary]=[]
var events:Array[Dictionary]=[]
var active:=false
var start_us:=0
var last_us:=0
var sample_us:=0
var limit_s:=1200.0
var test_mode:=""
var meta:Dictionary={}
var writer:Thread
var result:Dictionary={}
var total_frames:=0
var current_phase:="startup"

func begin(duration:float,mode:String,metadata:Dictionary):
	if active or writer!=null:return
	phases.clear();samples.clear();events.clear();total_frames=0;current_phase="startup";result={}
	start_us=Time.get_ticks_usec();last_us=start_us;sample_us=start_us
	limit_s=duration;test_mode=mode;meta=metadata.duplicate(true);active=true

func elapsed()->float:
	return float(Time.get_ticks_usec()-start_us)/1000000.0 if active else 0.0

func frame(phase:String,stats:Dictionary,snapshot:Dictionary)->bool:
	if not active:return false
	var now:=Time.get_ticks_usec()
	var ms:=float(now-last_us)/1000.0
	last_us=now
	if phase!=current_phase:
		events.append({"from":current_phase,"to":phase,"t":float(now-start_us)/1000000.0})
		current_phase=phase
	if not phases.has(phase):phases[phase]=[]
	phases[phase].append(ms);total_frames+=1
	if now-sample_us>=1000000:
		sample_us=now
		var row:Dictionary={"t":float(now-start_us)/1000000.0,"phase":phase,"district":stats.duplicate(true)}
		for key in ["render_cpu_ms","render_gpu_ms","draw_calls","primitives","shadow_primitives","shadow_draw_calls","pss_bytes","rss_bytes","gpu_bytes","thermal_status","process_ms","physics_ms","renderer","resolution","sample_usec","pss_source","rss_source"]:
			row[key]=snapshot.get(key)
		samples.append(row)
	return elapsed()>=limit_s

static func metrics(frames:PackedFloat32Array)->Dictionary:
	if frames.is_empty():return {"frames":0}
	var sorted:=frames.duplicate();sorted.sort()
	var total:=0.0;var long50:=0;var long100:=0
	for ms in sorted:
		total+=ms
		if ms>50.0:long50+=1
		if ms>100.0:long100+=1
	var n:=sorted.size()
	var tail:=0.0;var count:=maxi(1,ceili(n*0.01))
	for i in range(n-count,n):tail+=sorted[i]
	return {"frames":n,"fps":1000.0*n/maxf(total,0.001),"1pct_low":1000.0*count/maxf(tail,0.001),"p95":sorted[clampi(ceili(n*0.95)-1,0,n-1)],"p99":sorted[clampi(ceili(n*0.99)-1,0,n-1)],"max":sorted[n-1],"over50":long50,"over100":long100,"over50_share":100.0*long50/n,"over100_share":100.0*long100/n}

func stop(reason:String,final_state:Dictionary)->void:
	if not active:return
	var duration:=float(last_us-start_us)/1000000.0;active=false
	var data={"lab":"district050","mode":test_mode,"reason":reason,"duration_sec":duration,"planned_sec":limit_s,"identity":meta,"raw_frames":phases,"samples":samples,"events":events,"final_state":final_state,"raw_count":total_frames}
	writer=Thread.new()
	if writer.start(export_report.bind(data),Thread.PRIORITY_LOW)!=OK:
		writer=null;result={"error":"Не удалось запустить экспорт"}

func poll()->Dictionary:
	if writer!=null and not writer.is_alive():
		result=writer.wait_to_finish();writer=null
	return result

static func export_report(data:Dictionary)->Dictionary:
	var rows:Dictionary={}
	for k in data.raw_frames:rows[k]=metrics(PackedFloat32Array(data.raw_frames[k]))
	data["phase_stats"]=rows
	var html:="<html lang='ru'><meta charset='utf-8'><meta name='viewport' content='width=device-width'><title>CityChronicle — тестовый район 0.5.0</title><style>body{background:#101c22;color:#def0e6;font:15px system-ui;margin:20px}table{border-collapse:collapse;width:100%}td,th{padding:7px;border:1px solid #536a69;text-align:right}th:first-child,td:first-child{text-align:left}pre{white-space:pre-wrap;overflow-wrap:anywhere}</style><h1>CityChronicle 0.5.0 · тестовый район</h1>"
	html+="<p>Режим: %s · %.1f с · %s. Это изолированный район, не полный город. GPU — асинхронные показания; отсутствие термальных данных не означает отсутствие нагрева.</p>"%[str(data.mode).xml_escape(),data.duration_sec,str(data.reason).xml_escape()]
	html+="<h2>Все интервалы по фазам</h2><table><tr><th>Фаза</th><th>Кадры</th><th>FPS</th><th>1% Low</th><th>P95</th><th>P99</th><th>Макс.</th><th>&gt;50</th><th>&gt;100</th></tr>"
	for k in rows:
		var r:Dictionary=rows[k]
		html+="<tr><td>%s</td><td>%d</td><td>%.2f</td><td>%.2f</td><td>%.2f</td><td>%.2f</td><td>%.2f</td><td>%d</td><td>%d</td></tr>"%[str(k).xml_escape(),r.frames,r.fps,r["1pct_low"],r.p95,r.p99,r.max,r.over50,r.over100]
	html+="</table><h2>Параметры и итоговое состояние</h2><pre>"+JSON.stringify({"identity":data.identity,"final":data.final_state}, "  ").xml_escape()+"</pre>"
	html+="<h2>Поминутные показатели</h2><p>Полная секундная телеметрия включена в сжатый JSON. Н/д означает недоступность счётчика.</p><table><tr><th>t</th><th>Фаза</th><th>GPU ms</th><th>CPU render ms</th><th>Draws</th><th>Prims</th><th>Shadow prims</th><th>PSS (MiB)</th><th>Thermal</th></tr>"
	for s in data.samples:
		var t:float=s.t
		if int(t)%30!=0 and t>=2.0:continue
		html+="<tr><td>%.1f</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>"%[t,str(s.phase).xml_escape(),fmt(s.render_gpu_ms),fmt(s.render_cpu_ms),fmt(s.draw_calls),fmt(s.primitives),fmt(s.shadow_primitives),fmt(float(s.pss_bytes)/1048576.0 if s.pss_bytes!=null else null),fmt(s.thermal_status)]
	html+="</table>"
	var raw:=JSON.stringify(data).to_utf8_buffer()
	html+="<script id='district050-data' type='application/octet-stream' data-codec='gzip+base64' data-raw-bytes='%d'>%s</script></html>"%[raw.size(),Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))]
	var base:="user://performance/exports"
	if DirAccess.make_dir_recursive_absolute(base)!=OK:return {"error":"Не удалось открыть каталог"}
	var path:=base+"/CityChronicle-District050-"+Time.get_datetime_string_from_system(true).replace(":","-")+"-"+str(Time.get_ticks_usec())+".html"
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f==null:return {"error":"Не удалось записать"}
	f.store_string(html);f.flush();var ok:=f.get_error()==OK and f.get_length()==html.to_utf8_buffer().size();f.close()
	if not ok or DirAccess.rename_absolute(path+".tmp",path)!=OK:return {"error":"Неполная запись"}
	var output={"path":path,"frames":data.raw_count,"phases":rows}
	if OS.get_name()=="Android":
		var public_result:=STORAGE.save(path)
		if public_result.get("ok",false):output.public_path=str(public_result.location).path_join(str(public_result.name))
		else:output.error=public_result.get("message","Ошибка Downloads")
	return output

static func fmt(v:Variant)->String:
	return "н/д" if v==null else ("%.2f"%float(v) if v is float or v is int else str(v).xml_escape())
