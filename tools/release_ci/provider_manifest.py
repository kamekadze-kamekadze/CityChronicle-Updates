#!/usr/bin/env python3
"""Repair Godot 4.7.2's unconditional provider-authority rewrite before signing.

Only AndroidX InitializationProvider's authority changes. FileProvider,
permissions, metadata, Android components, package and code remain untouched.
No keys, and no modifications to any already signed APK.
"""
from __future__ import annotations
import argparse
import copy
import os
import re
import shutil
import struct
import tempfile
import zipfile
from pathlib import Path

PACKAGE = "org.citychronicle.firstday"
FILE_AUTH = PACKAGE + ".fileprovider"
STARTUP_AUTH = PACKAGE + ".androidx-startup"
FILE_NAME = "androidx.core.content.FileProvider"
STARTUP_NAME = "androidx.startup.InitializationProvider"
ANDROID_NS = "http://schemas.android.com/apk/res/android"
MISSING = 0xFFFFFFFF


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def chunks(xml):
    require(len(xml) >= 8, "short manifest")
    tag, header, length = struct.unpack_from("<HHI", xml)
    require(tag == 3 and header == 8 and length == len(xml), "invalid manifest header")
    pos = header
    while pos < len(xml):
        require(pos + 8 <= len(xml), "truncated chunk")
        kind, size_header, size = struct.unpack_from("<HHI", xml, pos)
        require(8 <= size_header <= size <= len(xml) - pos and size % 4 == 0, "invalid chunk")
        yield kind, size_header, pos, xml[pos:pos+size]
        pos += size


def decode_length(data, pos, utf8):
    width = 1 if utf8 else 2
    flag = 1 << (width * 8 - 1)
    n = int.from_bytes(data[pos:pos+width], "little")
    pos += width
    if n & flag:
        n = ((n & (flag-1)) << (width*8)) | int.from_bytes(data[pos:pos+width], "little")
        pos += width
    return n, pos


def read_pool(c, h):
    require(h == 28, "unsupported string pool header")
    n, styles, flags, start, style_start = struct.unpack_from("<5I", c, 8)
    require(styles == 0 and style_start == 0, "styled manifest pool unsupported")
    # Standard exporter pool; fail closed instead of guessing on a new format.
    require(start == h + 4*n and start <= len(c), "unexpected string pool layout")
    require(flags in (0, 0x100), "unsupported string pool flags")
    utf8 = bool(flags & 0x100)
    strings, encoded = [], []
    for i in range(n):
        offset = start + struct.unpack_from("<I", c, h+4*i)[0]
        require(start <= offset < len(c), "invalid string offset")
        chars, p = decode_length(c, offset, utf8)
        if utf8:
            size, p = decode_length(c, p, True)
            require(p+size < len(c) and c[p+size] == 0, "invalid UTF-8 string")
            value = c[p:p+size].decode("utf-8")
            end = p+size+1
        else:
            size = 2*chars
            require(p+size+2 <= len(c) and c[p+size:p+size+2] == b"\0\0", "invalid UTF-16 string")
            value = c[p:p+size].decode("utf-16le")
            end = p+size+2
        strings.append(value)
        encoded.append(c[offset:end])
    return strings, encoded, flags


def inspect(xml):
    strings, enc, flags = None, None, None
    pool_pos, pool_size = None, None
    elements = []
    for tag, header, pos, c in chunks(xml):
        if tag == 1:
            require(strings is None, "multiple string pools")
            strings, enc, flags = read_pool(c, header)
            pool_pos, pool_size = pos, len(c)
        if tag != 0x102:
            continue
        require(strings is not None, "element precedes pool")
        _, name, start, stride, count = struct.unpack_from("<IIHHH", c, header)
        require(name < len(strings) and stride >= 20 and header+start+stride*count <= len(c), "bad attribute bounds")
        attrs = {}
        for i in range(count):
            ns, name_i, raw, value_size, reserved, dtype, data = struct.unpack_from("<IIIHBBI", c, header+start+i*stride)
            require(value_size == 8 and reserved == 0 and name_i < len(strings), "invalid attribute")
            namespace = None if ns == MISSING else strings[ns]
            key = (namespace, strings[name_i])
            require(key not in attrs, "duplicate XML attribute")
            if dtype == 3:
                require(data < len(strings), "invalid string reference")
                value = strings[data]
            elif dtype == 0x12:
                value = bool(data)
            else:
                value = data
            attrs[key] = (value, raw, dtype, data)
        elements.append((strings[name], attrs))
    require(strings is not None, "missing pool")
    return strings, enc, flags, pool_pos, pool_size, elements


def attr(attrs, key, namespace=ANDROID_NS):
    return attrs.get((namespace,key), (None,None,None,None))[0]


def provider_rows(elements):
    manifests = [attrs for name,attrs in elements if name == "manifest"]
    require(len(manifests)==1 and attr(manifests[0],"package",None)==PACKAGE, "unexpected package")
    providers = [(attr(a,"name"),attr(a,"authorities"),a) for name,a in elements if name=="provider"]
    file = [r for r in providers if r[0]==FILE_NAME]
    startup = [r for r in providers if r[0]==STARTUP_NAME]
    require(len(file)==1 and len(startup)==1, "expected distinct FileProvider and AndroidX startup provider")
    require(file[0][1]==FILE_AUTH and attr(file[0][2],"exported") is False and attr(file[0][2],"grantUriPermissions") is True, "FileProvider URI grant declaration changed")
    require(attr(startup[0][2],"exported") is False,"startup provider must remain private")
    require(any(name=="uses-permission" and attr(a,"name")=="android.permission.REQUEST_INSTALL_PACKAGES" for name,a in elements),"install permission missing")
    return providers, file[0], startup[0]


def verify(xml):
    _,_,_,_,_,elements=inspect(xml)
    providers,_,startup=provider_rows(elements)
    require(startup[1]==STARTUP_AUTH,"AndroidX startup authority not distinct")
    authorities=[value for _,auth,_ in providers for value in (auth or "").split(";")]
    require(all(authorities) and len(set(authorities))==len(authorities),"duplicate provider authority")
    return providers


def rewrite(xml):
    strings, encoded, flags, pool_pos, pool_size, elements = inspect(xml)
    _, file, startup = provider_rows(elements)
    if startup[1]==STARTUP_AUTH:
        verify(xml)
        return xml
    require(startup[1]==FILE_AUTH,"unknown startup authority")
    _,raw,dtype,index=startup[2][(ANDROID_NS,"authorities")]
    _,fraw,ftype,findex=file[2][(ANDROID_NS,"authorities")]
    require(dtype==3 and ftype==3 and raw==index and fraw==findex and index!=findex,"provider strings are aliased or unexpected")
    uses=[(name,key) for name,attrs in elements for key,(_,r,t,v) in attrs.items() if r==index or t==3 and v==index]
    require(uses==[("provider",(ANDROID_NS,"authorities"))],"startup string reused by another attribute")
    # The known Godot export represents the two authorities as separate
    # indices. Replace only the startup index; preserve every other byte-string.
    if flags & 0x100:
        v=STARTUP_AUTH.encode("utf-8")
        require(len(v)<128,"unexpected UTF-8 length")
        encoded[index]=bytes([len(STARTUP_AUTH),len(v)])+v+b"\0"
    else:
        v=STARTUP_AUTH.encode("utf-16le")
        encoded[index]=struct.pack("<H",len(v)//2)+v+b"\0\0"
    offsets=[]
    text=bytearray()
    for item in encoded:
        offsets.append(len(text))
        text.extend(item)
    while len(text)%4:text.append(0)
    start=28+4*len(offsets)
    pool=struct.pack("<HHI5I",1,28,start+len(text),len(offsets),0,flags,start,0)
    pool += struct.pack("<"+"I"*len(offsets),*offsets)+text
    changed=bytearray(xml[:pool_pos]+pool+xml[pool_pos+pool_size:])
    struct.pack_into("<I",changed,4,len(changed))
    fixed=bytes(changed)
    new_strings,_,_,_,_,new_elements=inspect(fixed)
    require(new_strings==[STARTUP_AUTH if i==index else v for i,v in enumerate(strings)],"unexpected XML string modifications")
    # Check semantic identity of every other attribute and byte-level identity
    # of all non-string-pool chunks; no component or permission changes.
    require([(t,c) for t,h,p,c in chunks(xml) if t!=1]==[(t,c) for t,h,p,c in chunks(fixed) if t!=1],"non-pool manifest data modified")
    verify(fixed)
    return fixed


def patch_unsigned(apk: Path):
    with zipfile.ZipFile(apk) as z:
        require(len(set(z.namelist()))==len(z.namelist()),"duplicate ZIP entries")
        with apk.open("rb") as f:
            f.seek(max(0,z.start_dir-16))
            require(f.read(16)!=b"APK Sig Block 42","refuse signed APK")
        require(not any(re.fullmatch(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)",n,re.I) for n in z.namelist()),"refuse JAR-signed APK")
        original=z.read("AndroidManifest.xml")
        fixed=rewrite(original)
        if fixed==original:
            print("PASS FileProvider and AndroidX startup already distinct")
            return
        fd,temp=tempfile.mkstemp(prefix="provider-",suffix=".apk",dir=apk.parent)
        os.close(fd)
        try:
            with zipfile.ZipFile(temp,"w") as out:
                out.comment=z.comment
                for info in z.infolist():
                    member=copy.copy(info) # zipfile mutates output metadata
                    if info.filename=="AndroidManifest.xml":
                        out.writestr(member,fixed)
                    elif info.is_dir():
                        out.writestr(member,b"")
                    else:
                        with z.open(info) as reader,out.open(member,"w") as writer:
                            shutil.copyfileobj(reader,writer,1024*1024)
            with zipfile.ZipFile(temp) as out:
                require(out.namelist()==z.namelist(),"APK entries changed")
                verify(out.read("AndroidManifest.xml"))
                # Exact unchanged member CRC/size for all non-manifest files.
                for a,b in zip(z.infolist(),out.infolist()):
                    if a.filename!="AndroidManifest.xml":
                        require(a.CRC==b.CRC and a.file_size==b.file_size and a.compress_type==b.compress_type,"unrelated APK entry changed")
            os.replace(temp,apk)
        finally:
            if os.path.exists(temp):os.unlink(temp)
    print("PASS repaired duplicate AndroidX startup authority before signing; APK entries preserved")


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("apk",type=Path)
    p.add_argument("--check",action="store_true")
    a=p.parse_args()
    if a.check:
        with zipfile.ZipFile(a.apk) as z:verify(z.read("AndroidManifest.xml"))
        print("PASS unique provider authorities and installer permission")
    else:
        patch_unsigned(a.apk)
