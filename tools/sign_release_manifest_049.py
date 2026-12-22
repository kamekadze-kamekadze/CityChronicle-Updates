#!/usr/bin/env python3
"""Create a signed manifest for a verified APK, without accessing GitHub.
Use a password file with private permissions; do not log or commit it.
"""
import argparse
import base64
import hashlib
import json
import re
import subprocess
from pathlib import Path

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--apk", required=True, type=Path)
    p.add_argument("--version", required=True)
    p.add_argument("--code", required=True, type=int)
    p.add_argument("--delivery", choices=["raw","github_release"], required=True)
    p.add_argument("--key", required=True, type=Path)
    p.add_argument("--password-file", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    a=p.parse_args()
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){2,3}",a.version) or a.code <= 0:
        p.error("invalid version/code")
    if a.delivery == "raw" and a.code != 78:
        p.error("raw is reserved for the transition to code 78")
    if a.delivery == "github_release" and a.code <= 78:
        p.error("old updater cannot retrieve Release assets; deliver code 78 first")
    size=a.apk.stat().st_size
    if not 0 < size <= (100*1024**2 if a.delivery=="raw" else 2147483647):
        p.error("APK exceeds delivery limit")
    with a.apk.open("rb") as fp:
        sha=hashlib.file_digest(fp,"sha256").hexdigest()
    payload={"code":a.code,"version":a.version,"sha256":sha,"size":size}
    if a.delivery == "github_release":
        payload["delivery"]="github_release"
    message=json.dumps(payload,separators=(",",":")).encode()
    private=subprocess.check_output(["openssl","pkcs12","-in",str(a.key),"-passin",f"file:{a.password_file}","-nocerts","-nodes"],stderr=subprocess.DEVNULL)
    # Send converted key via a pipe, data via private temporary message file.
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        msg=Path(tmp)/"message"
        msg.write_bytes(message)
        signature=subprocess.check_output(["openssl","dgst","-sha256","-sign","/dev/stdin",str(msg)],input=private)
    del private
    a.output.write_text(json.dumps({"message":message.decode(),"signature":base64.b64encode(signature).decode()},separators=(",",":"))+"\n",encoding="utf-8")
    print("Signed metadata:",payload)
if __name__=="__main__":
    main()
