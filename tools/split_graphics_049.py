#!/usr/bin/env python3
"""Split only original city assets out of an unsigned Godot Android export.
The output APK MUST be zipaligned and signed after this step. Never pass an
already published or signed APK; this does not change the user-data directory.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tempfile
from zipfile import ZipFile, ZipInfo, ZIP_STORED

PREFIX = "assets/assets/city_original_049/"
PACK = "CityChronicle-0.4.9-Graphics.pck"
DESCRIPTOR = "assets/graphics_pack_049.json"
MAX_APK = 100 * 1024**2
ALLOWED = {".glb", ".png", ".jpg", ".jpeg", ".json", ".res", ".scn", ".import", ".remap", ".ctex", ".stex", ".mesh"}

def inventory(z: ZipFile) -> set[str]:
    names = set(z.namelist())
    if len(names) != len(z.namelist()):
        raise ValueError("Duplicate ZIP entries")
    selected = {n for n in names if n.startswith(PREFIX) and not n.endswith("/")}
    if not selected:
        raise ValueError("No original city assets")
    for n in list(selected):
        path = PurePosixPath(n)
        if ".." in path.parts or path.suffix not in ALLOWED:
            raise ValueError(f"Unexpected city package entry: {n}")
        if n.endswith((".import", ".remap")):
            data = z.read(n).decode("utf-8").rstrip("\0")
            for target in re.findall(r'^path(?:\.[A-Za-z0-9_]+)?\s*=\s*"res://([^"]+)"', data, re.M):
                if ".." in PurePosixPath(target).parts or not target.startswith(".godot/imported/") or PurePosixPath(target).suffix not in ALLOWED:
                    raise ValueError(f"Unexpected import mapping: {target}")
                mapped = "assets/" + target
                if mapped not in names:
                    raise ValueError(f"Missing import mapping: {mapped}")
                selected.add(mapped)
    # An import target referenced by a non-moved remap stays in the base APK
    # and is not duplicated in the PCK. All city remap paths still resolve.
    for n in names - selected:
        if n.startswith("assets/") and n.endswith((".import", ".remap")):
            data = z.read(n).decode("utf-8").rstrip("\0")
            for target in re.findall(r'^path(?:\.[A-Za-z0-9_]+)?\s*=\s*"res://([^"]+)"', data, re.M):
                mapped = "assets/" + target
                if mapped.startswith("assets/.godot/imported/"):
                    selected.discard(mapped)
    return selected

def digest(path: Path) -> str:
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def split(apk: Path, out: Path, godot: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    pack = out / PACK
    base = out / "CityChronicle-unsigned-bridge.apk"
    with ZipFile(apk) as z, tempfile.TemporaryDirectory(dir=out) as tmp:
        if DESCRIPTOR in z.namelist():
            raise ValueError("Already split")
        if b"city_graphics_049_split" not in z.read("assets/project.binary"):
            raise ValueError("Export must include city_graphics_049_split feature")
        selected = inventory(z)
        stage = Path(tmp)
        mapping = {}
        for name in sorted(selected):
            path = stage / name
            path.parent.mkdir(parents=True, exist_ok=True)
            with z.open(name) as source, path.open("wb") as dest:
                shutil.copyfileobj(source, dest)
            mapping["res://" + name.removeprefix("assets/")] = str(path.resolve())
        job = stage / "job.json"
        job.write_text(json.dumps(mapping), encoding="utf-8")
        script = Path(__file__).with_name("pack_exported_assets_049.gd").resolve()
        subprocess.run([str(godot.resolve()), "--headless", "--script", str(script), "--", str(pack.resolve()), str(job.resolve())], check=True, cwd=stage)
        descriptor = {"name": PACK, "size": pack.stat().st_size, "sha256": digest(pack)}
        if descriptor["size"] > 512 * 1024**2:
            raise ValueError("Graphics pack too large for client")
        with ZipFile(base, "w", allowZip64=False) as dst:
            for item in z.infolist():
                if item.filename not in selected:
                    with z.open(item) as src, dst.open(item, "w") as target:
                        shutil.copyfileobj(src, target)
            dst.writestr(DESCRIPTOR, json.dumps(descriptor, separators=(",", ":")), compress_type=ZIP_STORED)
        if base.stat().st_size >= MAX_APK - 2 * 1024**2:
            raise ValueError(f"Bridge APK over size budget before signing: {base.stat().st_size}")
        report={"base_bytes":base.stat().st_size,"pack":descriptor,"moved_files":len(selected),"moved":sorted(selected)}
        (out / "split-inventory.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
        print(f"Bridge bytes={base.stat().st_size}, pack bytes={descriptor['size']}, moved {len(selected)} files")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--apk", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--godot", required=True, type=Path)
    args = parser.parse_args()
    split(args.apk.resolve(), args.out.resolve(), args.godot.resolve())
