#!/usr/bin/env python3
"""Fetch verified previous public APK by signed-channel metadata (no credential)."""
import hashlib,json,re,subprocess,sys
from pathlib import Path
main=Path(sys.argv[1]); out=Path(sys.argv[2])
meta=json.loads(json.loads((main/"update-v2.json").read_text())["message"])
if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){2,3}",meta["version"]) or meta["delivery"]!="github_release":raise ValueError("Previous v2 invalid")
url=f'https://github.com/kamekadze-kamekadze/CityChronicle-Updates/releases/download/v{meta["version"]}/CityChronicle.apk'
subprocess.run(["curl","-fLsS","--retry","3",url,"-o",str(out)],check=True)
with out.open("rb") as f: sha=hashlib.file_digest(f,"sha256").hexdigest()
if sha!=meta["sha256"] or out.stat().st_size!=meta["size"]:raise ValueError("Old public APK wrong checksum")
print(f"Verified official previous release {meta['version']}")
