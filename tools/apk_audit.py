#!/usr/bin/env python3
"""Audit Android ARM64 packaging without modifying, signing or installing an APK."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct
import zipfile


PAGE_16K = 16384
ANDROID_NS = "http://schemas.android.com/apk/res/android"


def digest(stream):
    h = hashlib.sha256()
    for block in iter(lambda: stream.read(1 << 20), b""):
        h.update(block)
    return h.hexdigest()


def manifest_attrs(blob):
    """Read selected literal attributes from compiled Android XML (AXML)."""
    strings = []
    attributes = {}
    kind, head_size, end = struct.unpack_from("<HHI", blob)
    if kind != 3 or end != len(blob):
        raise ValueError("Expected an exact compiled Android XML document")

    def string_at(index):
        return None if index == 0xFFFFFFFF else strings[index]

    def consume_length(data, offset, wide):
        fmt = "<H" if wide else "<B"
        size = 2 if wide else 1
        flag = 0x8000 if wide else 0x80
        n, = struct.unpack_from(fmt, data, offset)
        offset += size
        if n & flag:
            more, = struct.unpack_from(fmt, data, offset)
            n = ((n & (flag - 1)) << (8 * size)) | more
            offset += size
        return n, offset

    pos = head_size
    while pos < end:
        tag, header, length = struct.unpack_from("<HHI", blob, pos)
        if not (8 <= header <= length <= end - pos):
            raise ValueError("Malformed AXML chunk")
        chunk = blob[pos:pos+length]
        if tag == 1:
            count, _, flags, start, _ = struct.unpack_from("<5I", chunk, 8)
            utf8 = bool(flags & 0x100)
            for i in range(count):
                offset = start + struct.unpack_from("<I", chunk, header+4*i)[0]
                n, offset = consume_length(chunk, offset, not utf8)
                if utf8:
                    n, offset = consume_length(chunk, offset, False)
                size = n if utf8 else n*2
                strings.append(chunk[offset:offset + size].decode("utf-8" if utf8 else "utf-16-le"))
        if tag == 0x102:
            _, index, start, attr_size, count = struct.unpack_from("<IIHHH", chunk, header)
            element = string_at(index)
            if element in {"manifest", "application", "uses-sdk"} and element not in attributes:
                attr = {}
                for i in range(count):
                    j = header + start + i*attr_size
                    ns, name, raw, _, _, dtype, data = struct.unpack_from("<IIIHBBI", chunk, j)
                    namespace = string_at(ns)
                    key = string_at(name)
                    if namespace == ANDROID_NS:
                        key = "android:" + key
                    elif namespace is not None:
                        continue
                    value = (bool(data) if dtype == 0x12 else
                             int(data) if dtype in (0x10, 0x11) else
                             string_at(data) if dtype == 3 else
                             string_at(raw))
                    attr[key] = value
                attributes[element] = attr
        pos += length
    if "manifest" not in attributes or "application" not in attributes:
        raise ValueError("Missing manifest / application tag")
    return attributes


def elf_load_segments(blob):
    if blob[:7] != b"\x7fELF\x02\x01\x01":
        raise ValueError("Expected little-endian ELF64")
    machine, = struct.unpack_from("<H", blob, 18)
    phoff, = struct.unpack_from("<Q", blob, 32)
    item_size, count = struct.unpack_from("<HH", blob, 54)
    if machine != 183 or item_size < 56 or count == 0 or phoff+item_size*count > len(blob):
        raise ValueError("Not a well-formed ARM64 shared library")
    result = []
    for offset in range(phoff, phoff+item_size*count, item_size):
        kind, _, file_off, memory_addr, _, _, _, align = struct.unpack_from("<II6Q", blob, offset)
        if kind == 1:
            result.append((file_off, memory_addr, align))
    if not result:
        raise ValueError("ELF has no PT_LOAD")
    return result


def bucket(name):
    if name.startswith("lib/"):
        return "native"
    if name.startswith("assets/"):
        return "assets"
    if name.startswith("res/") or name == "resources.arsc":
        return "android_resources"
    if name.startswith("classes") and name.endswith(".dex"):
        return "dex"
    return "other"


def inspect(apk):
    errors = []
    with apk.open("rb") as f, zipfile.ZipFile(apk) as archive:
        manifest = manifest_attrs(archive.read("AndroidManifest.xml"))
        package = manifest["manifest"].get("package")
        version = manifest["manifest"].get("android:versionName")
        code = manifest["manifest"].get("android:versionCode")
        extract = manifest["application"].get("android:extractNativeLibs")
        if extract not in (None, True, False):
            errors.append("extractNativeLibs is not a literal boolean")
        libs, groups, entries = {}, {}, {}
        for info in archive.infolist():
            name = info.filename
            if info.is_dir():
                continue
            if name in entries:
                errors.append("duplicate entry " + name)
            part = groups.setdefault(bucket(name), {"entries": 0, "zip_bytes": 0, "unpacked_bytes": 0})
            part["entries"] += 1
            part["zip_bytes"] += info.compress_size
            part["unpacked_bytes"] += info.file_size
            with archive.open(info) as entry:
                entries[name] = digest(entry)
            f.seek(info.header_offset)
            header = f.read(30)
            if header[:4] != b"PK\x03\x04":
                raise ValueError(f"Bad local ZIP header: {name}")
            payload = info.header_offset + 30 + sum(struct.unpack_from("<HH", header, 26))
            if info.compress_type == zipfile.ZIP_STORED and payload % 4:
                errors.append("unaligned stored ZIP entry " + name)
            if name.startswith("lib/"):
                if len(name.split("/")) != 3 or not name.startswith("lib/arm64-v8a/") or not name.endswith(".so"):
                    errors.append("unexpected native entry " + name)
                    continue
                segments = elf_load_segments(archive.read(info))
                alignment = [a for _, _, a in segments]
                if any(a < PAGE_16K or a & (a - 1) or (v - o) % a for o, v, a in segments):
                    errors.append("native ELF LOAD is not 16 KiB-compatible: " + name)
                if info.compress_type == zipfile.ZIP_STORED and payload % PAGE_16K:
                    errors.append("unaligned stored native library " + name)
                elif info.compress_type == zipfile.ZIP_DEFLATED and extract is False:
                    errors.append("compressed native library cannot be extracted: " + name)
                elif info.compress_type not in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED):
                    errors.append("unexpected native compression mode " + name)
                libs[name] = dict(method="DEFLATED" if info.compress_type == zipfile.ZIP_DEFLATED else
                                  "STORED" if info.compress_type == zipfile.ZIP_STORED else str(info.compress_type),
                                  zip_bytes=info.compress_size, unpacked_bytes=info.file_size,
                                  payload_offset=payload, load_alignments=alignment,
                                  sha256=entries[name])
        if package != "org.citychronicle.firstday":
            errors.append("unexpected package " + str(package))
        required = {"lib/arm64-v8a/libc++_shared.so", "lib/arm64-v8a/libgodot_android.so"}
        if not required.issubset(libs):
            errors.append("missing required runtime libraries")
        f.seek(0)
        sha = digest(f)
    length = apk.stat().st_size
    return dict(name=apk.name, bytes=length, sha256=sha, package=package, version=version, code=code,
                extract_native_libs=extract, extraction_effective=extract is not False,
                minimum_sdk=manifest.get("uses-sdk", {}).get("android:minSdkVersion"),
                categories=groups, zip_overhead=length-sum(g["zip_bytes"] for g in groups.values()),
                libraries=libs, errors=errors, _entries=entries)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apks", type=Path, nargs="+")
    parser.add_argument("--require-compressed", action="store_true")
    parser.add_argument("--expect-version")
    parser.add_argument("--expect-code", type=int)
    parser.add_argument("--require-same-content", action="store_true",
                        help="Every decompressed ZIP entry must match two APKs being compared")
    args = parser.parse_args()
    results = [inspect(apk) for apk in args.apks]
    comparison = {}
    if len(results) == 2:
        a, b = (r["_entries"] for r in results)
        comparison = dict(added=sorted(b.keys()-a.keys()), removed=sorted(a.keys()-b.keys()),
                          changed=sorted(n for n in a.keys() & b.keys() if a[n] != b[n]))
    for r in results:
        del r["_entries"]
        if args.require_compressed and any(x["method"] != "DEFLATED" for x in r["libraries"].values()):
            r["errors"].append("the compact APK requires every native library to use DEFLATE")
        if args.expect_version is not None and r["version"] != args.expect_version:
            r["errors"].append("versionName does not match")
        if args.expect_code is not None and r["code"] != args.expect_code:
            r["errors"].append("versionCode does not match")
    print(json.dumps(dict(apks=results, comparison=comparison), sort_keys=True, ensure_ascii=False, indent=2))
    same = len(results) == 2 and not any(comparison.values())
    return int(any(r["errors"] for r in results) or (args.require_same_content and not same))


if __name__ == "__main__":
    raise SystemExit(main())
