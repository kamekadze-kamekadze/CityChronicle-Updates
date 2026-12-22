#!/usr/bin/env python3
"""Build a factual, offline Markdown+HTML release report. Missing data stays missing."""
import argparse, json, math, html, base64, statistics, pathlib, re
P=pathlib.Path
p=argparse.ArgumentParser();p.add_argument('--evidence',type=P,required=True);p.add_argument('--out',type=P,required=True);p.add_argument('--release',default='Публичный релиз не подтверждён.');p.add_argument('--note',action='append',default=[]);p.add_argument('--test',action='append',default=[]);p.add_argument('--save',type=P);args=p.parse_args()
e=args.evidence;args.out.mkdir(parents=True,exist_ok=True)
owner=json.loads((e/'owner-0484.json').read_text()); series=owner['series']
def esc(v): return html.escape(str(v))
def fmt(v): return 'н/д' if v is None else (f'{v:,.2f}'.replace(',',' ') if isinstance(v,(int,float)) else str(v))
def tab(headers,rows):
 return ('| '+' | '.join(headers)+' |\n| '+' | '.join(['---']*len(headers))+' |\n'+''.join('| '+' | '.join(fmt(x) for x in row)+' |\n' for row in rows))
def head(title,body): return '## '+title+'\n\n'+body+'\n'
md=[]; cards=[]
def prose(body):
 lines=body.splitlines(); out=[]; i=0
 while i<len(lines):
  line=lines[i]
  if line.startswith('| ') and i+1<len(lines) and lines[i+1].startswith('| ---'):
   cells=lambda q:[c.strip() for c in q.strip().strip('|').split('|')]
   out.append('<div class="scroll"><table><thead><tr>'+''.join('<th>'+esc(c)+'</th>' for c in cells(line))+'</tr></thead><tbody>')
   i+=2
   while i<len(lines) and lines[i].startswith('| '):
    out.append('<tr>'+''.join('<td>'+esc(c)+'</td>' for c in cells(lines[i]))+'</tr>');i+=1
   out.append('</tbody></table></div>');continue
  if line.strip(): out.append('<p>'+esc(line)+'</p>')
  i+=1
 return ''.join(out)
def section(title,body):
 md.append(head(title,body));cards.append('<section><h2>'+esc(title)+'</h2>'+prose(body)+'</section>')
def graph(title,unit,groups):
 valid=[(name,[(float(x),float(y)) for x,y in pts if x is not None and y is not None and math.isfinite(float(y))]) for name,pts in groups]
 valid=[(n,s) for n,s in valid if s]
 if not valid: section(title,'Измерения отсутствуют, график не строится.');return
 x0=min(x for _,g in valid for x,y in g);x1=max(x for _,g in valid for x,y in g);y1=max(0.001,max(y for _,g in valid for x,y in g))*1.08
 tx=lambda x:55+665*(x-x0)/max(.001,x1-x0);ty=lambda y:209-175*y/y1
 parts=['<svg viewBox="0 0 770 245" role="img" aria-label="'+esc(title)+'">']
 for i in range(5):
  y=209-i*175/4
  parts.append(f'<path d="M55 {y} H720" stroke="#32445e"/><text x="4" y="{y+4}" fill="#b3c3d6" font-size="12">{y1*i/4:.1f}</text>')
 colors=['#69d4b4','#7baaff','#f7bf76','#ef8294']
 for i,(name,points) in enumerate(valid):
  color=colors[i%4]; line=' '.join(f'{tx(x):.2f},{ty(y):.2f}' for x,y in points)
  parts.append(f'<polyline points="{line}" fill="none" stroke="{color}" stroke-width="2"/>')
  if len(points)<12:
   parts.extend(f'<circle cx="{tx(x):.2f}" cy="{ty(y):.2f}" r="3" fill="{color}"/>' for x,y in points)
  parts.append(f'<text fill="{color}" x="{55+i*175}" y="234" font-size="12">{esc(name)}</text>')
 parts.append('</svg>');notes=f'{unit}; x: {x0:.2f}–{x1:.2f}. '+', '.join(n+' ('+str(len(g))+' точек)' for n,g in valid)
 cards.append('<section><h2>'+esc(title)+'</h2>'+''.join(parts)+'<small>'+esc(notes)+'</small></section>')
 md.append(head(title,notes))
def stats(data):
 d=sorted(data);n=len(d)
 if not n:return {}
 kth=lambda a:d[max(0,math.ceil(a*n)-1)]
 return {'n':n,'mean_fps':1000*n/sum(d),'p95':kth(.95) if n>=20 else None,'p99':kth(.99) if n>=100 else None,'low_1':1000*math.ceil(n*.01)/sum(d[-math.ceil(n*.01):]) if n>=100 else None,'max_ms':max(d),'long':sum(x>25 for x in d)}
section('Что нового','Диагностическая версия для устранения рывков. Цели — неизменное качество изображения, 176 постоянных жителей, сохранение мира и уменьшение блокирующих операций. Установить поверх предыдущей версии; не удалять игру. Отчёт не утверждает устранение рывков на телефоне без физического тестирования.')
section('Статус поставки',args.release)
street=next(x for x in owner['locations'] if x['location']=='Улицы' and x['phase']=='play')
section('Android: фактическая отправная точка 0.4.8.4',f"Устройство 24069PC21G, Adreno 735. Mobile Vulkan / Ультра / 60 FPS, VSync 1, 1440×648 при дисплее 120 Гц. Сеанс 9,34 с; {owner['summary']['samples']} кадров, {owner['event_count']} событий; в JSON только {len(owner['events'])} завершённых, ещё {owner['pending_event_windows']} окон. Короткий смешанный сеанс не равен устойчивой игре.\n\n"+tab(['Контекст','Кадры','средний FPS','1% Low','P95 мс','P99 мс','Макс. мс'],[[r['location']+'/'+r['phase'],r['samples'],r['mean_fps'],r['low_1'],r['p95'],r['p99'],r['max_frame_ms']] for r in owner['locations'] if r.get('samples',0)]))
section('Подтверждённые наблюдения и гипотезы','На улице время автосохранения 136,072 мс (вложенное сохранение 136,053 мс), проблемный кадр 144,477 мс, TIME_PROCESS 144,356 мс. На площади сохранение 185,032 мс; загрузка ресурсов 553,450 мс, инициализация визуализации NPC 203,323 мс. Это сильное свидетельство блокировки основного потока, а не доказательство причины каждого фриза. Вложенные операции не суммируются. Рост PSS с 521,3 до 710,8 МиБ за короткое время не доказывает утечку. GPU 9–15 мс в большинстве уличных замеров, отдельный 20,625 мс; CPU/GPU/TIME_PROCESS не независимые слагаемые. Компиляция шейдеров и термальный троттлинг остаются гипотезами.')
for k,t,u,f in [('fps','FPS во времени (исходный Android)','FPS',1),('frame_ms','Frame Time во времени (пики интервала, исходный Android)','мс',1),('render_cpu_ms','CPU Render Time (исходный Android)','мс',1),('render_gpu_ms','GPU Render Time (исходный Android)','мс',1),('pss_bytes','PSS процесса (исходный Android)','МиБ',1048576),('gpu_bytes','Учёт памяти GPU (исходный Android)','МиБ',1048576),('npc_active','NPC Active (исходный Android)','шт.',1)]:
 graph(t,u,[('0.4.8.4',[(r.get('t'),r[k]/f if r.get(k) is not None else None) for r in series])])
for k,title in [('npc_ai','Нагрузка AI NPC'),('npc_visual','Нагрузка визуализации NPC'),('transport','Нагрузка транспорта')]:
 graph(title+' (исходный Android, накопленная в интервале)','мс, не один кадр',[('0.4.8.4',[(r.get('t'),v/1000 if (v:=r.get('scope_us',{}).get(k)) is not None else None) for r in series])])
if all(s.get('thermal_status') is None for s in series): section('Термальный статус','В исходном JSON Android отсутствует. Сравнение температур или троттлинга невозможно.')
runs={}
for version,side in [('0.4.8.4','baseline'),('0.4.8.5','candidate')]:
 f=e/f'{side}-render'/'result.json'
 if f.exists():runs[version]=json.loads(f.read_text())
if runs:
 section('Сопоставимый программный стенд', 'Linux, Godot 4.7.2, Compatibility/llvmpipe, один сценарий с новым тестовым миром. Программный рендер не является физическим Android; короткая серия, фаза play включает первый кадр после открытия мира и возможный холодный shader stall, поэтому не подтверждает цели 59–60 FPS.')
 graph('Frame Time на программном стенде','мс',[(v,[(r['t'],r['ms']) for r in d['samples'] if r['phase']=='play']) for v,d in runs.items()])
 graph('FPS на программном стенде (эквивалент кадрового интервала)','FPS',[(v,[(r['t'],1000/r['ms']) for r in d['samples'] if r['phase']=='play' and r['ms']>0]) for v,d in runs.items()])
 a=[(v,stats([r['ms'] for r in d['samples'] if r['phase']=='play'])) for v,d in runs.items()]
 section('Сводка стенда',tab(['Версия','Кадры','FPS','1% Low','P95','P99','Макс., мс','>25 мс'],[[v,s.get('n'),s.get('mean_fps'),s.get('low_1'),s.get('p95'),s.get('p99'),s.get('max_ms'),s.get('long')] for v,s in a]))
 for key,title in [('low_1','1% Low'),('p95','P95'),('p99','P99'),('long','Длинные кадры >25 мс')]:
  graph(title+' (программный стенд)','FPS' if key=='low_1' else 'кадры' if key=='long' else 'мс',[(v,[(i,s.get(key))]) for i,(v,s) in enumerate(a)])
 for key,label in [('menu_ms','Загрузка меню'),('world_ms','Открытие мира')]:
  graph(label+' (программный стенд)','мс',[(v,[(i,d.get(key))]) for i,(v,d) in enumerate(runs.items())])
 for v,d in runs.items():
  pts=d.get('monitor',{}).get('series',[])
  for k,title,unit,div in [('render_cpu_ms','CPU Render Time','мс',1),('render_gpu_ms','GPU Render Time','мс',1),('gpu_bytes','Учёт GPU','МиБ',1048576)]:
   graph(v+' · '+title+' (программный стенд)',unit,[(v,[(r.get('t'),r[k]/div if r.get(k) is not None else None) for r in pts])])
  section(v+' — измеренная нагрузка наблюдателя',f"{fmt(d.get('monitor',{}).get('observer_mean_us'))} мкс среднее собственное измерение наблюдателя. Не включает всю цену работы рендера, фоновой записи и драйвера.")
 graph('Нагрузка наблюдателя (программный стенд)','мкс/кадр',[(v,[(i,d.get('monitor',{}).get('observer_mean_us'))]) for i,(v,d) in enumerate(runs.items())])
else:section('Сравнительный стенд','Сопоставимых завершённых запусков нет, графики сравнения не строятся.')
if args.save and args.save.exists():
 save=json.loads(args.save.read_text())
 section('Замер сохранений',save['platform']+'\n'+tab(['Версия','Запросов','P50 мс блокировки','P95 мс','Макс. мс','Размер, байт'],[[key,len(save[key]['samples']),save[key]['p50_us']/1000,save[key]['p95_us']/1000,save[key]['max_us']/1000,save[key]['bytes']] for key in ['baseline','candidate']])+'\nФоновая работа кандидата P95: '+fmt(save['candidate'].get('worker_p95_us',0)/1000)+' мс. Синхронные подтверждённые операции сохраняют прежний контракт.')
 graph('Блокировка главного потока при сохранении (ранжированные замеры)','мс',[(key,[(i,v/1000) for i,v in enumerate(save[key]['samples'])]) for key in ['baseline','candidate']])
 graph('Полная длительность сохранения: прежняя синхронная / фоновый работник (ранжировано)','мс',[('0.4.8.4 sync',[(i,v/1000) for i,v in enumerate(save['baseline']['samples'])]),('0.4.8.5 worker',[(i,v/1000) for i,v in enumerate(save['candidate']['worker_samples'])])])
 section('Последний фоновый снимок (микросекунды)',json.dumps(save['candidate']['last'],ensure_ascii=False,indent=2))
logs=e/'load485'
if logs.exists():
 startups=[]
 for v,stem in [('0.4.8.4','base'),('0.4.8.5','candidate')]:
  for f in sorted(logs.glob(stem+'-[1-3].log')):
   m=re.search(r"STARTUP_RESULT (.+)",f.read_text())
   if m:
    d=json.loads(m.group(1));startups.append((v,d))
 if startups:
  section('Отдельный запуск: headless Godot 4.7.2',tab(['Версия','кадры','макс. интервал, мс','полное открытие, мс'],[[v,d.get('frames'),d.get('max_interval_ms'),d.get('startup_ms')] for v,d in startups])+'\nНет GPU-измерения; полное время может расти при уменьшении блокирующего интервала.')
  graph('Максимальный интервал при запуске headless','мс',[(v,[(i,d['max_interval_ms']) for i,(w,d) in enumerate(startups) if w==v]) for v in ['0.4.8.4','0.4.8.5']])
section('Изменения и архитектура','\n'.join('- '+n for n in args.note) if args.note else 'Логи уточняются.')
section('Проверки','\n'.join('- '+n for n in args.test))
for side in ['baseline','candidate']:
 for name in ['menu','street']:
  f=e/f'{side}-render'/f'{name}.png'
  if f.exists():
   cards.append('<section><h2>'+esc(side+' · '+name+' · Godot software')+'</h2><img alt="Фактический игровой кадр" src="data:image/png;base64,'+base64.b64encode(f.read_bytes()).decode()+'"></section>')
   md.append(head(side+' · '+name,'Фактический игровой кадр встроен в автономный HTML.'))
section('Чек-лист владельца','1 — работает, 0 — ошибка, 2 — не проверял.\n'+'\n'.join(f'{i+1}. {x}' for i,x in enumerate(['Внутриигровое обновление','Запуск','Старое сохранение','Плавность меню','Вход в мир','Ходьба/бег','Переходы','Вход в квартиру','Выход из квартиры','Автосохранение без зависания','Прогресс после перезапуска','NPC','Транспорт','Компактный FPS','Расширенная диагностика','JSON','HTML','ZIP','Графика','15 минут игры','Нагрев']))+'\nПришли отчёты с одного и того же маршрута и настройками. Сначала 5 минут, затем 15 минут.')
(args.out/'CityChronicle-0.4.8.5-report.md').write_text('# CityChronicle 0.4.8.5 — Global Performance Optimization PRO\n\n'+'\n'.join(md))
(args.out/'CityChronicle-0.4.8.5-report.html').write_text('<!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>CityChronicle 0.4.8.5</title><style>body{background:#0a1424;color:#edf5fc;font:16px system-ui;margin:auto;max-width:1050px;padding:16px}section{background:#142238;margin:16px 0;padding:16px;border-radius:12px;overflow:auto}h2{color:#8fe3ca;font-size:21px}.scroll{overflow-x:auto}table{border-collapse:collapse;width:100%;white-space:nowrap}th,td{padding:8px;text-align:left;border-bottom:1px solid #32445e}p{line-height:1.5;overflow-wrap:anywhere}th{color:#8fe3ca}svg,img{width:100%;height:auto}small{color:#afc3d5}</style><h1>CityChronicle 0.4.8.5</h1><p>Global Performance Optimization PRO · автономный отчёт</p>'+''.join(cards)+'</html>')
