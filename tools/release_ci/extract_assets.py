#!/usr/bin/env python3
import shutil,sys,zipfile
from pathlib import Path
target=Path(sys.argv[2]).resolve();target.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(sys.argv[1]) as z:
 for n in z.namelist():
  if n.startswith("assets/") and not n.endswith("/"):
   p=(target/n[7:]).resolve()
   if not p.is_relative_to(target):raise ValueError("APK assets path traversal")
   p.parent.mkdir(parents=True,exist_ok=True)
   with z.open(n) as f,p.open("wb") as o:shutil.copyfileobj(f,o)
