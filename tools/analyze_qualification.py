"""Read-only qualification evidence audit of one or more exported EverLife ZIPs."""
import argparse
import datetime as dt
import json
import re
import tempfile
import zipfile
from pathlib import Path

from analyze_foundation import analyze


def timestamp(value):
    return dt.datetime.fromisoformat(value.replace("Z", "+00:00"))


def samples(raw):
    encoding = "utf-16" if raw.startswith((b"\xff\xfe", b"\xfe\xff")) else "utf-8-sig"
    text = raw.decode(encoding, errors="replace")
    result = []
    for m in re.finditer(r"=== elapsed=.*? UTC=(.*?) ===\s*(.*?)(?==== elapsed=|\Z)", text, re.S):
        block = m[2]
        temp = re.search(r"^\s*temperature:\s*(\d+)", block, re.M)
        pss = re.search(r"TOTAL PSS:\s*(\d+)", block)
        thermal = re.search(r"Thermal Status:\s*(\d+)", block)
        usb = re.search(r"USB powered:\s*(true|false)", block)
        result.append((timestamp(m[1]), int(temp[1])/10 if temp else None,
                       int(pss[1])/1024 if pss else None,
                       int(thermal[1]) if thermal else None, usb[1] if usb else None))
    return sorted(result)


def correlate(report, logs):
    start, end = timestamp(report["startUtc"]), timestamp(report["endUtc"])
    for series in logs:
        before = [x for x in series if x[0] <= start]
        after = [x for x in series if x[0] >= end]
        if not before or not after:
            continue
        selected = [before[-1], *[x for x in series if start < x[0] < end], after[0]]
        if any((b[0]-a[0]).total_seconds() > 65 for a,b in zip(selected,selected[1:])):
            continue
        if any(None in x[1:] for x in selected):
            continue
        return {"covered": True, "samples": len(selected),
                "startTempC": selected[0][1], "endTempC": selected[-1][1],
                "temperatureRangeC": [min(x[1] for x in selected), max(x[1] for x in selected)],
                "pssRangeMiB": [min(x[2] for x in selected), max(x[2] for x in selected)],
                "startPssMiB": selected[0][2], "endPssMiB": selected[-1][2],
                "maxThermalStatus": max(x[3] for x in selected),
                "usbPower": sorted(set(x[4] for x in selected))}
    return {"covered": False, "reason": "No complete external sample series spanning the run"}


def audit(paths):
    evidence, logs = {}, []
    for path in paths:
        with zipfile.ZipFile(path) as archive:
            names = {n.replace("\\", "/"): n for n in archive.namelist()}
            for name, original in names.items():
                if name == "device-samples.txt" or name.endswith("/device-samples.txt"):
                    logs.append(samples(archive.read(original)))
                if not name.endswith("/report.json"):
                    continue
                report_bytes = archive.read(original)
                report = json.loads(report_bytes.decode("utf-8-sig"))
                rid = report["runId"]
                csv_name = name.removesuffix("report.json")+"frames.csv"
                frames = archive.read(names[csv_name])
                if rid in evidence:
                    if evidence[rid][:2] != (report_bytes, frames):
                        raise ValueError(f"Conflicting duplicate run: {rid}")
                    continue
                evidence[rid] = (report_bytes, frames, report)
    runs = []
    for _, (report_bytes, frames, report) in evidence.items():
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            (folder/"report.json").write_bytes(report_bytes)
            (folder/"frames.csv").write_bytes(frames)
            calculation = analyze(folder)
        thermal = correlate(report, logs)
        metrics = calculation["overall"]
        short_a = report["mode"] == "A" and report["requestedSeconds"] == 90
        fps_pass = (metrics["averageFps"] >= 59 and metrics["onePercentLowFps"] >= 50
                    and metrics["p95Ms"] <= 20 and metrics["p99Ms"] <= 25
                    and not metrics["framesOver100Ms"]) if short_a else None
        runs.append({"runId": report["runId"], "suiteId": report.get("suiteId"), "suiteStep": report.get("suiteStep"), "appVersion": report.get("appVersion"), "startUtc": report["startUtc"],
                     "endUtc": report["endUtc"], "mode": report["mode"],
                     "requestedSeconds": report["requestedSeconds"],
                     "sourceRevision": report["sourceRevision"], "buildGuid": report["buildGuid"],
                     "moodMask": report.get("moodMask"), "lowestHealth": report.get("lowestHealth"),
                     "finalHealth": report.get("finalHealth"), "odorCleared": report.get("odorCleared"),
                     "autoCompleted": report.get("autoCompleted"), "autoImproved": report.get("autoImproved"),
                     "routeFailures": report.get("routeFailures"),
                     "lifeActions": report.get("lifeActions"), "lifeMask": report.get("lifeMask"),
                     "secondDistance": report.get("secondDistance"),
                     "secondArrivals": report.get("secondArrivals"),
                     "secondCompleted": report.get("secondCompleted"),
                     "secondImproved": report.get("secondImproved"),
                     "reservationWaits": report.get("reservationWaits"),
                     "handoffs": report.get("handoffs"),
                     "conversations": report.get("conversations"),
                     "memberSwitches": report.get("memberSwitches"),
                     "clockDrift": report.get("clockDrift"),
                     "socialMask": report.get("socialMask"),
                     "socialRefusals": report.get("socialRefusals"),
                     "friendshipA": report.get("friendshipA"),
                     "friendshipB": report.get("friendshipB"),
                     "romanceA": report.get("romanceA"),
                     "romanceB": report.get("romanceB"),
                     "conflictResolved": report.get("conflictResolved"),
                     "weddings": report.get("weddings"),
                     "divorces": report.get("divorces"),
                     "familyCount": report.get("familyCount"),
                     "engagementPassed": report.get("engagementPassed"),
                     "marriagePassed": report.get("marriagePassed"),
                     "familyRestored": report.get("familyRestored"),
                     "sleepRecovered": report.get("sleepRecovered"),
                     "pregnancyPassed": report.get("pregnancyPassed"),
                     "births": report.get("births"), "careCount": report.get("careCount"),
                     "careMask": report.get("careMask"), "nurseryRestored": report.get("nurseryRestored"),
                     **{key: report.get(key) for key in ("birthdays", "walking", "building", "stepsObserved",
                                                          "blocksObserved", "toddlerRestored") if key in report},
                     "kinshipGuard": report.get("kinshipGuard"),
                     "lifeMinutes": report.get("lifeMinutes"),
                     "residentDistance": report.get("residentDistance"), "residentArrivals": report.get("residentArrivals"),
                     "device": report["device"], "configuration": report["start"],
                     "thermal": thermal, "shortAThresholdsPassed": fps_pass,
                     "analysis": calculation})
    runs.sort(key=lambda r: timestamp(r["startUtc"]))
    return {"runs": runs, "shortRuns": sum(r["requestedSeconds"] == 90 for r in runs),
            "completeShortEvidence": sum(r["requestedSeconds"] == 90
                and r["analysis"]["validForComparison"] and r["thermal"]["covered"] for r in runs),
            "longRuns": sum(r["requestedSeconds"] >= 1800 for r in runs),
            "warning": "Coverage and frame arithmetic are automated, not device acceptance. "
                       "Confirm start temperatures, matched profiles and order, no crash/ANR, "
                       "and retain every outlier. Unity Update intervals are not presented frames."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archives", nargs="+", type=Path)
    args = parser.parse_args()
    try:
        result = audit(args.archives)
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile) as exc:
        parser.error(str(exc))
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
