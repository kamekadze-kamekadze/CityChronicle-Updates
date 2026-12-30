"""Opt-in, repository-local setup of the pinned Understand Anything skill."""
import argparse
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


def run(*args, cwd=ROOT, capture=False):
    result = subprocess.run([str(a) for a in args], cwd=cwd, check=True,
                            capture_output=capture, text=True)
    return result.stdout.strip() if capture else None


def verify():
    if run("git", "rev-parse", "HEAD", cwd=CHECKOUT, capture=True) != REVISION:
        raise RuntimeError("Unexpected upstream revision; no automatic updates.")
    if run("git", "status", "--porcelain", "--untracked-files=no",
           cwd=CHECKOUT, capture=True):
        raise RuntimeError("Tracked upstream files modified; inspect checkout.")
    run("node", PLUGIN / "scripts" / "check-core-build.mjs", cwd=PLUGIN)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    if not (ROOT / "ProjectSettings" / "ProjectVersion.txt").is_file():
        parser.error("EverLife Unity project not found")
    if not args.install and not (CHECKOUT / ".git").is_dir():
        print("Understand Anything: not installed. Use --install explicitly.")
        return 0
    for executable in ("git", "node", "pnpm"):
        if not shutil.which(executable):
            parser.error(f"Missing {executable}; Node >= 22 and pnpm >= 10 required")
    if int(run("node", "--version", capture=True).lstrip("v").split(".")[0]) < 22:
        parser.error("Node >= 22 required")
    pnpm = shutil.which("pnpm")
    if int(run(pnpm, "--version", capture=True).split(".")[0]) < 10:
        parser.error("pnpm >= 10 required")
    if args.install:
        if SKILL.is_symlink() or SKILL.exists():
            if not SKILL.is_symlink() or SKILL.resolve() != TARGET:
                parser.error("Existing skill is unrelated; will not overwrite it")
        if not CHECKOUT.exists():
            CHECKOUT.parent.mkdir(parents=True, exist_ok=True)
            run("git", "clone", "--no-checkout", REMOTE, CHECKOUT)
            run("git", "checkout", "--detach", REVISION, cwd=CHECKOUT)
        if run("git", "rev-parse", "HEAD", cwd=CHECKOUT, capture=True) != REVISION:
            parser.error("Unexpected checkout; inspect it, do not reset automatically")
        if run("git", "status", "--porcelain", "--untracked-files=no",
               cwd=CHECKOUT, capture=True):
            parser.error("Tracked upstream files modified; inspect checkout")
        run(pnpm, "install", "--frozen-lockfile", cwd=PLUGIN)
        run(pnpm, "--filter", "@understand-anything/core", "build", cwd=PLUGIN)
        verify()
        if not SKILL.is_symlink():
            SKILL.parent.mkdir(parents=True, exist_ok=True)
            SKILL.symlink_to(TARGET, target_is_directory=True)
    verify()
    if not SKILL.is_symlink() or SKILL.resolve() != TARGET:
        raise RuntimeError("Skill link missing; rerun --install")
    print("UNDERSTAND_ANYTHING_READY: restart Codex and use $understand --language ru --no-auto-update")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, subprocess.CalledProcessError, RuntimeError, ValueError) as exc:
        print(f"Understand Anything not ready: {exc}", file=sys.stderr)
        sys.exit(1)
