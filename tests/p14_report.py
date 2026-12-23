#!/usr/bin/env python3
"""Render measured P1.4 CPU evidence only. Re-check raw paired witnesses before writing."""
import gzip,json,statistics as st,sys
from pathlib import Path
from p14_capacity_bench import summarize
def ms(n):return f'{n:,.2f}'.replace(',',' ')
def signed(n):return f'{n:+.1f}%'
def valpair(a,b):return f'{ms(a)} → {ms(b)}'
def run(path):
    result=summarize(path)
    meta=json.loads((path/'run.json').read_text())
    lines=['# P1.4: headless Host, контроль / кандидат','',
       f'База P1.3: `{meta["base"]}`; Godot `{meta["engine"]}`, `{meta["platform"]}`. SHA-256 исходного состояния: `{meta["fixture"]}`. Хеши обоих наборов исходников и порядок запусков в `run.json`.','',
       'A = P1.3; B = P1.4. Учтена полная синхронная длительность одного `Host.living_city_step` за 5 игровых минут. Никаких значений FPS, GPU, Android, количества одновременно видимых NPC или изменения лимита игры этот стенд не измеряет. Только 176 жителей входят в штатный город; 200 — предел валидатора, более высокие значения — синтетические записи из production-функции profile().','',
       '## Чистый Host, без инструментирования','',
       '| NPC | шагов на вариант | медиана A → B, мс | Δ | среднее A → B, мс | Δ | P95 A → B, мс | P99 A → B, мс | максимум A → B, мс |',
       '|---:|---:|---|---:|---|---:|---|---|---|']
    for n,g in result.items():
        a,b,d=[g['clean'][k] for k in ('A','B','B_vs_A_pct')]
        pair=lambda k:valpair(a[k],b[k])
        lines.append(f"| {n} | {a['n']} | {pair('median_ms')} | {signed(d['median_ms'])} | {pair('mean_ms')} | {signed(d['mean_ms'])} | {pair('p95_ms')} | {pair('p99_ms')} | {pair('max_ms')} |")
    lines+=['','Медианы отдельных пар (A/B, в одинаковом порядке seed); они показывают изменчивость облачной машины. P95/P99 — ближайший ранг (ceil), не доверительный интервал. Для 144–192 наблюдений P99 — лишь второе по величине значение. Не считать доказанной универсальную границу хвоста по этим выборкам.','',
        '| NPC | медианы пар A → B, мс |','|---:|---|']
    for n,g in result.items():
        r=g['clean'];lines.append(f"| {n} | "+'; '.join(valpair(a,b) for a,b in zip(r['A']['repetition_medians_ms'],r['B']['repetition_medians_ms']))+" |")
    lines+=['','## Профилированная CPU-стоимость','',
       'Отдельные пары тех же первых минут. Exclusive = время без вложенных измеряемых функций; free_count, вызываемый из vacancies, считается только один раз. Доступность = free_count + vacancies; бронирование = reserve, включая построение книги и последующие +/−. Остаток построения книги включает социальные пары и собственную работу цикла, поэтому показан отдельно, а не целиком приписан бронированию. Области не складываем с inclusive значениями. Накладные расходы оболочек влияют на эти данные: чистые измерения являются критерием скорости всего шага.','',
       '| NPC | шагов на вариант | free_count A → B | vacancies A → B | reserve A → B | сумма A → B, мс | Δ суммы | остаток построения A → B | весь проф. шаг A → B | overhead A/B vs чистый в те же минуты |',
       '|---:|---:|---|---|---|---|---:|---|---|---|']
    for n,g in result.items():
        a,b,d=[g['profile'][k] for k in ('A','B','B_vs_A_pct')]
        pair=lambda k:valpair(a[k],b[k])
        methods=[valpair(a['scopes'][k]['exclusive_ms'],b['scopes'][k]['exclusive_ms']) for k in ('free_count','vacancies','reserve')]
        lines.append(f"| {n} | {a['steps']} | "+' | '.join(methods)+f" | {pair('availability_plus_booking_ms')} | {signed(d['availability_plus_booking_ms'])} | {pair('construction_remainder_ms')} | {pair('mean_ms')} | {signed(a['matched_probe_effect_pct'])} / {signed(b['matched_probe_effect_pct'])} |")
    lines+=['','## Переборы и перестроения','',
       'Отдельная диагностическая копия с точными счётчиками (среднее число вызовов/итераций за шаг). Её время не используется. Полный обход записей здесь означает проход всех ключей **одной локации**, а не всех жителей. Группы проверок фиксированной длины показаны отдельно. Переборы населения в этой таблице относятся только к построению книги вместе с социальной парой и к циклу advance, не ко всем подсистемам Host.','',
       '| NPC | полные обходы таблиц мест A → B | посещённых ключей A → B | ограниченные пробы B: проходы / позиции | проверки позиций при перечислении A → B | вызовы reserve A → B | построения книги A → B | полные проходы жителей: построение / advance A → B |',
       '|---:|---|---|---|---|---|---|---|']
    for n,g in result.items():
        a,b=[g['census'][v]['mean_counts_per_step'] for v in 'AB']
        pair=lambda k:valpair(a.get(k,0),b.get(k,0))
        lines.append(f"| {n} | {pair('entry_full_scans')} | {pair('entry_visits')} | {ms(b.get('bounded_probes',0))} / {ms(b.get('bounded_slot_visits',0))} | {pair('slot_iterations')} | {pair('reserve_calls')} | {pair('book_rebuilds')} | {a['initial_population_scans']:.0f}/{a['advance_population_scans']:.0f} → {b['initial_population_scans']:.0f}/{b['advance_population_scans']:.0f} |")
    if any('canonical_group_reads' in g['census']['B']['mean_counts_per_step'] for g in result.values()):
        lines+=['','Дополнительно: прямые чтения размера соответствующей группы B и аллокации её контейнеров. Это не пропущенные переборы: неклассический диапазон и generic-словарь имеют проверяемый резервный путь.','',
                '| NPC | прямые чтения/шаг | неклассические обходы групп/шаг | создано групп/шаг | создано площадок/шаг |','|---:|---:|---:|---:|---:|']
        for n,g in result.items():
            counts=g['census']['B']['mean_counts_per_step']
            lines.append(f"| {n} | "+' | '.join(ms(counts.get(k,0)) for k in ('canonical_group_reads','noncanonical_group_walks','group_allocations','venue_allocations'))+' |')
    lines+=['','## Целостность и память','',
       'На каждой контрольной точке сравниваются полная сериализация мира и мультинабор бронирований, построенный неизменённой функцией P1.3 из фактических жителей. На завершении серии сверяются три публичных снимка маршрутов. Варианты используют один и тот же бинарный исходный мир, seed и порядок игроков/жителей. При 176/200 проверялся каждый шаг; при больших размерах — исходный мир, первые два и далее каждые 12 шагов и последний. Это не доказывает тождественность всех промежуточных внутренних контейнеров. Отдельный churn-тест проверяет живую книгу между операциями.','',
       '| NPC | clean A/B: совпавшие состояния / публичные снимки | Linux PSS min–max MiB, A / B | Linux RSS min–max MiB, A / B |',
       '|---:|---|---|---|']
    for n,g in result.items():
        a,b=[g['clean'][v] for v in 'AB']
        mem=lambda m,k:'–'.join(ms(m['linux_memory_kib'][k][s]/1024) for s in ('min','max')) if k in m['linux_memory_kib'] else 'нет'
        lines.append(f"| {n} | {a['world_claim_checkpoints']} / {a['projection_witnesses']} | {mem(a,'Pss')} / {mem(b,'Pss')} | {mem(a,'Rss')} / {mem(b,'Rss')} |")
    lines+=['','RSS/PSS — выборочные показания всего процесса Linux из smaps_rollup до шага, каждые 48 шагов и в конце; не пик отдельного вызова и не память Android. Большие и малые наборы идут в фиксированной очереди внутри процесса; страницы, оставшиеся у аллокатора, не являются доказательством утечки или её отсутствия. Рост/снижение FPS на телефоне, термостабильность и предельная численность населения не проверялись.','',
       'Сырые данные: сжатый JSON каждого запуска (минута, длительность, метки, счётчики, контрольные отпечатки и память), run.json (протокол), summary.json (агрегация). Пересборка отчёта: `python3 tests/p14_report.py docs/evidence/p14-0496/npc/paired`.']
    report_dir=path.parent if path.name=='paired' else path
    (report_dir/'MEASUREMENTS.md').write_text('\n'.join(lines)+'\n')
if __name__=='__main__':run(Path(sys.argv[1]))
