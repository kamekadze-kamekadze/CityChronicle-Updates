extends RefCounted
## Private diagnostic, timing includes every interval while recording. GPU samples
## are last-published viewport counters, not frame-correlated timestamps.
const STORAGE=preload("res://perf/android_report_storage.gd")
var phases:Dictionary={}
var samples:Array[Dictionary]=[]
var events:Array[Dictionary]=[]
var operations:Array[Dictionary]=[]
var long_intervals:Array[Dictionary]=[]
var operations_dropped:=0
var long_intervals_omitted:=0
const MAX_OPS:=50000
const MAX_LONG:=30000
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
	phases.clear();samples.clear();events.clear();operations.clear();long_intervals.clear();operations_dropped=0;long_intervals_omitted=0;total_frames=0;current_phase="startup";result={}
	start_us=Time.get_ticks_usec();last_us=start_us;sample_us=start_us
	limit_s=duration;test_mode=mode;meta=metadata.duplicate(true);active=true

func elapsed()->float:
	return float(Time.get_ticks_usec()-start_us)/1000000.0 if active else 0.0

func record_operations(source:String,items:Array)->void:
	if not active:return
	for e in items:
		if operations.size()>=MAX_OPS:operations_dropped+=1;continue
		var entry:Dictionary=e.duplicate();entry.source=source;operations.append(entry)

func frame(phase:String,stats:Dictionary,snapshot:Dictionary,work:Dictionary={},focus:=Vector3.ZERO)->bool:
	if not active:return false
	var now:=Time.get_ticks_usec()
	var from:=last_us
	var ms:=float(now-from)/1000.0
	last_us=now
	if ms>33.3:
		if long_intervals.size()<MAX_LONG:long_intervals.append({"start_us":from,"end_us":now,"process_frame":Engine.get_process_frames(),"interval_ms":ms,"phase":phase,"focus":[focus.x,focus.y,focus.z],"work_us":work.duplicate()})
		else:long_intervals_omitted+=1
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
	var data={"lab":"district050","mode":test_mode,"reason":reason,"duration_sec":duration,"planned_sec":limit_s,"identity":meta,"raw_frames":phases,"samples":samples,"events":events,"clock_start_us":start_us,"operation_events":operations,"operation_events_dropped":operations_dropped,"long_intervals":long_intervals,"long_intervals_omitted":long_intervals_omitted,"final_state":final_state,"raw_count":total_frames}
	writer=Thread.new()
	if writer.start(export_report.bind(data),Thread.PRIORITY_LOW)!=OK:
		writer=null;result={"error":"Не удалось запустить экспорт"}

func poll()->Dictionary:
	if writer!=null and not writer.is_alive():
		result=writer.wait_to_finish();writer=null
	return result

static func export_report(data:Dictionary)->Dictionary:
	var rows:Dictionary={}
	var all_frames:=PackedFloat32Array()
	for k in data.raw_frames:
		var f:=PackedFloat32Array(data.raw_frames[k]);rows[k]=metrics(f);all_frames.append_array(f)
	rows["ALL"]=metrics(all_frames)
	var summary:Dictionary={}
	for k in rows:
		var fields:Dictionary={}
		for key in ["render_gpu_ms","render_cpu_ms","draw_calls","primitives","shadow_primitives","pss_bytes","rss_bytes","gpu_bytes","thermal_status"]:
			var vals:Array[float]=[]
			for row in data.samples:
				if k!="ALL" and row.phase!=k:continue
				if row.get(key)!=null:vals.append(float(row[key]))
			vals.sort()
			var mid:=floori(float(vals.size())/2.0)
			var median:Variant=null
			if not vals.is_empty():median=vals[mid] if vals.size()%2==1 else (vals[mid-1]+vals[mid])*0.5
			fields[key]={"samples":vals.size(),"median":median,"max":vals.back() if not vals.is_empty() else null}
		summary[k]=fields
	data["phase_stats"]=rows;data["sample_stats"]=summary
	var failures:Array[String]=[]
	if not bool(data.identity.get("hardware",false)):failures.append("Не физический Android")
	if data.duration_sec<1200.0:failures.append("Меньше 20 минут")
	if data.reason!="completed":failures.append("Неполный или недопущенный маршрут")
	if not bool(data.final_state.get("route_valid",false)):failures.append("Нет полного маршрута день/ночь")
	if not bool(data.final_state.get("resolution_verified",false)):failures.append("Фактическое разрешение не подтверждено")
	if not bool(data.final_state.get("asset_valid",false)):failures.append("Ошибки ресурсов или визуальных моделей")
	for location in ["street","park","waterfront","cafe","bus","taxi"]:
		for suffix in ["_day","_night"]:
			var k:String=location+suffix;var m:Dictionary=rows.get(k,{})
			if m.get("frames",0)<120:failures.append(k+": мало данных");continue
			if float(m.fps)<(45.0 if location=="cafe" else 40.0):failures.append(k+": ниже минимума FPS")
			if float(m["1pct_low"])<25.0:failures.append(k+": 1% Low ниже 25")
	if int(rows.ALL.get("over100",0))>0:failures.append("Есть интервалы >100 мс; проверить воспроизводимость и причину")
	data["numeric_gate"]={"minimum_numeric_conditions_met":failures.is_empty(),"failures":failures,"visual_acceptance":"Отдельная оценка владельцем; не автоматический выпуск","temperature_observed":summary.ALL.thermal_status.samples>0}
	var html:="<html lang='ru'><meta charset='utf-8'><meta name='viewport' content='width=device-width'><title>CityChronicle — тестовый район 0.5.0</title><style>body{background:#101c22;color:#def0e6;font:15px system-ui;margin:20px}table{border-collapse:collapse;width:100%}td,th{padding:7px;border:1px solid #536a69;text-align:right}th:first-child,td:first-child{text-align:left}pre{white-space:pre-wrap;overflow-wrap:anywhere}</style><h1>CityChronicle 0.5.0 · тестовый район</h1>"
	html+="<p>Режим: %s · %.1f с · %s. Это изолированный район, не полный город. GPU — асинхронные показания; отсутствие термальных данных не означает отсутствие нагрева.</p>"%[str(data.mode).xml_escape(),data.duration_sec,str(data.reason).xml_escape()]
	html+="<h2>Численный допуск</h2><pre>"+JSON.stringify(data.numeric_gate,"  ").xml_escape()+"</pre><h2>Все интервалы по фазам</h2><table><tr><th>Фаза</th><th>Кадры</th><th>FPS</th><th>1% Low</th><th>P95</th><th>P99</th><th>Макс.</th><th>&gt;50</th><th>&gt;100</th></tr>"
	for k in rows:
		var r:Dictionary=rows[k]
		html+="<tr><td>%s</td><td>%d</td><td>%.2f</td><td>%.2f</td><td>%.2f</td><td>%.2f</td><td>%.2f</td><td>%d</td><td>%d</td></tr>"%[str(k).xml_escape(),r.frames,r.fps,r["1pct_low"],r.p95,r.p99,r.max,r.over50,r.over100]
	html+="</table><h2>Длительные интервалы и операции</h2><p>Для всех интервалов &gt;33,3 мс сохранены точные монотонные границы, координаты, frame ID и вложенные CPU этапы. События активации/смены/выгрузки и поездок записываются отдельно, с тем же временем; совпадение не доказывает причинность. Сырые данные ниже.</p><p>События: %d; пропущено: %d; записано подробностей длительных интервалов: %d; подробностей сверх лимита: %d. Все исходные интервалы остаются в статистике.</p>"%[data.operation_events.size(),data.operation_events_dropped,data.long_intervals.size(),data.long_intervals_omitted]
	html+="<h2>GPU, CPU, память и температура по фазам (медианы / пики)</h2><table><tr><th>Фаза</th><th>GPU ms med</th><th>CPU render ms med</th><th>Draw med</th><th>Prims med</th><th>Shadow prims med</th><th>PSS max MiB</th><th>Thermal max</th></tr>"
	for k in rows:
		var m:Dictionary=summary[k]
		html+="<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>"%[str(k).xml_escape(),fmt(m.render_gpu_ms.median),fmt(m.render_cpu_ms.median),fmt(m.draw_calls.median),fmt(m.primitives.median),fmt(m.shadow_primitives.median),fmt(float(m.pss_bytes.max)/1048576.0 if m.pss_bytes.max!=null else null),fmt(m.thermal_status.max)]
	html+="</table><h2>Параметры и итоговое состояние</h2><pre>"+JSON.stringify({"identity":data.identity,"final":data.final_state.duplicate() if not data.final_state.has("gallery") else {"route":data.final_state.play,"population":data.final_state.population,"streaming":data.final_state.streaming,"cafe":data.final_state.cafe,"native_end":data.final_state.native_end,"resolution_verified":data.final_state.resolution_verified,"route_valid":data.final_state.route_valid,"phase_visits":data.final_state.phase_visits}}, "  ").xml_escape()+"</pre>"
	html+="<h2>Поминутные показатели</h2><p>Полная секундная телеметрия включена в сжатый JSON. Н/д означает недоступность счётчика.</p><table><tr><th>t</th><th>Фаза</th><th>GPU ms</th><th>CPU render ms</th><th>Draws</th><th>Prims</th><th>Shadow prims</th><th>PSS (MiB)</th><th>Thermal</th></tr>"
	for s in data.samples:
		var t:float=s.t
		if int(t)%30!=0 and t>=2.0:continue
		html+="<tr><td>%.1f</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>"%[t,str(s.phase).xml_escape(),fmt(s.render_gpu_ms),fmt(s.render_cpu_ms),fmt(s.draw_calls),fmt(s.primitives),fmt(s.shadow_primitives),fmt(float(s.pss_bytes)/1048576.0 if s.pss_bytes!=null else null),fmt(s.thermal_status)]
	html+="</table><h2>Снимки (вне измеряемых интервалов)</h2><p>Изображения фактически сняты и уменьшены только для HTML. Это не измерение качества по сравнению с другим городом.</p>"
	for shot in data.final_state.get("gallery",[]):
		html+="<p>%s · %s · исходный размер %s</p><img style=\'max-width:100%\' src=\'data:image/jpeg;base64,%s\'>" % [str(shot.location).xml_escape(),str(shot.minute),str(shot.original_size).xml_escape(),shot.preview_jpg]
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
