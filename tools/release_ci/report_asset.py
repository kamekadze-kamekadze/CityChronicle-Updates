#!/usr/bin/env python3
"""Stage a reviewed offline engineering HTML without executing it."""
import argparse
import re
import shutil
from pathlib import Path

LIMIT = 50 * 1024 * 1024

def stage(root: Path, version: str, dest: Path) -> None:
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){2,3}", version):
        raise ValueError("Invalid version")
    root = root.resolve()
    rel = Path("docs/releases") / f"CityChronicle-{version}-report.html"
    path = root / rel
    if any((root / Path(*rel.parts[:i])).is_symlink() for i in range(1, len(rel.parts)+1)):
        raise ValueError("Engineering report symlink forbidden")
    if not path.is_file() or not 0 < path.stat().st_size <= LIMIT:
        raise ValueError(f"Missing or oversized reviewed report: {rel}")
    with path.open("rb") as f:
        prefix = f.read(4096).lower()
    if b"<!doctype html" not in prefix and b"<html" not in prefix:
        raise ValueError("Expected offline HTML document")
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(path, dest)
    print(f"Staged reviewed versioned report, {dest.stat().st_size} bytes")

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("root", type=Path)
    p.add_argument("version")
    p.add_argument("dest", type=Path)
    a = p.parse_args()
    stage(a.root, a.version, a.dest)
