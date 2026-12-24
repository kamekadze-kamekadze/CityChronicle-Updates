"""Dependency-free native PNG diagnostic comparison; NEVER visual acceptance."""
import argparse, hashlib, json, struct, zlib, math
from pathlib import Path
PNG=b"\x89PNG\r\n\x1a\n"
TICKS={"first_cafe":321,"bus_approach":2388,"bus_arrival":2917,"day_park":3176}
def need(v,n):
    if not v:raise ValueError(n)
def paeth(a,b,c):
    p=a+b-c;pa=abs(p-a);pb=abs(p-b);pc=abs(p-c)
    return a if pa<=pb and pa<=pc else b if pb<=pc else c
def read_png(path):
    data=path.read_bytes();need(data.startswith(PNG),"bad png")
    pos=8;chunks=[];meta={}
    while pos+12<=len(data):
        n=struct.unpack_from(">I",data,pos)[0];typ=data[pos+4:pos+8];raw=data[pos+8:pos+8+n]
        need(zlib.crc32(typ+raw)&0xffffffff==struct.unpack_from(">I",data,pos+8+n)[0],"png crc mismatch")
        pos+=12+n
        if typ==b"IHDR":w,h,depth,color,compression,filtering,interlace=struct.unpack(">IIBBBBB",raw)
        elif typ==b"IDAT":chunks.append(raw)
        elif typ in (b"sRGB",b"gAMA",b"cHRM",b"iCCP"):meta[typ.decode()]=hashlib.sha256(raw).hexdigest()
        elif typ==b"IEND":break
    need((w,h)==(2712,1220) and depth==8 and color in (2,6) and not compression and not filtering and not interlace,"unsupported/native png")
    raw=zlib.decompress(b"".join(chunks));channels=3 if color==2 else 4;stride=w*channels
    need(len(raw)==h*(stride+1),"wrong png payload")
    prev=bytearray(stride);rgb=bytearray(w*h*3)
    for y in range(h):
        at=y*(stride+1);kind=raw[at];row=bytearray(raw[at+1:at+1+stride])
        if kind==1:
            for j in range(channels,stride):row[j]=(row[j]+row[j-channels])&255
        elif kind==2:
            for j in range(stride):row[j]=(row[j]+prev[j])&255
        elif kind==3:
            for j in range(stride):row[j]=(row[j]+((row[j-channels] if j>=channels else 0)+prev[j])//2)&255
        elif kind==4:
            for j in range(stride):row[j]=(row[j]+paeth(row[j-channels] if j>=channels else 0,prev[j],prev[j-channels] if j>=channels else 0))&255
        else:need(kind==0,"unknown png filter")
        if channels==3:rgb[y*w*3:(y+1)*w*3]=row
        else:
            out=memoryview(rgb)[y*w*3:(y+1)*w*3]
            for c in range(3):out[c::3]=row[c::4]
        prev=row
    return rgb,meta
def write_png(path,data):
    w,h=2712,1220
    def chunk(t,p):return struct.pack(">I",len(p))+t+p+struct.pack(">I",zlib.crc32(t+p)&0xffffffff)
    raw=b"".join(b"\x00"+data[y*w*3:(y+1)*w*3] for y in range(h))
    path.write_bytes(PNG+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(raw,4))+chunk(b"IEND",b""))
def compare(a,b,path):
    lookup=[x/255/12.92 if x/255<=.04045 else ((x/255+.055)/1.055)**2.4 for x in range(256)]
    d=bytearray(abs(x-y) for x,y in zip(a,b));n=len(d);hist=[0]*256
    for v in d:hist[v]+=1
    acc=0;p95=0
    for i,c in enumerate(hist):
        acc+=c
        if acc>=math.ceil(.95*n):p95=i;break
    # Raw absolute difference map, unamplified. Digital values are not radiometric proof.
    write_png(path,d)
    return dict(meanAbsoluteCodeValue=sum(i*c for i,c in enumerate(hist))/n,p95AbsoluteCodeValue=p95,
      rmseCodeValue=(sum(i*i*c for i,c in enumerate(hist))/n)**.5,
      nominalSrgbLinearMAE=sum(abs(lookup[x]-lookup[y]) for x,y in zip(a,b))/n,
      exactPixelFraction=sum(a[j:j+3]==b[j:j+3] for j in range(0,n,3))/(n/3))
if __name__=="__main__":
    ap=argparse.ArgumentParser();ap.add_argument("reference",type=Path);ap.add_argument("gamma",type=Path);ap.add_argument("linear",type=Path);ap.add_argument("output",type=Path);args=ap.parse_args()
    m=json.loads((args.reference/"godot-reference.json").read_text(encoding="utf-8"))
    need(m.get("renderMethod")=="mobile" and m.get("driver")=="vulkan" and m.get("scaling")==1.0,"wrong reference renderer")
    refs={int(f["tick"]):f for f in m["frames"]}
    args.output.mkdir(exist_ok=False)
    report={"scope":"same captured pose desktop Vulkan digital-image mismatch only; not visual fidelity, physical Android or performance acceptance","assumption":"PNG code values treated as nominal display sRGB; no calibrated display or shared tone mapping, Gamma series only diagnostic","results":[]}
    for segment,tick in TICKS.items():
        row=refs[tick];need(row["target"].get("cameraActiveVerified") is True and row["target"].get("cameraTransformVerified") is True,"reference active camera not verified")
        a_path=args.reference/row["png"];need(hashlib.sha256(a_path.read_bytes()).hexdigest()==row["sha256"],"reference PNG hash mismatch")
        a,ma=read_png(a_path)
        for tag,folder in [("gamma",args.gamma),("linear",args.linear)]:
            b_path=folder/f"{segment}-{tick}.png";meta=json.loads(b_path.with_suffix(".json").read_text(encoding="utf-8"));need(meta["tick"]==tick and meta["width"]==2712 and meta["height"]==1220 and meta["graphSamples"]==4,"Unity pose/target metadata mismatch")
            b,mb=read_png(b_path);result=compare(a,b,args.output/f"{segment}-{tag}-absolute-error.png")
            report["results"].append(dict(segment=segment,tick=tick,unitySetup=tag,referencePngMeta=ma,unityPngMeta=mb,**result))
            (args.output/"comparison.json").write_text(json.dumps(report,indent=2))
