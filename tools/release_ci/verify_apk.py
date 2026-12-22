#!/usr/bin/env python3
"""Validate the Android package; never execute APK contents in signing job."""
import argparse, hashlib, json, os, re, struct, subprocess, zipfile
from pathlib import Path
from provider_manifest import verify as verify_providers, FILE_AUTH, STARTUP_AUTH

CERT="be96e96c08205be0be69260e998b3d82ad2ad9cfebf200840ead7ab94e366a63"
def require(ok, msg):
    if not ok: raise ValueError(msg)
def digest(path):
    with open(path,"rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def check(apk, version, code, sdk, signed, source_commit=None):
    require(0<apk.stat().st_size<2**31,"APK size outside update limit")
    badging=subprocess.run([str(sdk/"aapt"),"dump","badging",str(apk)],capture_output=True,text=True)
    # Some aapt builds warn about android:required. Require the authoritative package line.
    require(re.search(r"^package: name='org\.citychronicle\.firstday' versionCode='"+str(code)+r"' versionName='"+re.escape(version)+r"'",badging.stdout,re.M),"Wrong package/version")
    with zipfile.ZipFile(apk) as z:
        verify_providers(z.read("AndroidManifest.xml"))
        # Independently decode the rewritten binary XML with the official SDK.
        xmltree=subprocess.check_output([str(sdk/"aapt"),"dump","xmltree",str(apk),"AndroidManifest.xml"],text=True)
        authorities=[line for line in xmltree.splitlines() if "A: android:authorities(" in line]
        require(sum(("\""+FILE_AUTH+"\"") in line for line in authorities)==1 and sum(("\""+STARTUP_AUTH+"\"") in line for line in authorities)==1,"AAPT rejected distinct provider authorities")
        print("PASS distinct Android provider authorities and install permission (AXML + AAPT)")
        names=z.namelist()
        require(len(names)==len(set(names)),"Duplicate ZIP entries")
        for n in names:
            require(not n.startswith("/") and ".." not in Path(n).parts,"Unsafe archive path")
            require(not n.lower().endswith((".p12",".jks",".keystore",".key",".env")) and "release-secrets" not in n.lower(),"Potential secret inside APK")
        libs=[n for n in names if n.startswith("lib/") and n.endswith(".so")]
        require(libs and all(n.startswith("lib/arm64-v8a/") for n in libs),"Expected ARM64-only libraries")
        require(any(n.endswith("/libgodot_android.so") for n in libs),"Godot native library missing")
        for n in libs:
            d=z.read(n);require(d[:6]==b"\x7fELF\x02\x01" and struct.unpack_from("<H",d,18)[0]==183,"Not ARM64 ELF")
            off=struct.unpack_from("<Q",d,32)[0];size,count=struct.unpack_from("<HH",d,54)
            align=[struct.unpack_from("<Q",d,off+i*size+48)[0] for i in range(count) if struct.unpack_from("<I",d,off+i*size)[0]==1]
            require(align and all(x>=16384 for x in align),"16KiB ELF alignment failed")
        require("assets/project.binary" in names,"Godot project missing")
        require(b"city_graphics_049_candidate" in z.read("assets/project.binary") and b"city_graphics_049_split" not in z.read("assets/project.binary"),"Wrong production feature")
        if code>=82:
            require("assets/build_identity.json" in names, "Build identity missing")
            ident=json.loads(z.read("assets/build_identity.json"))
            require(ident.get("version")==version and ident.get("version_code")==code and re.fullmatch(r"[0-9a-f]{40}", ident.get("source_commit","")) and re.fullmatch(r"[0-9]+",ident.get("ci_run","")), "Invalid build identity")
            require(source_commit is None or ident["source_commit"]==source_commit, "Wrong source commit in APK")
    if signed:
        s=subprocess.check_output([str(sdk/"apksigner"),"verify","--verbose","--print-certs",str(apk)],text=True)
        require(f"certificate SHA-256 digest: {CERT}" in s and "Verified using v2 scheme (APK Signature Scheme v2): true" in s,"Wrong certificate or signature")
        subprocess.run([str(sdk/"zipalign"),"-c","-P","16","4",str(apk)],check=True)
    print(f"PASS package {version}/{code}, ARM64 ELF 16KiB, signed={signed}, bytes={apk.stat().st_size}, SHA-256={digest(apk)}")
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("apk",type=Path);p.add_argument("version");p.add_argument("code",type=int)
    p.add_argument("--signed",action="store_true");p.add_argument("--sdk",type=Path,default=Path(os.environ["ANDROID_HOME"])/"build-tools/36.0.0")
    p.add_argument("--source-commit");a=p.parse_args();check(a.apk,a.version,a.code,a.sdk,a.signed,a.source_commit)
