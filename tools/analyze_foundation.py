"""Offline verification of EverLife frame CSV and per-window summaries (no Unity required)."""
import argparse
import csv
import json
import math
from pathlib import Path


def metrics(values):
    if not values:
        return None
    ordered = sorted(values)
    n = len(ordered)
    slow = max(1, math.ceil(n * 0.01))
    total = math.fsum(ordered)
    percentile = lambda p: ordered[math.ceil(p * n) - 1]
    return {
        "frames": n,
        "seconds": total / 1000,
        "averageFps": n * 1000 / total,
        "p50Ms": percentile(0.50),
        "p95Ms": percentile(0.95),
        "p99Ms": percentile(0.99),
        "maxMs": ordered[-1],
        "onePercentLowFps": slow * 1000 / math.fsum(ordered[-slow:]),
        "slowestOnePercentCount": slow,
        "framesOver50Ms": sum(x > 50 for x in ordered),
        "framesOver100Ms": sum(x > 100 for x in ordered),
    }


def load_frames(path):
    with path.open(newline="", encoding="utf-8-sig") as fh:
        reader = csv.DictReader(fh)
        if reader.fieldnames != ["frame", "frame_ms"]:
            raise ValueError("Unexpected frame CSV header")
        frames = []
        for i, row in enumerate(reader, 1):
            if int(row["frame"]) != i:
                raise ValueError(f"Nonconsecutive frame index at {i}")
            value = float(row["frame_ms"])
            if not math.isfinite(value) or value <= 0:
                raise ValueError(f"Invalid frame interval at {i}")
            frames.append(value)
    if not frames:
        raise ValueError("No frames")
    return frames


def analyze(folder):
    report = json.loads((folder / "report.json").read_text(encoding="utf-8-sig"))
    frames = load_frames(folder / "frames.csv")
    overall = metrics(frames)
    recorded = report["summary"]
    discrepancies = []
    for name, val in overall.items():
        expected = recorded.get(name)
        if not isinstance(expected, (int, float)) or not math.isclose(val, expected, rel_tol=1e-6, abs_tol=0.0001):
            discrepancies.append(name)
    # Assign a whole frame according to its end time, not split artificial frames.
    windows = {}
    elapsed = 0.0
    for value in frames:
        elapsed += value / 1000
        index = max(0, math.ceil(elapsed / 300) - 1)
        windows.setdefault(index, []).append(value)
    # True first and last five minutes, independent of partial final window.
    first = []
    elapsed = 0
    for value in frames:
        elapsed += value / 1000
        if elapsed > 300:
            break
        first.append(value)
    last = []
    elapsed = 0
    for value in reversed(frames):
        elapsed += value / 1000
        if elapsed > 300:
            break
        last.append(value)
    return {
        "runId": report["runId"],
        "mode": report["mode"],
        "result": report["result"],
        "validForComparison": (
            report["result"] == "completed"
            and report["start"] == report["end"]
            and recorded["invalidFrames"] == 0
            and overall["seconds"] >= report["requestedSeconds"]
            and not discrepancies
        ),
        "discrepancies": discrepancies,
        "overall": overall,
        "firstFiveMinutes": metrics(first),
        "lastFiveMinutes": metrics(last),
        "fiveMinuteWindows": [
            {"windowStartSec": k * 300, **metrics(v)} for k, v in windows.items()
        ],
        "note": "Application frame intervals, not display-presented frames. Thermal/PSS/conditions require separate evidence.",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report_dir", type=Path)
    args = parser.parse_args()
    try:
        result = analyze(args.report_dir)
    except (ValueError, OSError, KeyError, TypeError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if not result["discrepancies"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
