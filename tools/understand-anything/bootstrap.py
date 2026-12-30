"""Opt-in, repository-local setup of the pinned Understand Anything skill."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
REMOTE = "https://github.com/KnowifyLab/Understand-Anything.git"
REVISION = "c52a8315e7e6df3c56cac6313a3d3dd9cbd7900a"
CHECKOUT = ROOT / ".everlife-tools" / "understand-anything"
PLUGIN = CHECKOUT / "understand-anything-plugin"
SKILL = ROOT / ".agents" / "skills" / "understand"
TARGET = PLUGIN / "skills" / "understand"
LOCK = "understand-anything-plugin/pnpm-lock.yaml"
RECEIPT = CHECKOUT.parent / "understand-anything-lock-repair.json"


def run(*args, cwd=ROOT, capture=False):
    result = subprocess.run([str(a) for a in args], cwd=cwd, check=True,
                            capture_output=capture, text=True)
    return result.stdout.strip() if capture else None


def lock_record():
    return {"revision": REVISION, "path": LOCK,
            "sha256": hashlib.sha256((CHECKOUT / LOCK).read_bytes()).hexdigest()}


def check_source(approve=False):
    if run("git", "rev-parse", "HEAD", cwd=CHECKOUT, capture=True) != REVISION:
        raise RuntimeError("Unexpected upstream revision; no automatic updates.")
    status = run("git", "status", "--porcelain", "--untracked-files=no",
                 cwd=CHECKOUT, capture=True)
    if not status:
        if approve:
            raise RuntimeError("No local lockfile repair to approve.")
        return
    # run() strips whitespace; accept only an unstaged M for the exact lockfile.
    # Verify that the index is unchanged separately to reject staged changes.
    staged = run("git", "diff", "--cached", "--name-only", cwd=CHECKOUT, capture=True)
    if status != "M " + LOCK or staged:
        raise RuntimeError("Changes other than the permitted lockfile repair; inspect checkout.")
    record = lock_record()
    if not approve:
        if not RECEIPT.is_file() or json.loads(RECEIPT.read_text(encoding="utf-8")) != record:
            raise RuntimeError("Unapproved lockfile repair. Inspect the diff, then use --approve-lockfile-repair.")


def verify(approve=False):
    check_source(approve)
    run("node", PLUGIN / "scripts" / "check-core-build.mjs", cwd=PLUGIN)
    if approve:
        RECEIPT.write_text(json.dumps(lock_record(), indent=2) + "\n", encoding="utf-8")
        print("Explicit local lockfile repair recorded; subsequent edits will be rejected.")


def is_link(path):
    return path.is_symlink() or getattr(path, "is_junction", lambda: False)()


def check_skill(path, target):
    return is_link(path) and path.resolve() == target.resolve()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", action="store_true")
    parser.add_argument("--approve-lockfile-repair", action="store_true",
                        help="Record the exact locally repaired lockfile after official core check")
    args = parser.parse_args()
    if not (ROOT / "ProjectSettings" / "ProjectVersion.txt").is_file():
        parser.error("EverLife Unity project not found")
    if args.install and args.approve_lockfile_repair:
        parser.error("Install and repair approval are separate operations")
    if not args.install and not (CHECKOUT / ".git").is_dir():
        print("Understand Anything: not installed. Use --install explicitly.")
        return 1
    for executable in ("git", "node", "pnpm"):
        if not shutil.which(executable):
            parser.error(f"Missing {executable}; Node >= 22 and pnpm >= 10 required")
    if int(run("node", "--version", capture=True).lstrip("v").split(".")[0]) < 22:
        parser.error("Node >= 22 required")
    pnpm = shutil.which("pnpm")
    if int(run(pnpm, "--version", capture=True).split(".")[0]) < 10:
        parser.error("pnpm >= 10 required")
    if args.install:
        if is_link(SKILL) or SKILL.exists():
            if not check_skill(SKILL, TARGET):
                parser.error("Existing skill is unrelated; will not overwrite it")
        if not CHECKOUT.exists():
            CHECKOUT.parent.mkdir(parents=True, exist_ok=True)
            run("git", "clone", "--no-checkout", REMOTE, CHECKOUT)
            run("git", "checkout", "--detach", REVISION, cwd=CHECKOUT)
        check_source()
        run(pnpm, "install", "--frozen-lockfile", cwd=PLUGIN)
        run(pnpm, "--filter", "@understand-anything/core", "build", cwd=PLUGIN)
        verify()
        if not is_link(SKILL):
            SKILL.parent.mkdir(parents=True, exist_ok=True)
            SKILL.symlink_to(TARGET, target_is_directory=True)
    if args.approve_lockfile_repair:
        verify(approve=True)
    verify()
    if not check_skill(SKILL, TARGET):
        raise RuntimeError("Skill link missing; rerun --install")
    print("UNDERSTAND_ANYTHING_READY: restart Codex and use $understand --language ru --no-auto-update")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, subprocess.CalledProcessError, RuntimeError, ValueError) as exc:
        print(f"Understand Anything not ready: {exc}", file=sys.stderr)
        sys.exit(1)
