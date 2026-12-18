#!/usr/bin/env python3
"""Create a self-contained Russian HTML comparison from two completed capture runs."""
import argparse
import base64
from collections import OrderedDict
from html import escape
import json
from pathlib import Path

LABELS = OrderedDict(menu="Главное меню", settings="Настройки", hud="HUD",
                     phone="Смартфон", family="Семья", catalog="Каталог мебели")

def open_run(path):
    source = path / "metrics.log"
    if not source.is_file():
        files = list((path / "data").rglob("metrics.log"))
        source = files[0] if files else path / "profile.log"
    chunks = source.read_text().splitlines()
    data = {x["scene"]: x for x in (json.loads(l[8:]) for l in chunks if l.startswith("PROFILE "))}
    if not set(LABELS).issubset(data):
        raise ValueError(f"Incomplete captures: {path}")
    loads = {}
    for line in chunks:
        if line.startswith("LOAD_MS "):
            loads.update(json.loads(line[8:]))
    screens = {name: next((path / "data").rglob(name + ".png")) for name in LABELS}
    return data, loads, screens, (path / "revision.txt").read_text().strip()

def chart(title, rows, digits=1):
    mx = max(max(x[1:]) for x in rows) or 1
    svg = [f'<section><h2>{escape(title)}</h2><p>Серый — 0.4.2. Бирюзовый — 0.4.3.</p><svg preserveAspectRatio="xMidYMin meet" viewBox="0 0 750 {len(rows)*52+12}" role="img" aria-label="{escape(title)}">']
    for i, (name, before, after) in enumerate(rows):
        y = 12 + i*52
        svg.append(f'<text x="0" y="{y+14}">{escape(name)}</text>')
        for j, (color, n) in enumerate((("#899aac",before),("#72d8b9",after))):
            w = n / mx * 370
            svg.append(f'<rect x="162" y="{y+18*j}" width="{w:.1f}" height="15" rx="4" fill="{color}"/><text x="{171+w}" y="{y+18*j+12}">{n:.{digits}f}</text>')
        delta = f'{(after/before-1)*100:+.1f}%' if before else "—"
        svg.append(f'<text x="630" y="{y+24}">{delta}</text>')
    return "".join(svg)+ "</svg></section>"

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--technical", type=Path, help="Append the actual release notes and technical report as plain text")
    args=parser.parse_args()
    a, al, ai, ar = open_run(args.before)
    b, bl, bi, br = open_run(args.after)
    body = ['<!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>CityChronicle 0.4.3 — интерфейс до и после</title>',
        '<style>body{background:#101d26;color:#e8f6f5;margin:auto;padding:20px;max-width:1050px;font:16px/1.5 system-ui}h1,h2{line-height:1.2}h1{color:#8fe0ca}a{color:#8fe0ca}code{overflow-wrap:anywhere}section{background:#192c38;margin:16px 0;border-radius:17px;padding:16px}svg{width:100%;height:auto}svg text{fill:#e8f6f5;font:15px system-ui}img{width:100%;border-radius:8px}figure{margin:0}strong{color:#ffd69c}.grid{display:grid;gap:12px;grid-template-columns:repeat(auto-fit,minmax(280px,1fr))}pre{white-space:pre-wrap;font:inherit}</style>',
        '<h1>CityChronicle 0.4.3: интерфейс до и после</h1><p><a href="https://github.com/kamekadze-kamekadze/CityChronicle-Updates/tree/codex/043-modern-ui">Исходный код и коммиты на GitHub</a></p>',
        f'<p>Исходная версия: <code>{escape(ar)}</code><br>Проверенная рабочая версия: <code>{escape(br)}</code></p>',
        '<section><h2>Что изменилось для игрока</h2><ul><li>В главном меню отдельные кнопки продолжения или создания мира, сетевой игры, копий, настроек и обновлений.</li><li>В HUD деньги, время и дата собраны в компактный блок; прежние действия сохранены.</li><li>В смартфоне появились рабочий стол с приложениями, строка поиска, закреплённые приложения и список всех приложений.</li><li>Раздел семьи показывает отдельные карточки персонажа и партнёра, возраст и прежние семейные действия.</li><li>В каталоге мебели есть поиск, категории, сортировка и цены на карточках. Покупка по-прежнему проходит через подтверждение.</li><li>В настройках выделены графика, управление, интерфейс и сеть.</li></ul></section>',
        '<p><strong>Методика.</strong> Linux, Xorg, программный OpenGL llvmpipe, два потока, Godot 4.7.2, Compatibility, 960×540, низкий графический пресет. Один короткий прогон с отдельным синтетическим миром на ревизию. FPS — число завершённых кадров за 3 секунды. Показатели не являются результатами Windows или Android. Кадры динамической сцены могут расходиться. Пиковая статическая память движка — не RSS и не видеопамять.</p>']
    for title,key,divisor in (("Средний FPS", "fps",1),("Вызовы отрисовки на кадр", "draw_calls",1),("P95 времени кадра, мс", "p95_ms",1),("Пиковая статическая память движка, MiB", "godot_peak_static_bytes",1048576),("Первый кадр после открытия, мс", "first_post_draw_ms",1),("Выполнение вызова открытия, мс", "call_ms",1)):
        body.append(chart(title, [(n, a[k][key]/divisor, b[k][key]/divisor) for k,n in LABELS.items()]))
    loads = {"scene_ready":"Создание сцены", "apartment_call":"Вход в квартиру"}
    body.append(chart("Время загрузки (замеренные этапы), мс", [(loads[k], v, bl[k]) for k,v in al.items()]))
    for name, label in LABELS.items():
        images = [base64.b64encode(src[name].read_bytes()).decode("ascii") for src in (ai,bi)]
        body.append(f'<section><h2>{escape(label)}</h2><div class="grid">'+''.join(f'<figure><figcaption>{tag}</figcaption><img alt="{escape(label)} — {tag}" src="data:image/png;base64,{img}"></figure>' for tag,img in zip(("До","После"),images))+'</div></section>')
    for name, label in (("estate", "Недвижимость"),):
        after_extra = list((args.after / "data").rglob(name + ".png"))
        if after_extra and name in b and b[name]["ui_nodes"] >= b["hud"]["ui_nodes"] + 10:
            image = base64.b64encode(after_extra[0].read_bytes()).decode("ascii")
            body.append(f'<section><h2>{label}: рабочая версия</h2><p>Окно исходной версии не отрисовалось в точке замера. Сопоставимые цифры не приводятся.</p><img alt="{label}" src="data:image/png;base64,{image}"></section>')
    if args.technical:
        body.append("<section><h2>Технический отчёт</h2><pre>"+escape(args.technical.read_text())+"</pre></section>")
    body.append('</html>')
    args.out.write_text("".join(body))
if __name__=="__main__":
    main()
