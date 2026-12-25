"""Opt-in, isolated development-tool installation; never launches a rewrite."""
import argparse
import pathlib
import shutil
import subprocess
import sys
import venv

ROOT = pathlib.Path(__file__).resolve().parents[2]
ENV = ROOT / ".everlife-tools" / "nanolize"
BIN = ENV / ("Scripts" if sys.platform == "win32" else "bin")
PYTHON = BIN / ("python.exe" if sys.platform == "win32" else "python")
CLI = BIN / ("nanolize.exe" if sys.platform == "win32" else "nanolize")
REQUIREMENTS = pathlib.Path(__file__).with_name("requirements.txt")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", action="store_true", help="Explicitly install the pinned package")
    args = parser.parse_args()
    if not args.install:
        print(f"Nanolize: {'installed (executable present)' if CLI.is_file() else 'not installed'}")
        print(f"CLI: {CLI}")
        print("To install explicitly: python tools/nanolize/bootstrap.py --install")
        return 0

    if sys.version_info < (3, 11) or not shutil.which("git"):
        parser.error("Installation requires Python 3.11+ and Git")
    if not (ROOT / "ProjectSettings" / "ProjectVersion.txt").is_file():
        parser.error("Run from the EverLife repository")
    if not PYTHON.is_file():
        venv.EnvBuilder(with_pip=True).create(ENV)
    subprocess.run([str(PYTHON), "-m", "pip", "install", "-r", str(REQUIREMENTS)], check=True)
    subprocess.run([str(CLI), "--version"], check=True)
    print(f"Ready for opt-in use: {CLI}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
