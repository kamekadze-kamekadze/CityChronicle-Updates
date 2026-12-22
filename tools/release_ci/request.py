#!/usr/bin/env python3
"""Strictly validate release request; no shell evaluation, no arbitrary URLs."""
import json, re, sys
from pathlib import Path

def load_request(path):
    req=json.loads(Path(path).read_text(encoding="utf-8"))
    if not isinstance(req,dict) or set(req)!={"mode","commit","version","code"}:
        raise ValueError("Request must contain mode, commit, version, code only")
    if req["mode"] not in ("verify","release"): raise ValueError("Unknown mode")
    if not isinstance(req["commit"],str) or not re.fullmatch("[0-9a-f]{40}",req["commit"]): raise ValueError("Require full lowercase commit SHA")
    if not isinstance(req["version"],str) or not re.fullmatch(r"[0-9]+(?:\.[0-9]+){2,3}",req["version"]): raise ValueError("Invalid version")
    if type(req["code"]) is not int or not 79<=req["code"]<=2147483647: raise ValueError("Invalid Android version code")
    return req

if __name__=="__main__":
    d=load_request(sys.argv[1])
    print(json.dumps(d,separators=(",",":")))
