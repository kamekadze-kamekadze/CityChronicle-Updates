extends RefCounted
## Diagnostic-only. Generate on a worker after measurement; no SceneTree or save access.
const Storage = preload("res://perf/android_report_storage.gd")
const METRICS = ["cpu_render_ms","gpu_render_ms","gpu_memory_mib","visible_draws","visible_primitives","shadow_draws","draws","primitives","shadow_primitives","objects","pss_mib","rss_mib","cpu_process_ms"]
const MAX_CONTROL_DRIFT := 0.10
const MIN_REPETITIONS := 3

static func _number(v:Variant)->bool:
	return (typeof(v)==TYPE_FLOAT or typeof(v)==TYPE_INT) and is_finite(float(v))

static func _values(v:Variant, allow_zero:bool)->Array:
	var a:Array=[]
	if not (v is Array or v is PackedFloat32Array or v is PackedFloat64Array or v is PackedInt32Array or v is PackedInt64Array): return a
	for x in v:
		if _number(x) and (float(x)>0.0 or (allow_zero and float(x)==0.0)):a.append(float(x))
	a.sort()
	return a

static func _median(a:Array)->Variant:
	if a.is_empty():return null
	var i:=floori(a.size()*0.5)
	return a[i] if a.size()%2==1 else (a[i-1]+a[i])*0.5

static func _q(a:Array,q:float)->Variant:
	return a[clampi(ceili(a.size()*q)-1,0,a.size()-1)] if not a.is_empty() else null

static func summarize(run:Dictionary)->Dictionary:
	var frames:Variant=run.get("frame_ms",[])
	var a:=_values(frames,false)
	var n:=a.size()
	var out:={"frames":n,"fps":null,"low1":null,"p95":null,"p99":null,"max":null,"mean_ms":null,"over_33":null,"over_50":null,"over_100":null,"over_250":null,"coverage":{}}
	if n>0 and n==frames.size():
		var total:=0.0
		out.over_33=0;out.over_50=0;out.over_100=0;out.over_250=0
		for x in a:
			total+=x
			if x>33.3:out.over_33+=1
			if x>50.0:out.over_50+=1
			if x>100.0:out.over_100+=1
			if x>250.0:out.over_250+=1
		out.mean_ms=total/n;out.fps=1000.0/out.mean_ms
		out.p95=_q(a,0.95);out.p99=_q(a,0.99);out.max=a[-1]
		if n>=100:
			var tail:=ceili(0.01*n);var slow:=0.0
			for i in range(n-tail,n):slow+=a[i]
			out.low1=1000.0*tail/slow
	for key in METRICS:
		var vals:=_values(run.get(key,[]),not key.ends_with("_ms"))
		out[key]=_median(vals);out.coverage[key]=vals.size()
		if key in ["pss_mib","rss_mib"]:out["peak_"+key]=null if vals.is_empty() else vals[-1]
	return out

static func _same_positive_size(a:Variant,b:Variant)->bool:
	return a is Array and b is Array and a.size()==2 and a==b and _number(a[0]) and _number(a[1]) and a[0]>0 and a[1]>0

static func _explicit_true(v:Variant)->bool:
	return typeof(v)==TYPE_BOOL and bool(v)

static func _adaptive_disabled(v:Variant)->bool:
	return (typeof(v)==TYPE_BOOL and not bool(v)) or (_number(v) and float(v)==0.0)

static func _judge(rows:Array)->Dictionary:
	var by_role:={}
	for r in rows:
		var role:String=str(r.get("role",""))
		if by_role.has(role):return {"reason":"повтор роли внутри пары"}
		by_role[role]=r
	if rows.size()!=3 or not (by_role.has("baseline") and by_role.has("variant") and by_role.has("restored")):return {"reason":"неполная тройка A/B/A"}
	var a:Dictionary=by_role.baseline;var b:Dictionary=by_role.variant;var c:Dictionary=by_role.restored
	if int(b.get("affected",0))<=0:return {"reason":"нет затронутой цели"}
	var sorted_orders:=[int(a.get("order",-1)),int(b.get("order",-1)),int(c.get("order",-1))]
	if sorted_orders[0]<0 or sorted_orders[1]!=sorted_orders[0]+1 or sorted_orders[2]!=sorted_orders[1]+1:return {"reason":"нет последовательных контрольных A до и после B"}
	if str(b.get("condition_key","")).is_empty() or str(b.get("renderer","")).is_empty():return {"reason":"не указаны условия или рендерер"}
	var scale_test:bool=b.get("factor")=="render_scale_60pct"
	if scale_test:
		var ref:Variant=a.get("render_size");var reduced:Variant=b.get("render_size")
		if not _same_positive_size(ref,c.get("render_size")) or not _same_positive_size(reduced,reduced):return {"reason":"нет измеренных размеров A/B/A или размер не восстановлен"}
		if not _same_positive_size(a.get("output_size"),b.get("output_size")) or not _same_positive_size(a.get("output_size"),c.get("output_size")):return {"reason":"сменилась поверхность вывода"}
		if minf(ref[0],ref[1])<=0.0 or reduced[0]>=ref[0] or reduced[1]>=ref[1] or absf(float(reduced[0])/ref[0]-0.6)>0.025 or absf(float(reduced[1])/ref[1]-0.6)>0.025:return {"reason":"не подтверждены фактические размеры 100% → 60% → 100%"}
	var heat:int=-1;var unknown_heat:=false
	for r in [a,b,c]:
		if not _explicit_true(r.get("valid")) or not _explicit_true(r.get("resolution_verified")) or not _explicit_true(r.get("state_verified")):return {"reason":"невалидный прогон, состояние или размеры не подтверждены"}
		if not _same_positive_size(b.get("output_size"),r.get("output_size")):return {"reason":"сменилась или не подтверждена поверхность вывода"}
		if not _number(r.get("fps_cap")) or float(r.fps_cap)<0 or float(int(r.fps_cap))!=float(r.fps_cap):return {"reason":"не подтверждён лимит FPS"}
		for field in ["condition_key","renderer","repetition","factor","fps_cap","route","minute","weather"]:
			if r.get(field)!=b.get(field):return {"reason":"несопоставимые параметры: "+field}
		if not scale_test and not _same_positive_size(b.get("render_size"),r.get("render_size")):return {"reason":"разное или неизвестное разрешение"}
		if not _adaptive_disabled(r.get("adaptive")):return {"reason":"активна или не проверена адаптивная графика"}
		for field in ["thermal_start","thermal_end"]:
			var t:Variant=r.get(field)
			if not _number(t) or int(t)<0 or int(t)>6:unknown_heat=true
			elif int(t)>=3 or (heat!=-1 and heat!=int(t)):return {"reason":"изменился термальный класс или зафиксирован сильный нагрев"}
			else:heat=int(t)
	if b.get("comparison") in ["extreme_implementation_v1","extreme_deep_v2"]:
		for r in [a,b,c]:
			if r.get("profile")!="extreme" or r.get("actual_msaa")!=Viewport.MSAA_4X or r.get("scale")!=1.0 or r.get("renderer")!="mobile" or str(r.get("driver","")).to_lower()!="vulkan" or not _same_positive_size(r.get("required_size"),r.get("render_size")) or r.get("settings")!=a.get("settings") or r.get("fps_cap")!=60:
				return {"reason":"нарушены фактические условия Extreme"}
	var sa:=summarize(a);var sb:=summarize(b);var sc:=summarize(c)
	if sa.mean_ms==null or sb.mean_ms==null or sc.mean_ms==null or sa.frames!=sb.frames or sc.frames!=sb.frames:return {"reason":"повреждённая или разная выборка кадров"}
	var baseline:float=(sa.mean_ms+sc.mean_ms)/2.0
	if absf(sa.mean_ms-sc.mean_ms)>MAX_CONTROL_DRIFT*baseline:return {"reason":"дрейф контрольного кадра > 10%"}
	var gpu:Variant=null;var gpu_note:=""
	if sa.gpu_render_ms!=null and sb.gpu_render_ms!=null and sc.gpu_render_ms!=null and mini(sa.coverage.gpu_render_ms,mini(sb.coverage.gpu_render_ms,sc.coverage.gpu_render_ms))>=ceili(0.8*sb.frames):
		var gc:float=(sa.gpu_render_ms+sc.gpu_render_ms)/2.0
		if absf(sa.gpu_render_ms-sc.gpu_render_ms)<=MAX_CONTROL_DRIFT*gc:gpu=gc-sb.gpu_render_ms
		else:gpu_note="дрейф GPU > 10%"
	else:gpu_note="GPU-таймер отсутствует или покрытие < 80%"
	var counters:={}
	for k in ["draws","primitives","shadow_draws","shadow_primitives","visible_primitives","visible_draws"]:
		counters[k]=(sa[k]+sc[k])*0.5-sb[k] if _number(sa[k]) and _number(sb[k]) and _number(sc[k]) else null
	return {"reason":"","frame_control_ms":baseline,"gpu_control_ms":(sa.gpu_render_ms+sc.gpu_render_ms)*0.5 if gpu!=null else null,"counter_deltas":counters,"kind":b.get("kind","legacy"),"visual":b.get("visual_gate","not measured"),"comparison":b.get("comparison","legacy"),"factor":b.factor,"condition":b.condition_key,"renderer":b.renderer,"render_size":b.render_size,"output_size":b.output_size,"fps_cap":b.fps_cap,"minute":b.get("minute"),"repetition":b.repetition,"frame_gain_ms":baseline-sb.mean_ms,"gpu_gain_ms":gpu,"gpu_note":gpu_note,"observed_thermal":heat if heat>=0 else null,"heat_unknown":unknown_heat,"thermal":null if unknown_heat else heat,"frames":sb.frames,"scale_test":scale_test,"baseline_size":a.render_size,"wall_control_difference_ms":absf(sa.mean_ms-sc.mean_ms)}

static func analyze(runs:Array)->Dictionary:
	var pairs:={};var groups:={};var details:=[]
	for r in runs:
		if not r is Dictionary or not r.get("role","") in ["baseline","variant","restored"]:continue
		var id:String=str(r.get("pair_id",""))
		if id.is_empty():continue
		if not pairs.has(id):pairs[id]=[]
		pairs[id].append(r)
	for id in pairs:
		var d:=_judge(pairs[id]);d.pair_id=id;details.append(d)
		if not d.reason.is_empty():continue
		var key:=JSON.stringify([d.factor,d.condition,d.renderer,d.render_size,d.output_size,d.baseline_size,d.fps_cap,d.minute,d.thermal])
		if not groups.has(key):groups[key]=[]
		groups[key].append(d)
	var ranking:=[];var preliminary:=[];var scale_comparisons:=[]
	for k in groups:
		var g:Array=groups[k];var seen:={};var wall:=[];var gpu:=[];var jitter:=[];var duplicate:=false
		for d in g:
			if seen.has(d.repetition):duplicate=true
			seen[d.repetition]=true;wall.append(d.frame_gain_ms);jitter.append(d.wall_control_difference_ms)
			if d.gpu_gain_ms!=null:gpu.append(d.gpu_gain_ms)
		wall.sort();gpu.sort();jitter.sort()
		if duplicate or seen.size()<MIN_REPETITIONS:continue
		var visual_unverified:bool=g.any(func(d):return (d.comparison=="extreme_implementation_v1" or d.kind=="quality_candidate") and d.visual!="exact")
		var bucket:Array=preliminary if (g[0].heat_unknown or visual_unverified) else (scale_comparisons if g[0].scale_test else ranking)
		bucket.append({"quality_needs_review":visual_unverified,"heat_unknown":g[0].heat_unknown,"baseline_size":g[0].baseline_size,"factor":g[0].factor,"condition":g[0].condition,"renderer":g[0].renderer,"render_size":g[0].render_size,"output_size":g[0].output_size,"minute":g[0].minute,"fps_cap":g[0].fps_cap,"thermal":g[0].thermal,"reps":g.size(),"frame_gain_ms":_median(wall),"gpu_gain_ms":_median(gpu) if gpu.size()==g.size() else null,"min_gain_ms":wall[0],"max_gain_ms":wall[-1],"median_control_difference_ms":_median(jitter),"mixed":wall[0]<0 and wall[-1]>0})
	ranking.sort_custom(func(x,y):return float(x.frame_gain_ms)>float(y.frame_gain_ms))
	var gpu_ranking:Array=ranking.filter(func(d):return d.gpu_gain_ms!=null)
	gpu_ranking.sort_custom(func(x,y):return float(x.gpu_gain_ms)>float(y.gpu_gain_ms))
	preliminary.sort_custom(func(x,y):return float(x.frame_gain_ms)>float(y.frame_gain_ms))
	return {"factorials":factorial(details),"ranking":ranking,"preliminary":preliminary,"gpu_ranking":gpu_ranking,"scale_comparisons":scale_comparisons,"pairs":details}

## Signed intervention contrast: joint saving minus the two separate savings.
## Positive => larger joint saving, negative => overlap. This sign convention is
## for SAVINGS; it is not the interaction coefficient of the absolute costs.
static func factorial(details:Array)->Array:
	var factors_by_time:={780:["sun_off","vegetation_hidden","vegetation_hidden_sun_off"],1320:["bank_off","street_off","all_off"]}
	var grouped:={}
	for d in details:
		if not d.get("reason","unvalidated").is_empty():continue
		var factors:Array=factors_by_time.get(int(d.minute),[])
		if d.factor not in factors:continue
		var key:=JSON.stringify([d.minute,d.condition,d.renderer,d.render_size,d.output_size,d.fps_cap,d.repetition,d.thermal,d.get("observed_thermal")])
		if not grouped.has(key):grouped[key]={}
		var group:Dictionary=grouped[key]
		if group.has(d.factor):group[d.factor]=null
		else:group[d.factor]=d
	var rows:Array=[]
	for key in grouped:
		var group:Dictionary=grouped[key];var info:Array=JSON.parse_string(key)
		var f:Array=factors_by_time[int(info[0])]
		if not (group.get(f[0]) is Dictionary and group.get(f[1]) is Dictionary and group.get(f[2]) is Dictionary):continue
		var row:={"minute":int(info[0]),"repetition":int(info[6]),"heat_unknown":info[7]==null,"first":f[0],"second":f[1],"joint":f[2],"condition":info[1],"gpu":null,"wall":null,"invalid_reason":{}}
		for metric in ["gpu","wall"]:
			var k:String="gpu_gain_ms" if metric=="gpu" else "frame_gain_ms"
			var ck:String="gpu_control_ms" if metric=="gpu" else "frame_control_ms"
			var a=group[f[0]].get(k);var b=group[f[1]].get(k);var both=group[f[2]].get(k)
			var controls:=_values([group[f[0]].get(ck),group[f[1]].get(ck),group[f[2]].get(ck)],false)
			if controls.size()!=3 or not (_number(a) and _number(b) and _number(both)):
				row.invalid_reason[metric]="контроль или таймер недоступен";continue
			if (float(controls.max())-float(controls.min()))>MAX_CONTROL_DRIFT*float(_median(controls)):
				row.invalid_reason[metric]="исходные контроли между тройками разошлись >10%";continue
			row[metric]={"first_gain":a,"second_gain":b,"joint_gain":both,"interaction":both-a-b,"first_without_second":both-b,"second_without_first":both-a,"control_range":controls}
		rows.append(row)
	return rows

static func _group_rank(rows:Array)->Dictionary:
	var groups:={}
	for d in rows:
		var key:=JSON.stringify([d.condition,d.renderer,d.render_size,d.output_size,d.fps_cap,d.minute,d.thermal])
		if not groups.has(key):groups[key]=[]
		groups[key].append(d)
	return groups

static func _rank_heading(d:Dictionary)->String:
	var minute=d.get("minute")
	var time_text:="Время не указано" if not _number(minute) else "%02d:%02d"%[int(minute)/60,int(minute)%60]
	return "<h3>"+_txt(time_text+" · "+str(d.renderer)+" · 3D "+str(d.render_size)+" · вывод "+str(d.output_size)+" · лимит "+str(d.fps_cap)+" FPS · терм. "+str(d.thermal))+"</h3><p>Условия: "+_txt(d.condition)+"</p>"

static func _txt(value:Variant)->String:
	return str(value).xml_escape(true)
static func _fmt(value:Variant)->String:
	return ("%.2f"%float(value)) if _number(value) else "н/д"
static func _row(cells:Array)->String:
	var a:=PackedStringArray()
	for c in cells:a.append("<td>"+_txt(c)+"</td>")
	return "<tr>"+("".join(a))+"</tr>"
static func _table(labels:Array)->String:
	var s:="<div class='scroll'><table><thead><tr>"
	for label in labels:s+="<th>"+_txt(label)+"</th>"
	return s+"</tr></thead><tbody>"
const END = "</tbody></table></div>"

static func render_html(data:Dictionary)->String:
	var runs:Array=data.get("runs",[])
	var analysis:=analyze(runs)
	var h:=PackedStringArray()
	h.append("<!doctype html><html lang='ru'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>CityChronicle: диагностика графики</title><style>body{font:16px system-ui;background:#f6f8fa;color:#162735;max-width:1120px;margin:auto;padding:1em}h1,h2{color:#183f50}table{border-collapse:collapse;background:white}th,td{padding:.4em .6em;border:1px solid #cad5da;text-align:left}th{background:#e5eef2}.scroll{overflow:auto;margin:1em 0}pre{white-space:pre-wrap;overflow-wrap:anywhere}details{margin:.6em 0}</style><h1>CityChronicle: диагностика графики</h1>")
	h.append("<p>Это контролируемый тест отрисовки основной сцены, не показатель FPS всей игры. Только замеры на физическом POCO F6 относятся к этому устройству. Стенд, программный GPU и эмулятор не заменяют аппаратный тест.</p><h2>Условия запуска</h2><pre>"+_txt(JSON.stringify(data.get("metadata",{}),"  "))+"</pre>")
	h.append("<h2>Что именно проверялось</h2><p>A всегда означает исходный Extreme; после B проверяется восстановленный A. Все варианты, кроме night_receiver_candidate, специально отключают или меняют измеряемый элемент. Их выигрыш оценивает чувствительность этой сцены, это <b>не оптимизации и не кандидаты на публикацию</b>. Единственный вариант без намеренного изменения изображения: разбиение поверхности-получателя ночного света. Комбинированного кандидата нет.</p><p>В каждом измерении неизменны снимок мира, жители, маршрут, MSAA 4×, 100% разрешения и 60 FPS. На устройстве обязательны фактические 2712×1220 и Mobile Vulkan. Δ = среднее двух контролей минус B, для GPU используются медианы. Положительное значение означает уменьшение затрат. По отдельным дельтам нельзя предсказывать итоговый FPS; неизвестный нагрев, дрейф и неполные серии ограничивают вывод.</p>")

	if analysis.ranking.is_empty():h.append("<p><b>Данных для подтверждённого ранжирования пока недостаточно.</b> Оценки отдельных пар — ниже.</p>")
	else:
		var wall_groups:=_group_rank(analysis.ranking)
		for key in wall_groups:
			var rows:Array=wall_groups[key]
			h.append(_rank_heading(rows[0]))
			h.append(_table(["Фактор","Повторы","Кадр: Δ мс","Диапазон Δ","GPU: Δ мс","Оговорка"]))
			for d in rows:h.append(_row([d.factor,d.reps,_fmt(d.frame_gain_ms),_fmt(d.min_gain_ms)+" … "+_fmt(d.max_gain_ms),_fmt(d.gpu_gain_ms),("смешанный знак" if d.mixed else ("эффект в пределах медианной разницы контролей" if absf(d.frame_gain_ms)<=d.median_control_difference_ms else "согласованный знак"))]))
			h.append(END)
	h.append("<h2>Отдельный ранг по времени GPU</h2><p>При упоре в ограничитель кадров выигрыш GPU может не проявиться в FPS. Ранг использует только сравнения с доступным стабильным GPU-таймером во всех принятых повторах. Нагрузки подсистем взаимодействуют: это контрасты, не сумма вкладов.</p>")
	if analysis.gpu_ranking.is_empty():h.append("<p>Сопоставимых повторов с GPU-замерами недостаточно.</p>")
	else:
		var gpu_groups:=_group_rank(analysis.gpu_ranking)
		for key in gpu_groups:
			var rows:Array=gpu_groups[key]
			h.append(_rank_heading(rows[0]))
			h.append(_table(["Фактор","Повторы","GPU: Δ мс","Кадр: Δ мс"]))
			for d in rows:h.append(_row([d.factor,d.reps,_fmt(d.gpu_gain_ms),_fmt(d.frame_gain_ms)]))
			h.append(END)
	if not analysis.scale_comparisons.is_empty():
		h.append("<h2>Отдельный контроль масштаба 3D</h2><p>Меняется только внутреннее разрешение; поверхность экрана неизменна. Эффект масштаба не входит в ранги подсистем. Это эксперимент, а не предложение снизить качество в игре.</p>")
		h.append(_table(["Условия","Размер A → B","Терм. класс","Повторы","Δ кадра, мс","Δ GPU, мс"]))
		for d in analysis.scale_comparisons:h.append(_row([d.condition,str(d.baseline_size)+" → "+str(d.render_size),d.thermal,d.reps,_fmt(d.frame_gain_ms),_fmt(d.gpu_gain_ms)]))
		h.append(END)
	h.append("<h2>Предварительные результаты: только измерения, не приёмка</h2>")
	if analysis.preliminary.is_empty():h.append("<p>Нет троек с достаточным числом сопоставимых повторов.</p>")
	else:
		h.append(_table(["Время, мин","Фактор","Повторы","Δ кадра мс","Δ GPU мс","Диапазон кадра","Ограничение"]))
		for d in analysis.preliminary:
			h.append(_row([d.minute,d.factor,d.reps,_fmt(d.frame_gain_ms),_fmt(d.gpu_gain_ms),_fmt(d.min_gain_ms)+" … "+_fmt(d.max_gain_ms),("температура недоступна; " if d.heat_unknown else "")+("изображение требует проверки" if d.quality_needs_review else "")]))
		h.append(END)
	h.append("<h2>Одинаковые сцены: контроль качества</h2><p>Снимки сняты отдельно от замера после сброса камеры, клипов, LOD и дождя. exact: A, B и восстановленная A попиксельно совпали в полном RGB8. unstable_controls: даже A/A различаются, вывод о качестве не доказан. review_difference: B отличается от стабильной A, нужна проверка владельца. unavailable: сравнить нельзя. Эти кадры не доказывают эквивалентность всего города. Полные исходные A/B без сжатия доступны в APK после завершения: «Сравнить кадры A/B без сжатия», масштаб 1:1. Миниатюры JPEG в HTML предназначены для ориентира. Размер нативного захвата может соответствовать внутреннему 3D-буферу, а не размеру выходной текстуры; фактические размеры всех трёх кадров отмечены ниже. Для сравнения требуются три одинаковых нативных размера без масштабирования.</p>")
	var visuals:Dictionary=data.get("visuals",{})
	h.append("<p>Последовательность motion0–motion3 показывает четыре реальных кадра прохода камеры от центра к парку в A/B/A. Это не видеозапись и не измерение плавности по миниатюрам.</p>")
	var sequence:=[]
	for key in visuals:
		if visuals[key].has("sequence_frame"):sequence.append(key)
	sequence.sort()
	if sequence.size()==4:
		h.append("<details open><summary>Покадровое движение (A слева, B справа)</summary><label>Положение <input aria-label='Кадр последовательности' type='range' min='0' max='3' value='0' oninput='for(const x of document.querySelectorAll(&quot;.motionstep&quot;))x.hidden=x.dataset.index!==this.value'></label>")
		for ix in sequence.size():
			var shot:Dictionary=visuals[sequence[ix]]
			h.append("<div class='motionstep' data-index='"+str(ix)+"' "+("" if ix==0 else "hidden")+"><b>Кадр "+str(shot.sequence_frame)+" / "+str(int(shot.sequence_length)-1)+"</b><br>")
			for role in ["baseline","variant"]:
				var thumb:String=shot.get("frames",{}).get(role,"")
				if not thumb.is_empty():h.append("<img width='45%' alt='"+role+"' src='data:image/jpeg;base64,"+_txt(thumb)+"'>")
			h.append("</div>")
		h.append("</details>")
	for id in visuals:
		var visual:Dictionary=visuals[id]
		h.append("<details><summary>"+_txt(id)+" · "+_txt(visual.get("status"))+"</summary><p>Исходный кадр: "+_txt(visual.get("width"))+" × "+_txt(visual.get("height"))+"; метрики различия B/A: "+_txt(visual.get("candidate_metrics","—"))+"; контроль A/A: "+_txt(visual.get("control_metrics","—"))+"</p>")
		if visual.has("attempts"):h.append("<details><summary>Диагностика захвата и повторов</summary><pre>"+_txt(JSON.stringify(visual.attempts,"  "))+"</pre></details>")
		for role in ["baseline","variant","restored"]:
			var jpg:String=visual.get("frames",{}).get(role,"")
			if not jpg.is_empty():
				var full:String=data.get("full_screenshots",{}).get(str(id)+"/"+role,"")
				h.append("<figure><figcaption>"+_txt(role)+"</figcaption>")
				if not full.is_empty():h.append("<a download='CityChronicle-"+_txt(id)+"-"+role+".jpg' href='data:image/jpeg;base64,"+_txt(full)+"'>")
				h.append("<img style='max-width:100%' alt='"+role+"' src='data:image/jpeg;base64,"+_txt(jpg)+"'>")
				if not full.is_empty():h.append("</a><small>Нажмите для полноразмерного JPEG</small>")
				elif role!="restored":h.append("<small>Полноразмерный JPEG не встроен: бюджет пересылки; PNG в APK: "+_txt(visual.get("lossless_local",{}).get(role,"н/д"))+"</small>")
				h.append("</figure>")
		h.append("</details>")
	h.append("<h2>Взаимодействие факторов 2×2</h2><p>Для каждого повтора D1, D2, D12 — выигрыши от отключений по сравнению с соседними A. Взаимодействие I = D12 − D1 − D2. Отрицательное значение означает перекрытие, положительное — дополнительный совместный выигрыш. Стоимость первого при отключённом втором = D12 − D2, второго при отключённом первом = D12 − D1. Прямых GPU-таймеров отдельных каскадов нет. Смена числа каскадов, если выбрана, измеряет время целого кадра, а не конкретного каскада.</p>")
	h.append(_table(["Минута / повтор","Первый / второй","Метрика","D1","D2","D12","I, мс","1 без 2","2 без 1","Статус"]))
	for d in analysis.factorials:
		for m in ["gpu","wall"]:
			var t:Dictionary=d[m] if d[m] is Dictionary else {}
			h.append(_row([str(d.minute)+" / "+str(d.repetition+1),d.first+" / "+d.second,m,_fmt(t.get("first_gain")),_fmt(t.get("second_gain")),_fmt(t.get("joint_gain")),_fmt(t.get("interaction")),_fmt(t.get("first_without_second")),_fmt(t.get("second_without_first")),d.invalid_reason.get(m,"предварительно: нагрев неизвестен" if d.heat_unknown else "сопоставимый повтор")]))
	h.append(END)
	h.append("<h2>Конфигурации и инвентаризация</h2><p>affected — число изменённых целей, не число отрисовок. Реальные draw calls и примитивы указаны отдельно. Геометрические пересечения границ — оценки, а не список фрагментов GPU.</p>")
	var candidates:Dictionary=data.get("candidates",{});var shown:={}
	h.append(_table(["Пара","Статус","Вид","Цели","Подготовка мс","Включение мс","Возврат мс","Причина"]))
	for id in candidates:
		var c:Dictionary=candidates[id];var pre:Dictionary=c.get("prepare",{})
		h.append(_row([id,c.get("status"),c.get("kind"),pre.get("affected"),_fmt(float(c.prepare_usec)/1000.0) if c.has("prepare_usec") else "н/д",_fmt(float(c.enable_usec)/1000.0) if c.has("enable_usec") else "н/д",_fmt(float(c.restore_usec)/1000.0) if c.has("restore_usec") else "н/д",pre.get("reason",pre.get("guard_reason",""))]))
	h.append(END)
	for id in candidates:
		var c:Dictionary=candidates[id];var key:=str(c.minute)+"/"+str(c.factor)
		if shown.has(key):continue
		shown[key]=true
		h.append("<details><summary>"+_txt(key)+" · исходная инвентаризация</summary><pre>"+_txt(JSON.stringify(c.get("prepare",{}),"  "))+"</pre></details>")
	var shown_casters:=false;var shown_lights:=false
	for id in candidates:
		var r:Dictionary=candidates[id];var p:Dictionary=r.get("prepare",{})
		if not shown_casters and not p.get("group_inventory",{}).is_empty():
			shown_casters=true
			h.append("<h2>Кто отбрасывает дневные тени</h2><p>Инвентаризация при одной камере: цели вне кадра с возможной тенью — консервативная геометрическая оценка, не доказательство вызова GPU. LOD0 здесь не учитывает отсечение и фактический LOD. Для измеренного изменения теневых примитивов и draws смотрите конкретную пару ниже.</p>")
			h.append(_table(["Группа","Геометрия","Кастеры-узлы","Экземпляры кастеров","Исходные треуг. LOD0","Кастеры с неизвестной топологией","Вне кадра: тень возможна","Границы неизвестны"]))
			for category in p.group_inventory:
				var g:Dictionary=p.group_inventory[category];var bounds:Dictionary=g.get("bound_counts",{})
				h.append(_row([category,g.get("geometry_nodes"),g.get("caster_nodes"),g.get("caster_part_instances"),g.get("known_lod0_caster_triangles"),g.get("caster_nodes_topology_unknown"),bounds.get("off_camera_possible",0),bounds.get("unknown",0)]))
			h.append(END)
		if not shown_lights and not p.get("receiver_inventory",{}).is_empty():
			shown_lights=true
			h.append("<h2>Кому может попадать ночной свет</h2><p>Это консервативное пересечение сферы с границами объекта и фильтр слоёв, не фактические фрагменты или стоимость материала. Оригинальные восемь источников, излучающие поверхности и все материалы сохранены в A и в единственном визуальном кандидате.</p>")
			h.append(_table(["Источник","Группа","Дальность м","Энергия","Затухание","Тень"]))
			for light in p.get("lights",[]):h.append(_row([light.path,light.group,_fmt(light.range_m),_fmt(light.energy),_fmt(light.attenuation),light.casts_shadows]))
			h.append(END)
			h.append(_table(["Категория получателя","Узлы в дереве","Пары по слоям","Пары в границах","Пар вне границ","Обе группы","Куб пересёк, сфера нет"]))
			var classes:Dictionary=p.receiver_inventory.get("by_owner_class",{})
			for cat in classes:
				var c:Dictionary=classes[cat]
				h.append(_row([cat,c.get("visible_tree_mesh_instances",0),c.get("mask_eligible_pairs",0),c.get("bound_hit_pairs",0),c.get("outside_reported_bounds_pairs",0),c.get("both_groups_receivers",0),c.get("cube_hits_but_sphere_misses",0)]))
			h.append(END)
	h.append("<h2>Парные сравнения</h2><p>Для ранга нужны не менее трёх независимых повторов с теми же условиями, положительным числом целей и сопоставимым термальным классом ниже 3. Дрейф контроля свыше 10%, разные размеры, ошибки и отсутствие цели исключают сравнение. Недоступный термальный статус допускает только предварительную оценку.</p>")
	h.append(_table(["Пара","Статус/причина","Δ кадра, мс","Δ GPU, мс","Оговорки GPU","Δ draw calls","Δ примитивов","Δ теневых draw calls","Δ теневых примитивов"]))
	for d in analysis.pairs:h.append(_row([d.pair_id,d.reason if not d.reason.is_empty() else ("предварительно: нагрев неизвестен" if d.heat_unknown else "сопоставимая пара"),_fmt(d.get("frame_gain_ms")),_fmt(d.get("gpu_gain_ms")),d.get("gpu_note",""),_fmt(d.get("counter_deltas",{}).get("draws")),_fmt(d.get("counter_deltas",{}).get("primitives")),_fmt(d.get("counter_deltas",{}).get("shadow_draws")),_fmt(d.get("counter_deltas",{}).get("shadow_primitives"))]))
	h.append(END)
	h.append("<h2>Все прогоны в порядке выполнения</h2><p>FPS = число кадров / время. 1% Low = 1000 / среднее время самых медленных ⌈1%⌉ кадров (при N ≥ 100). P95/P99 — порядковые квантили времени кадра. Накладные расходы, VSync и ожидания входят в межкадровое время. Недоступные таймеры — н/д, не ноль. CPU Render измеряет рендер на CPU, а Process — работу одного раздела движка; ни одно не равно полному времени CPU-кадра без трассировки. Остальные счётчики — медианы доступных наблюдений конкретного прогона.</p>")
	h.append(_table(["№","Случай","Роль","Повтор","Цели","Рендерер","Размер 3D","Кадры","FPS","1% Low","P95 мс","P99 мс","Макс. мс","Кадры >33,3 / >50 / >100 / >250 мс","CPU render мс","Process мс","GPU render мс","Draw calls","Примитивы","Теневые прим.","Объекты","PSS МиБ","RSS МиБ","Терм. начало/конец","Валиден"]))
	for r in runs:
		var s:=summarize(r)
		h.append(_row([r.get("order","?"),r.get("case","?"),r.get("role","?"),r.get("repetition","?"),r.get("affected","н/д"),r.get("renderer","н/д"),r.get("render_size","н/д"),s.frames,_fmt(s.fps),_fmt(s.low1),_fmt(s.p95),_fmt(s.p99),_fmt(s.max),str([s.over_33,s.over_50,s.over_100,s.over_250]),_fmt(s.cpu_render_ms),_fmt(s.cpu_process_ms),_fmt(s.gpu_render_ms),_fmt(s.draws),_fmt(s.primitives),_fmt(s.shadow_primitives),_fmt(s.objects),_fmt(s.pss_mib),_fmt(s.rss_mib),_fmt(r.get("thermal_start"))+" / "+_fmt(r.get("thermal_end")),"да" if r.get("valid",false) else "нет"]))
	h.append(END)
	h.append("<h2>Контроль размеров, памяти и доступности счётчиков</h2><p>Выходной размер поверхности и внутреннее разрешение 3D не взаимозаменяемы. Пики памяти — максимумы доступных сэмплов данного прогона, не непрерывный аппаратный пик. Покрытие — число валидных измерений, а не гарантия их синхронности с конкретным кадром. Пропуски GPU не заполняются.</p>")
	h.append(_table(["№","Случай","Поверхность, px","Внутренний 3D, px","Источник размеров 3D","N кадров","CPU/GPU: N","Draw/прим./тени: N","PSS: N/пик МиБ","RSS: N/пик МиБ","GPU память, МиБ","Видимые draws/прим.","Draws теней","Причина пропуска"]))
	for r in runs:
		var s:=summarize(r)
		h.append(_row([r.get("order","?"),r.get("case","?"),r.get("output_size","н/д"),r.get("render_size","н/д"),r.get("render_size_source","н/д"),s.frames,"%d / %d"%[s.coverage.cpu_render_ms,s.coverage.gpu_render_ms],"%d / %d / %d"%[s.coverage.draws,s.coverage.primitives,s.coverage.shadow_primitives],str(s.coverage.pss_mib)+" / "+_fmt(s.peak_pss_mib),str(s.coverage.rss_mib)+" / "+_fmt(s.peak_rss_mib),_fmt(s.gpu_memory_mib),_fmt(s.visible_draws)+" / "+_fmt(s.visible_primitives),_fmt(s.shadow_draws),r.get("reason","")]))
	h.append(END)
	h.append("<p>Полные исходные прогоны и контекст находятся в отдельном невыполняемом блоке graphics-diagnostic-data. Кодировка: UTF-8 JSON → GZIP → Base64, без удаления или усечения замеров. Для извлечения прочитайте текст этого блока, уберите внешние теги, декодируйте Base64 и распакуйте GZIP. Таблицы выше доступны без распаковки и сети. Длинные кадры не исключаются. GPU/CPU viewport-таймеры могут приходить с задержкой.</p>")
	var archive:=data.duplicate(false)
	archive.erase("full_screenshots") # full-size JPEGs are separate HTML data URIs; measurement data is lossless
	var raw:=JSON.stringify(archive,"",true,true).to_utf8_buffer()
	var compressed:=raw.compress(FileAccess.COMPRESSION_GZIP)
	if not compressed.is_empty():
		h.append("<script id='graphics-diagnostic-data' type='application/octet-stream' data-encoding='gzip+base64'>"+Marshalls.raw_to_base64(compressed)+"</script></html>")
	else:
		# Defensive fallback. An inert script type alone does not prevent </script> breakout.
		h.append("<p>Резервная кодировка: непосредственно JSON (без GZIP).</p>")
		h.append("<script id='graphics-diagnostic-data' type='application/json' data-encoding='identity'>"+raw.get_string_from_utf8().replace("&","\\u0026").replace("<","\\u003c").replace(">","\\u003e")+"</script></html>")
	return "\n".join(h)

static func write_report(data:Dictionary)->Dictionary:
	# Separate diagnostic package owns its user:// root. MediaStore always inserts a new row.
	var root:String=Storage.ROOT
	var failure:={"ok":false,"path":"","public_path":"","error":""}
	var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	if err!=OK:failure.error=error_string(err);return failure
	var stamp:=Time.get_datetime_string_from_system(true).replace(":","-")
	var name:="CityChronicle-LightShadowLab-%s-%d"%[stamp,Time.get_ticks_usec()]
	var path:=root.path_join(name+".html")
	var n:=0
	while FileAccess.file_exists(path) or FileAccess.file_exists(path+".tmp"):
		n+=1;path=root.path_join(name+"-%d.html"%n)
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f==null:failure.error=error_string(FileAccess.get_open_error());return failure
	var html:=render_html(data);var bytes:=html.to_utf8_buffer()
	if bytes.size()>5*1024*1024 and not data.get("full_screenshots",{}).is_empty():
		var compact:=data.duplicate(false)
		compact.full_screenshots={}
		html=render_html(compact)
		bytes=html.to_utf8_buffer() # never drop a timing, gate, or comparable thumbnail
	f.store_buffer(bytes);f.flush()
	var wrote:bool=f.get_error()==OK and f.get_length()==bytes.size()
	f.close()
	if not wrote:failure.error="Неполная запись HTML";return failure
	err=DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))
	if err!=OK:failure.error=error_string(err);return failure
	var result:={"ok":true,"path":ProjectSettings.globalize_path(path),"public_path":"","public_uri":"","error":"","size_bytes":bytes.size(),"mobile_attachment_fits":bytes.size()<=5*1024*1024}
	if OS.get_name()=="Android":
		var pub:=Storage.save(path)
		if pub.ok:result.public_path=str(pub.location).path_join(str(pub.name));result.public_uri=pub.uri
		else:result.error=str(pub.message)
	return result
