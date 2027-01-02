"""Run an internal EverLife Android qualification and retain its evidence locally."""
import argparse
import datetime as dt
import json
import re
import shutil
import subprocess
import time
import uuid
from pathlib import Path

from analyze_qualification import audit

PACKAGE = "org.everlife.game"
ROOT = f"/sdcard/Android/data/{PACKAGE}/files/foundation"
MODES = "ABBAABA"


def resolve_launcher(output):
    """Select the package's exact launcher component, even if not DEFAULT."""
    matches = [
        line.strip() for line in output.splitlines()
        if re.fullmatch(re.escape(PACKAGE) + r"/[A-Za-z0-9_.$]+", line.strip())
    ]
    if len(matches) != 1:
        raise RuntimeError("Cannot resolve exactly one EverLife launcher: " + output.strip())
    return matches[0]


def sample_after_completion(sample, sleep=time.sleep):
    """Bracket the device end timestamp despite small host/device clock offsets."""
    sample()
    sleep(10)
    sample()


def check_suite(marker, runs, session, revision, profile="technical"):
    issues = []
    expected_version = {"residential": "0.0.3", "interaction": "0.0.4", "toddler": "0.0.17", "nursery": "0.0.15", "alice": "0.0.13", "family": "0.0.12", "relationships": "0.0.10", "household": "0.0.9", "emotions": "0.0.8", "autonomy": "0.0.7", "life": "0.0.6", "resident": "0.0.5", "technical": "0.0.2"}[profile]
    modes = "A" if profile in ("interaction", "resident", "life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler") else MODES
    expected_count = len(modes)
    selected = sorted((r for r in runs if r.get("suiteId") == session),
                      key=lambda r: r.get("suiteStep") or 0)
    if marker.get("sessionId") != session or marker.get("sourceRevision") != revision:
        issues.append("Session/revision marker mismatch")
    if marker.get("result") != "completed":
        issues.append("Suite did not complete: " + str(marker.get("result")))
    if len(selected) != expected_count or [r["runId"] for r in selected] != marker.get("runIds"):
        issues.append("Missing or unexpected runs")
    for i, r in enumerate(selected):
        a, t, c = r["analysis"], r["thermal"], r["configuration"]
        if (i >= expected_count or r["suiteStep"] != i+1 or r["mode"] != modes[i]
                or r["requestedSeconds"] != (1800 if i == 6 else 90)
                or r["sourceRevision"] != revision or r["buildGuid"] != marker.get("buildGuid")
                or r.get("appVersion") != expected_version):
            issues.append("Unexpected identity or schedule: " + r["runId"])
        if not a["validForComparison"] or not t["covered"]:
            issues.append("Incomplete evidence: " + r["runId"])
        if c != selected[0]["configuration"] or c.get("graphicsApi") != "Vulkan" or c.get("targetFps") != 60:
            issues.append("Configuration mismatch: " + r["runId"])
        if profile in ("residential", "interaction", "resident", "life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
            workload, batch_limit = {"toddler": ("residential-v12-toddler", 64), "nursery": ("residential-v11-nursery", 64), "alice": ("residential-v10-alice", 64), "family": ("residential-v9-family", 64), "relationships": ("residential-v8-relationships", 64), "household": ("residential-v7-household", 64), "emotions": ("residential-v6-emotions", 64), "autonomy": ("residential-v5-autonomy", 64), "life": ("residential-v4-life", 64), "resident": ("residential-v3-resident", 64), "interaction": ("residential-v2-interior", 48), "residential": ("residential-v1", 24)}[profile]
            if c.get("workload") != workload or not 0 < c.get("materialBatches", 0) <= batch_limit or c.get("geometryTriangles", 0) <= 0:
                issues.append("Residential workload mismatch: " + r["runId"])
            if a["overall"]["averageFps"] < 45 or a["overall"]["onePercentLowFps"] < 30:
                issues.append("Residential performance below provisional target: " + r["runId"])
        elif r["shortAThresholdsPassed"] is False:
            issues.append("Technical short A threshold: " + r["runId"])
        if profile in ("family", "alice", "nursery", "toddler"):
            # The same two residents go through the relationship and family stages in one run.
            expected = dict(conversations=7, socialMask=3386, socialRefusals=1,
                            friendshipA=45, friendshipB=31, romanceA=0, romanceB=0,
                            weddings=1, divorces=1, familyCount=6 if profile in ("nursery", "toddler") else 5)
            flags = ("conflictResolved", "engagementPassed", "marriagePassed", "familyRestored", "kinshipGuard")
            if (any(r.get(key) is not True for key in flags)
                    or any(type(r.get(k)) is not int or r[k] != v for k, v in expected.items())):
                issues.append("Family transitions, genealogy, restore or kinship guard mismatch: " + r["runId"])
        if profile in ("nursery", "toddler"):
            if (r.get("pregnancyPassed") is not True or r.get("nurseryRestored") is not True
                    or r.get("sleepRecovered") is not True
                    or any(type(r.get(k)) is not int or r[k]!=v
                           for k,v in (("births",1),("careCount",5),("careMask",31)))):
                issues.append("Pregnancy, newborn, care or disk restore mismatch: " + r["runId"])
        if profile == "toddler":
            if (any(r.get(key) is not True for key in ("toddlerRestored", "stepsObserved", "blocksObserved"))
                    or any(type(r.get(key)) is not int or r[key] != target
                           for key, target in (("birthdays", 1), ("walking", 3), ("building", 3)))):
                issues.append("Toddler growth, movement, blocks or saved skills missing: " + r["runId"])
        if profile == "relationships":
            # Cheer (B to A), refusal, argument and reconciliation (A to B).
            expected = dict(conversations=4, socialMask=58, socialRefusals=1,
                            friendshipA=6, friendshipB=-3, romanceA=-2, romanceB=-5)
            if (r.get("conflictResolved") is not True
                    or any(type(r.get(k)) is not int or r[k] != v for k, v in expected.items())):
                issues.append("Relationship outcome or reconciliation mismatch: " + r["runId"])
        if profile in ("household", "relationships", "family", "alice", "nursery", "toddler"):
            positive = ("secondCompleted", "secondArrivals", "reservationWaits", "handoffs", "conversations")
            if (any(type(r.get(k)) is not int or r[k] < 1 for k in positive)
                    or r["handoffs"] > r["reservationWaits"] or r["secondArrivals"] < 2
                    or type(r.get("secondImproved")) is not int or not 1 <= r["secondImproved"] <= 63
                    or not r["secondImproved"] & 1
                    or type(r.get("secondDistance")) not in (int, float) or not 6 <= r["secondDistance"] <= 100
                    or type(r.get("memberSwitches")) is not int or r["memberSwitches"] < 2
                    or type(r.get("clockDrift")) not in (int, float) or r["clockDrift"] != 0):
                issues.append("Household activity, fridge handoff, social event or shared clock missing: " + r["runId"])
        if profile in ("emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
            moods = r.get("moodMask")
            low, final = r.get("lowestHealth"), r.get("finalHealth")
            # This resident starts hungry, has an odor and must recover during rest.
            if (type(moods) is not int or not 0 < moods < 256 or moods.bit_count() < 3
                    or not moods & (1 << 4) or not moods & (1 << 5)):
                issues.append("Expected tension, embarrassment and a mood change: " + r["runId"])
            if (type(low) not in (int, float) or type(final) not in (int, float)
                    or not 1 <= low < final <= 100):
                issues.append("Missing health loss or recovery: " + r["runId"])
            if r.get("odorCleared") is not True:
                issues.append("Hygiene did not recover: " + r["runId"])
        if profile in ("autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
            if (type(r.get("autoCompleted")) is not int or r["autoCompleted"] != r.get("lifeActions")
                    or type(r.get("autoImproved")) is not int or r["autoImproved"] != 63):
                issues.append("Expected all actions to be autonomous and all six needs to increase: " + r["runId"])
            if type(r.get("routeFailures")) is not int or r["routeFailures"] != 0:
                issues.append("Route failure or missing route evidence: " + r["runId"])
        if profile in ("life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
            if type(r.get("lifeActions")) is not int or r["lifeActions"] < 6 or r.get("lifeMask") != 63:
                issues.append("Not all six needs were restored through completed actions: " + r["runId"])
            if not isinstance(r.get("lifeMinutes"), (int, float)) or not 440 <= r["lifeMinutes"] <= 452:
                issues.append("Simulated clock outside x5 window: " + r["runId"])
            if not isinstance(r.get("residentDistance"), (int, float)) or not 20 <= r["residentDistance"] <= 100:
                issues.append("Fixture travel distance invalid: " + r["runId"])
            if type(r.get("residentArrivals")) is not int or r["residentArrivals"] < 5:
                issues.append("Not enough fixture arrivals: " + r["runId"])
        if profile == "resident":
            if not isinstance(r.get("residentDistance"), (int, float)) or not 30 <= r["residentDistance"] <= 155:
                issues.append("Resident motion distance invalid: " + r["runId"])
            if not isinstance(r.get("residentArrivals"), int) or r["residentArrivals"] < 5:
                issues.append("Resident patrol did not finish enough routes: " + r["runId"])
        if a["overall"]["framesOver100Ms"]:
            issues.append("Frame threshold/outlier: " + r["runId"])
        if t.get("maxThermalStatus", 0) >= 3:
            issues.append("Elevated thermal status: " + r["runId"])
    for i in (0, 2, 4):
        if len(selected) <= i+1:
            break
        a, b = selected[i:i+2]
        if a["mode"] == "B":
            a, b = b, a
        if a["thermal"]["covered"] and b["thermal"]["covered"]:
            if abs(a["thermal"]["startTempC"] - b["thermal"]["startTempC"]) > 1:
                issues.append(f"Pair {i//2+1}: temperature mismatch")
            if a["thermal"]["usbPower"] != b["thermal"]["usbPower"]:
                issues.append(f"Pair {i//2+1}: USB power mismatch")
        am, bm = a["analysis"]["overall"], b["analysis"]["overall"]
        if bm["averageFps"] < am["averageFps"] * .98 or bm["p95Ms"] > am["p95Ms"] + 1:
            issues.append(f"Pair {i//2+1}: observer overhead")
    if len(selected) == 7:
        a = selected[-1]["analysis"]
        if a["lastFiveMinutes"]["averageFps"] < a["firstFiveMinutes"]["averageFps"] * .95:
            issues.append("Long run: FPS degradation")
    return {"result": "review_required" if issues else "automated_checks_passed",
            "issues": issues, "runCount": len(selected), "runs": selected}


def screen_blocked(power, policy):
    # Only use explicit indicators. OEMs do not always expose these fields.
    return bool(re.search(r"(?m)^\s*mWakefulness=(Asleep|Dozing|Dreaming)\b", power)
                or re.search(r"\b(mShowingLockscreen|mKeyguardShowing|isStatusBarKeyguard)=true\b", policy)
                or re.search(r"KeyguardServiceDelegate[^\n]*\n\s*showing=true\b", policy))


def wait_for_unlock(device, sleep=time.sleep, clock=time.monotonic, timeout=120):
    deadline = clock() + timeout
    next_notice = 0
    while clock() < deadline:
        power = device("shell", "dumpsys", "power", check=False)
        policy = device("shell", "dumpsys", "window", "policy", check=False)
        if not screen_blocked(power, policy):
            return
        now = clock()
        if now >= next_notice:
            print(f"Unlock the phone to start EverLife. Waiting up to {max(0, int(deadline-now))} s.", flush=True)
            next_notice = now + 60
        sleep(max(0, min(2, deadline-clock())))
    raise RuntimeError("Phone locked. Unlock it and retry with -ResumeInstall.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--profile", choices=("technical", "residential", "interaction", "resident", "life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler"), default="technical")
    parser.add_argument("--attach-session", help="Collect an existing session without restarting the app")
    parser.add_argument("--output", type=Path, default=Path.home()/"Downloads")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-fA-F0-9]{40}", args.revision):
        parser.error("Expected pinned revision")
    if args.attach_session and not re.fullmatch(r"[a-f0-9]{32}", args.attach_session):
        parser.error("Expected a 32-character lowercase session ID")
    session = args.attach_session or uuid.uuid4().hex
    suffix = "-Attached-" + uuid.uuid4().hex[:8] if args.attach_session else ""
    folder = args.output / ("EverLife-Qualification-" + session + suffix)
    folder.mkdir(parents=True)
    def cmd(*parts, timeout=30, check=True):
        p = subprocess.run([args.adb, *parts], capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=timeout)
        if check and p.returncode:
            raise RuntimeError(f"ADB {parts[0]}: {p.stderr.strip() or p.stdout.strip()}")
        return p.stdout
    serial = None
    tracked_pid = None
    marker = {}
    failure = None
    started = time.monotonic()
    def device(*parts, **kwargs):
        return cmd("-s", serial, *parts, **kwargs)
    def sample():
        with (folder/"device-samples.txt").open("a", encoding="utf-8") as out:
            out.write(f"=== elapsed={time.monotonic()-started:.1f} UTC={dt.datetime.now(dt.timezone.utc).isoformat()} ===\n")
            for parts in (("battery",), ("meminfo", PACKAGE), ("thermalservice",)):
                out.write(device("shell", "dumpsys", *parts)+"\n")
    try:
        devices = re.findall(r"^(\S+)\s+device\s*$", cmd("devices"), re.M)
        if len(devices) != 1:
            raise RuntimeError("Connect exactly one authorized Android device")
        serial = devices[0]
        if args.attach_session:
            device("shell", "test", "-d", f"{ROOT}/suites/{session}")
            (folder/"launch.txt").write_text("Attached to existing suite; no restart. Earlier telemetry unavailable.\n", encoding="utf-8")
            print("Attached to existing qualification: " + session, flush=True)
        else:
            if args.profile in ("relationships", "family", "alice", "nursery", "toddler"):
                wait_for_unlock(device, timeout=600 if args.profile == "toddler" else 120)
                started = time.monotonic()
            resolved = device("shell", "cmd", "package", "resolve-activity", "--brief",
                              "-a", "android.intent.action.MAIN",
                              "-c", "android.intent.category.LAUNCHER", "-p", PACKAGE)
            (folder/"resolve-activity.txt").write_text(resolved, encoding="utf-8")
            component = resolve_launcher(resolved)
            print("Resolved launcher: " + component, flush=True)
            launch = device("shell", "am", "start", "-W", "-S", "-n", component,
                            "-a", "android.intent.action.MAIN",
                            "-c", "android.intent.category.LAUNCHER",
                            "--es", "everlife_qualification", session)
            (folder/"launch.txt").write_text(launch, encoding="utf-8")
            if "Error" in launch or "Exception" in launch:
                raise RuntimeError("Launch failed: " + launch)
            print("Qualification started. Keep phone connected and foreground. " + ("About 2-3 minutes." if args.profile in ("interaction", "resident", "life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler") else "About 42 minutes."), flush=True)
        initial_pid = device("shell", "pidof", PACKAGE, check=False).strip()
        tracked_pid = initial_pid if re.fullmatch(r"[0-9]+", initial_pid) else None
        missing_process = 0
        timeout_seconds = 300 if args.profile in ("interaction", "resident", "life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler") else 3000
        while time.monotonic() - started < timeout_seconds:
            sample()
            raw = device("shell", "cat", f"{ROOT}/suites/{session}/result.json", check=False)
            if raw.lstrip().startswith("{"):
                marker = json.loads(raw)
                (folder/"suite-result.json").write_text(raw, encoding="utf-8")
                # Keep the existing immediate sample and collect a later one.
                # Coverage still requires a genuine post-end observation.
                sample_after_completion(sample)
                if args.profile in ("residential", "interaction", "resident", "life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
                    # Take an optional visual receipt only AFTER the measured workload.
                    try:
                        shot = subprocess.run([args.adb, "-s", serial, "exec-out", "screencap", "-p"],
                                              capture_output=True, timeout=15, check=True).stdout
                        if shot.startswith(b"\x89PNG\r\n\x1a\n"):
                            (folder/"residential-preview.png").write_bytes(shot)
                    except (OSError, subprocess.SubprocessError) as exc:
                        print("Optional screenshot unavailable: " + str(exc), flush=True)
                break
            if time.monotonic() - started > 60:
                pid = device("shell", "pidof", PACKAGE, check=False).strip()
                if re.fullmatch(r"[0-9]+", pid):
                    if tracked_pid is None:
                        tracked_pid = pid
                    elif tracked_pid != pid:
                        raise RuntimeError("EverLife process restarted unexpectedly")
                missing_process = 0 if re.fullmatch(r"[0-9 ]+", pid) else missing_process + 1
                if missing_process >= 2:
                    raise RuntimeError("EverLife process is no longer running")
            print(f"Collecting: {(time.monotonic()-started)/60:.1f} min", flush=True)
            time.sleep(10)
        if not marker:
            raise RuntimeError(f"No final marker within {timeout_seconds // 60} minutes")
    except (Exception, KeyboardInterrupt) as exc:
        failure = str(exc) or type(exc).__name__
        print("Stopped: " + failure, flush=True)
    finally:
        if serial:
            if failure:
                try:
                    (folder/"exit-info.txt").write_text(
                        device("shell", "dumpsys", "activity", "exit-info", PACKAGE, check=False),
                        encoding="utf-8")
                    if tracked_pid:
                        (folder/"unity-log.txt").write_text(
                            device("logcat", "-d", "--pid="+tracked_pid, "-s", "Unity", "AndroidRuntime", check=False),
                            encoding="utf-8")
                except Exception as exc:
                    print("Optional failure diagnostics unavailable: " + str(exc), flush=True)
            try:
                # Pull only named runs on completion; on interruption recover exported runs.
                target = folder/"reports"
                target.mkdir(exist_ok=True)
                ids = marker.get("runIds", [])
                if ids and all(re.fullmatch(r"[a-f0-9]{32}", x) for x in ids):
                    for rid in ids:
                        device("pull", f"{ROOT}/reports/{rid}", str(target/rid), timeout=120)
                else:
                    device("pull", ROOT+"/reports", str(target), timeout=120)
            except Exception as exc:
                failure = (failure or "") + "; pull: " + str(exc)
        archive = Path(shutil.make_archive(str(folder), "zip", folder))
        try:
            result = check_suite(marker, audit([archive])["runs"], session, args.revision, args.profile)
        except Exception as exc:
            result = {"result": "review_required", "issues": ["Evidence read: "+str(exc)]}
        if failure:
            result["result"] = "review_required"
            result["issues"].append(failure)
        (folder/"qualification-summary.json").write_text(
            json.dumps(result, indent=2, ensure_ascii=False), encoding="utf-8")
        shutil.make_archive(str(folder), "zip", folder)
        if args.profile in ("life", "autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
            for run in result.get("runs", []):
                metrics = run["analysis"]["overall"]
                if args.profile in ("nursery", "toddler"):
                    print(f"Pregnancy {run.get('pregnancyPassed')}, births {run.get('births')}, "
                          f"care {run.get('careCount')}/5, mask {run.get('careMask')}, "
                          f"save restored {run.get('nurseryRestored')}", flush=True)
                if args.profile == "toddler":
                    print(f"Toddler: birthdays {run.get('birthdays')}, walking {run.get('walking')}/3, "
                          f"blocks {run.get('building')}/3, restored {run.get('toddlerRestored')}", flush=True)
                mask = run.get("lifeMask")
                restored = (mask & 63).bit_count() if type(mask) is int else 0
                if args.profile in ("family", "alice", "nursery", "toddler"):
                    print(f"Family: engagement {run.get('engagementPassed')}, weddings {run.get('weddings')}, "
                          f"divorces {run.get('divorces')}, records {run.get('familyCount')}, "
                          f"restored {run.get('familyRestored')}, kinship guard {run.get('kinshipGuard')}", flush=True)
                if args.profile in ("relationships", "family", "alice", "nursery", "toddler"):
                    print(f"Friendship {run.get('friendshipA')}/{run.get('friendshipB')}, "
                          f"romance {run.get('romanceA')}/{run.get('romanceB')}, "
                          f"reconciled {run.get('conflictResolved')}", flush=True)
                if args.profile in ("household", "relationships", "family", "alice", "nursery", "toddler"):
                    print(f"Household: second resident {run.get('secondCompleted')} actions, "
                          f"handoffs {run.get('handoffs')}, conversations {run.get('conversations')}, "
                          f"clock drift {run.get('clockDrift')} min", flush=True)
                if args.profile in ("emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
                    print(f"Mood mask: {run.get('moodMask')}, health: {run.get('lowestHealth')} "
                          f"-> {run.get('finalHealth')}, odor cleared: {run.get('odorCleared')}", flush=True)
                if args.profile in ("autonomy", "emotions", "household", "relationships", "family", "alice", "nursery", "toddler"):
                    print(f"Autonomous actions: {run.get('autoCompleted')}, "
                          f"route failures: {run.get('routeFailures')}", flush=True)
                print(f"Life: needs {restored}/6, completed {run.get('lifeActions')}, "
                      f"minutes {run.get('lifeMinutes')}, FPS {metrics['averageFps']:.1f}, "
                      f"1% low {metrics['onePercentLowFps']:.1f}", flush=True)
            for issue in result["issues"]:
                print("Review: " + issue, flush=True)
        print("EVERLIFE_QUALIFICATION_" + result["result"].upper(), flush=True)
        print(str(archive), flush=True)
    return 0 if result["result"] == "automated_checks_passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
