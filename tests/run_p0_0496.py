#!/usr/bin/env python3
"""Run P0 diagnostics sequentially in isolated XDG directories.

Usage: python3 tests/run_p0_0496.py /absolute/path/to/Godot --output /tmp/cc-p0-results
Import the unchanged src using Godot 4.7.2 first (see docs/evidence/p0-0496/README.md).
This runner never exports an APK or uses the user's save. All wall-clock results are headless.
"""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BASE = "f26bf72a1bbe7196fbb36dcb94c475a7cb58021f"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("godot", type=Path)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--only", choices=["all", "world", "npc", "save"], default="all")
    args = p.parse_args()
    godot = args.godot.resolve()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise SystemExit("Output directory must be empty (new run)")
    # Check source identity relative to the audited release when available.
    checked = subprocess.run(["git", "diff", "--exit-code", BASE, "--", "src"], cwd=ROOT, capture_output=True, text=True)
    if checked.returncode:
        raise SystemExit("Production source differs from audited release, or base commit unavailable")
    untracked = subprocess.check_output(["git", "ls-files", "--others", "--exclude-standard", "--", "src"], cwd=ROOT, text=True).splitlines()
    # Fresh Godot import may generate UID sidecars; no extra scripts or resources are allowed.
    generated_uid = {f"src/{name}.gd.uid" for name in ("navigation_base_0492", "npc_static_route_catalog_0494", "viewport_disable_3d_0492", "world_presentation_0494")}
    if set(untracked) - generated_uid:
        raise SystemExit(f"Unexpected files in production source: {set(untracked) - generated_uid}")
    with tempfile.TemporaryDirectory(prefix="cc-p0-env-") as env_dir:
        env = dict(os.environ, XDG_DATA_HOME=env_dir, XDG_CACHE_HOME=env_dir, XDG_CONFIG_HOME=env_dir)
        version = subprocess.check_output([str(godot), "--version"], env=env, text=True).strip()
    if not version.startswith("4.7.2."):
        raise SystemExit(f"Expected Godot 4.7.2, found {version}")
    metadata = {"base_commit": BASE, "engine": version, "environment": "software headless; synthetic data; no physical Android", "world_frames": 1000, "world_repeats": 3}
    (out / "metadata.json").write_text(json.dumps(metadata, indent=2) + "\n")
    common = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "src")]

    def run(name, script, prefix, *, flags=(), extra=None, cli=(), timeout=240):
        with tempfile.TemporaryDirectory(prefix=prefix) as data:
            home = Path(data)
            for folder in ["cache", "config", "data"]:
                (home / folder).mkdir()
            env = dict(os.environ, XDG_CACHE_HOME=str(home / "cache"), XDG_CONFIG_HOME=str(home / "config"), XDG_DATA_HOME=str(home / "data"))
            env.update(extra or {})
            result = subprocess.run(common + list(flags) + ["--script", str(ROOT / "tests" / script)] + list(cli), env=env, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout)
        (out / f"{name}.log").write_text(result.stdout)
        if result.returncode or any(x in result.stdout for x in ["SCRIPT ERROR", "Parse Error", "P0_SAVE_FAIL", "FAIL "]):
            raise RuntimeError(f"{name}: failed, exit {result.returncode}; see log")
        print(f"EXIT_OK {name}", flush=True)
        return result.stdout

    if args.only in ("all", "save"):
        for i in range(3):
            log = run(f"guest-{i+1}", "save_new_guest_contention_p0.gd", "cc-p0-save-")
            rows = [json.loads(x.split(" ", 1)[1]) for x in log.splitlines() if x.startswith("P0_SAVE_NEW_GUEST ")]
            if len(rows) != 1 or not rows[0]["durable"]:
                raise RuntimeError("New guest diagnostic missing durable result")
            print(f"PASS guest-{i+1}", flush=True)
        for name, script, prefix, sentinel in [
            ("autosave-backup", "autosave_backup_contention_0496.gd", "cc496-backup-", "BACKUP_DEFERRED_0496"),
            ("save-command", "save_command_contention_0491.gd", "cc491-contention-", "PASS 0491"),
            ("domestic-commit", "domestic_commit_0494.gd", "cc494-domestic-", "PASS 0494"),
        ]:
            if sentinel not in run(name, script, prefix):
                raise RuntimeError(f"{name}: expected completion sentinel not found")
            print(f"PASS {name}", flush=True)
    if args.only in ("all", "world"):
        for i in range(3):
            output = out / f"world-{i+1}.json"
            log = run(f"world-{i+1}", "world_bench_0494.gd", "cc-p0-world-", flags=("--fixed-fps", "60"), extra={"CC494_SCENARIO": "full", "CC494_FRAMES": "1000", "CC494_OUTPUT": str(output)}, cli=("--", "--city-graphics-candidate-049"))
            record = json.loads(output.read_text())
            if ("WORLD_BENCH_0494 full frames=1000" not in log or record["scenario"] != "full" or record["sample_count"] != 1000 or record["residents"] != 176 or len(record["samples"]) != 1000 or record["display"] != "headless" or not record["engine"].startswith("4.7.2") or not record["features"].get("professional_city_active", False)):
                raise RuntimeError("World bench sample count, population or renderer mismatch")
            print(f"PASS world-{i+1}", flush=True)
    if args.only in ("all", "npc"):
        log = run("npc-scale", "host_population_scale_0496.gd", "cc496-host-scale-", cli=("--", "--city-graphics-candidate-049"), timeout=360)
        rows = [json.loads(x.split(" ", 1)[1]) for x in log.splitlines() if x.startswith("HOST_SCALE_0496 ")]
        expected = {(count, rep) for count in [176, 200, 352, 880, 1760, 4400, 8800, 10000] for rep in range(3)}
        if len(rows) != 24 or {(r["count"], r["repeat"]) for r in rows} != expected or "HOST_SCALE_0496_COMPLETE count=24" not in log:
            raise RuntimeError("Incomplete NPC sample matrix")
        for row in rows:
            valid = row["count"] <= 200
            if len(row["host_step_us"]) != 6 or len(row["projection"]) != 3 or row["actual_disk_roundtrip"] != valid or row["valid_save"] != valid:
                raise RuntimeError("NPC sample or save acceptance mismatch")
        (out / "npc-scale.json").write_text(json.dumps(rows, indent=2) + "\n")
        print("PASS npc-scale", flush=True)
    print("P0_DIAGNOSTICS_COMPLETE", args.only, flush=True)


if __name__ == "__main__":
    main()
