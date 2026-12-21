#!/usr/bin/env python3
"""Build the developer Markdown + self-contained HTML report from actual evidence.

A measurement manifest is a JSON object {"conditions": "...", "rows": [
  {"name":"off","mean_fps":...,"p95_ms":...,"observer_mean_us":null,
   "samples":...,"journal_bytes":...}
]}. Use --bench repeatedly for distinct protocols/platforms. Do not combine
nonmatching modes/scenes in one manifest. Without evidence, entries are omitted.
"""
from __future__ import annotations

import argparse
import base64
import html
import json
import math
import re
from statistics import median
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs" / "PERFORMANCE-TELEMETRY-0484.md"
TITLE = "CityChronicle-0.4.8.4-report"
FIELDS = (
    ("mean_fps", "Средний FPS", "FPS"),
    ("p95_ms", "P95", "мс"),
    ("observer_mean_us", "Сбор: среднее", "мкс/кадр"),
    ("observer_max_us", "Сбор: максимум", "мкс"),
    ("journal_bytes", "Журнал и индекс", "байт"),
    ("samples", "Кадров", "шт."),
)


def esc(value: Any) -> str:
    return html.escape(str(value), quote=True)


def number(value: Any) -> float | None:
    if isinstance(value, (float, int)) and not isinstance(value, bool) and math.isfinite(value):
        return float(value)
    return None


def fmt(value: Any) -> str:
    n = number(value)
    if n is None:
        return "н/д"
    return (f"{n:.3f}".rstrip("0").rstrip(".")).replace(".", ",")


def table(headers: list[str], rows: list[list[str]]) -> str:
    def row(items: list[str]) -> str:
        return "| " + " | ".join(i.replace("|", "&#124;").replace("\n", " ") for i in items) + " |"
    return "\n".join([row(headers), row(["---"] * len(headers)), *(row(r) for r in rows)])


def inline(value: str) -> str:
    fragments: list[str] = []
    cursor = 0
    for m in re.finditer(r"\[([^\]]+)\]\((https://[^ )]+)\)|\*\*([^*]+)\*\*", value):
        fragments.append(esc(value[cursor:m.start()]))
        if m[1]:
            fragments.append(f"<a href='{esc(m[2])}'>{esc(m[1])}</a>")
        else:
            fragments.append(f"<strong>{esc(m[3])}</strong>")
        cursor = m.end()
    fragments.append(esc(value[cursor:]))
    return "".join(fragments)


def markup(markdown: str) -> str:
    parts: list[str] = []
    lines = markdown.splitlines()
    i = 0
    while i < len(lines):
        line = lines[i]
        i += 1
        if not line:
            continue
        match = re.match(r"^(#{1,4}) (.+)$", line)
        if match:
            n = len(match[1])
            parts.append(f"<h{n}>{inline(match[2])}</h{n}>")
        elif line.startswith("|"):
            cells = lambda row: [v.strip() for v in row.strip("|").split("|")]
            headings = cells(line)
            if i < len(lines) and lines[i].startswith("| ---"):
                i += 1
            parts.append("<div class='table'><table><thead><tr>" + "".join(f"<th scope='col'>{inline(v)}</th>" for v in headings) + "</tr></thead><tbody>")
            while i < len(lines) and lines[i].startswith("|"):
                parts.append("<tr>" + "".join(f"<td>{inline(v)}</td>" for v in cells(lines[i])) + "</tr>")
                i += 1
            parts.append("</tbody></table></div>")
        elif line.startswith("- ") or re.match(r"^\d+\. ", line):
            ordered = not line.startswith("- ")
            prefix = r"^\d+\. " if ordered else r"^- "
            tag = "ol" if ordered else "ul"
            parts.append(f"<{tag}>")
            while True:
                parts.append(f"<li>{inline(re.sub(prefix, '', line))}</li>")
                if i == len(lines) or not re.match(prefix, lines[i]):
                    break
                line = lines[i]
                i += 1
            parts.append(f"</{tag}>")
        else:
            parts.append(f"<p>{inline(line)}</p>")
    return "\n".join(parts)


def chart(rows: list[dict[str, Any]], key: str, title: str, units: str) -> str:
    values = [(str(row["name"]), number(row.get(key))) for row in rows if "name" in row]
    valid = [n for _, n in values if n is not None and n >= 0]
    if not valid:
        return ""
    scale = max(max(valid), 1e-10)
    height = 45 + 52 * len(values)
    parts = [f"<figure><figcaption>{esc(title)} · {esc(units)}</figcaption>",
             f"<svg role='img' aria-label='{esc(title)}' viewBox='0 0 720 {height}'>",
             f"<path d='M8 21V{height - 16}H710' fill='none' stroke='#405579'/>"]
    colors = ["#5eead4", "#9ec5fe", "#fbbf24", "#f9a8d4"]
    for i, (name, n) in enumerate(values):
        y = 16 + i * 52
        parts.append(f"<text x='12' y='{y}'>{esc(name[:72])}: {fmt(n)}</text>")
        if n is not None and n >= 0:
            w = 668.0 * n / scale
            parts.append(f"<rect x='9' y='{y + 9}' width='{w:.2f}' height='19' rx='4' fill='{colors[i % len(colors)]}'/>")
    parts.extend(["</svg></figure>"])
    return "".join(parts)


def ab_evidence(directory: Path) -> dict[str, Any]:
    """Read evidence from benchmark_overhead_0484.gd without merging setups."""
    rows = [json.loads(file.read_text(encoding="utf-8")) for file in sorted(directory.glob("result-*-*.json"))]
    if not rows:
        raise ValueError("No completed overhead benchmark runs")
    identity_fields = ("engine", "method", "adapter", "window", "driver", "profile", "npc_registry")
    identities = {tuple(str(row.get(key)) for key in identity_fields) for row in rows}
    if len(identities) != 1:
        raise ValueError("Evidence must use identical engine, renderer, device, window, profile and NPC registry")
    actual = rows[0]
    totals: list[dict[str, Any]] = []
    for mode, label in [("off", "Выключен"), ("hidden", "Скрытый"), ("expanded", "Расширенный")]:
        group = [row for row in rows if row.get("mode") == mode]
        if not group:
            continue
        summary = {"name": f"{label} · медиана, {len(group)} сер."}
        summary["run_count"] = len(group)
        for raw, key in [("mean_fps", "mean_fps"), ("p95", "p95_ms"), ("observer_mean_us", "observer_mean_us"),
                         ("observer_max_us", "observer_max_us"), ("samples", "samples")]:
            values = [number(row.get(raw)) for row in group]
            available = [v for v in values if v is not None]
            if available and not (mode == "off" and key.startswith("observer")):
                summary[key] = median(available)
        totals.append(summary)
    dimensions = "×".join(str(v) for v in actual.get("window", ())) or "н/д"
    statement = (f"Программный рендер Linux: Godot {actual.get('engine', 'н/д')}, {actual.get('method', 'н/д')}, "
                 f"{actual.get('adapter', 'н/д')}, {dimensions}; игровой город, профиль {actual.get('profile', 'н/д')}, "
                 f"реестр {actual.get('npc_registry', 'н/д')} NPC. Каждый запуск: прогрев от {fmt(actual.get('warm_seconds'))} с; "
                 f"окно от {fmt(min(float(r.get('elapsed_seconds', 0)) for r in rows))} до "
                 f"{fmt(max(float(r.get('elapsed_seconds', 0)) for r in rows))} с. "
                 "Был запрошен отключённый VSync; драйвер может не поддерживать переключение. "
                 "Это не результаты Android и не длительный тест 5/15/30/60 минут.")
    off = next((v for v in totals if v["name"].startswith("Выключен")), {})
    for row in totals:
        if row is off or not off.get("mean_fps") or not row.get("mean_fps"):
            continue
        loss = 100.0 * (1.0 - float(row["mean_fps"]) / float(off["mean_fps"]))
        statement += f" {row['name'].split(' · ')[0]}: падение медианы среднего FPS относительно «выкл.» {fmt(loss)}% (отрицательное — рост)."
    if any(v["run_count"] < 3 for v in totals) or len(totals) != 3:
        statement += " Серия неполная; вывод о соблюдении целей по FPS не делается."
    else:
        statement += " Шум программного рендера не позволяет переносить этот результат на смартфон; для сравнения нужно повторить один маршрут и профиль."
    lines = ["Режим", "Кадры", "Средний FPS", "P95, мс", "Сбор, мкс/кадр"]
    runs = [[str(r.get("mode", "н/д")), fmt(r.get("samples")), fmt(r.get("mean_fps")), fmt(r.get("p95")),
             fmt(r.get("observer_mean_us")) if r.get("mode") != "off" else "не применимо"] for r in rows]
    statement += "\n\n" + table(lines, runs) + "\n"
    return {"conditions": statement, "rows": totals}


def pair(value: str) -> tuple[str, str]:
    if "=" not in value:
        raise argparse.ArgumentTypeError("use LABEL=VALUE")
    a, b = value.split("=", 1)
    return a, b


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--bench", type=Path, action="append", default=[])
    parser.add_argument("--ab-dir", type=Path, action="append", default=[])
    parser.add_argument("--test", type=pair, action="append", default=[])
    parser.add_argument("--journal", type=Path, action="append", default=[], help="Measured isolated .json session; matching .meta.json required")
    parser.add_argument("--screenshot", type=pair, action="append", default=[])
    parser.add_argument("--release", default="")
    parser.add_argument("--state", default="Публичная поставка 0.4.8.4 пока не подтверждена. Рабочая версия: 0.4.8.4, планируемый Code 75.")
    args = parser.parse_args()
    docs = DOC.read_text(encoding="utf-8")
    base, checklist = docs.split("## Что проверить на Android", 1)
    chunks: list[tuple[str, str]] = [(base, ""), ("## Статус поставки\n\n" + args.state, "")]
    if args.release:
        chunks.append((f"[Релиз 0.4.8.4]({args.release})", ""))
    if args.test:
        chunks.append(("## Проверки\n\n" + table(["Проверка", "Результат"], [list(x) for x in args.test]), ""))
    if not args.bench and not args.ab_dir:
        chunks.append(("## Накладные расходы\n\nСопоставимая серия «выкл. / скрыто / расширено» не приложена. Целевые 0,2 мс / 1% / 2% не считаются подтверждёнными.", ""))
    else:
        chunks.append(("## Накладные расходы", ""))
    evidence_rows = [json.loads(source.read_text(encoding="utf-8")) for source in args.bench]
    evidence_rows.extend(ab_evidence(directory) for directory in args.ab_dir)
    for evidence in evidence_rows:
        conditions = str(evidence["conditions"])
        rows = evidence["rows"]
        content = conditions + "\n\n"
        content += table(["Режим", *(f"{title}, {units}" for _, title, units in FIELDS)],
                         [[str(row["name"]), *(fmt(row.get(key)) for key, _, _ in FIELDS)] for row in rows])
        charts = "".join(chart(rows, key, title, units) for key, title, units in FIELDS[:5])
        chunks.append((content, "<div class='grid'>" + charts + "</div>"))
    if args.journal:
        rows = []
        for path in args.journal:
            data = json.loads(path.read_text(encoding="utf-8"))
            index = path.with_name(path.stem + ".meta.json")
            d, m = path.stat().st_size, index.stat().st_size
            rows.append([fmt(data.get("duration_seconds")), fmt(len(data.get("series", []))), fmt(len(data.get("events", []))), fmt(d), fmt(m), fmt(d + m)])
        chunks.append(("## Фактический размер журнала\n\nИзолированные программные сеансы с диагностическими сценами; размер зависит от продолжительности, выборок и числа событий.\n\n" +
                       table(["Активная длительность, с", "Выборок", "Событий", "JSON, Б", "Индекс, Б", "Итого, Б"], rows), ""))
    media: list[str] = []
    captions: list[str] = []
    for label, file in args.screenshot:
        path = Path(file)
        image = base64.b64encode(path.read_bytes()).decode("ascii")
        mime = "image/png" if path.suffix.lower() == ".png" else "image/webp"
        media.append(f"<figure><img loading='lazy' alt='{esc(label)}' src='data:{mime};base64,{image}'><figcaption>{esc(label)}</figcaption></figure>")
        captions.append(f"- {label} ({path.name}, встроен в HTML).")
    if media:
        chunks.append(("## Скриншоты\n\n" + "\n".join(captions), "<div class='grid media'>" + "".join(media) + "</div>"))
    chunks.append(("## Что проверить на Android" + checklist, ""))
    args.output.mkdir(parents=True, exist_ok=True)
    markdown = "\n\n".join(md.rstrip() for md, _ in chunks).rstrip() + "\n"
    html_parts = "\n".join(markup(md) + extra for md, extra in chunks)
    css = ("*{box-sizing:border-box}body{margin:0;font:16px/1.55 system-ui;color:#eaf2ff;background:#0c1626}main{max-width:1200px;margin:auto;padding:clamp(13px,3vw,44px)}"
           "header{padding:24px;background:linear-gradient(130deg,#243e68,#18504b);border-radius:16px;color:#d8fff8}h1,h2{line-height:1.15;color:#96e5da}h1{font-size:clamp(30px,6vw,58px)}"
           "h2{margin-top:2rem}a{color:#9cd7ff}.table{overflow:auto}table{border-collapse:collapse;width:100%;background:#14243b;border-radius:10px}"
           "th,td{text-align:left;padding:8px 12px;border-bottom:1px solid #36506a;vertical-align:top}th{color:#aee5dd}figure{margin:0;background:#172941;border-radius:10px;overflow:hidden}"
           "figcaption{padding:10px;color:#bdd7f5}svg,image,img{display:block;width:100%;height:auto}svg text{fill:#dfeff9;font:13px system-ui}.grid{display:grid;"
           "grid-template-columns:repeat(auto-fit,minmax(min(100%,320px),1fr));gap:12px;margin-top:13px}.media{grid-template-columns:repeat(auto-fit,minmax(min(100%,380px),1fr))}li{margin:.3em 0}")
    page = ("<!doctype html><html lang='ru'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>"
            "<meta http-equiv='Content-Security-Policy' content=\"default-src 'none'; style-src 'unsafe-inline'; img-src data:\"><title>CityChronicle: мониторинг</title>"
            f"<style>{css}</style><main><header>LIVE PERFORMANCE MONITORING PRO · ANDROID ARM64</header>{html_parts}</main></html>")
    (args.output / f"{TITLE}.md").write_text(markdown, encoding="utf-8")
    (args.output / f"{TITLE}.html").write_text(page, encoding="utf-8")


if __name__ == "__main__":
    main()
