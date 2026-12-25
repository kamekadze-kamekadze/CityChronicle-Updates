"""Derive a per-GLB signed-by-content image alias index; no decoding/resampling."""
import hashlib, json, struct, sys
from pathlib import Path
def collect(src):
    rows=[]
    for p in sorted(src.glob("*.glb")):
        raw=p.read_bytes()
        assert raw[:4]==b"glTF"
        size,tag=struct.unpack_from("<II",raw,12); assert tag==0x4e4f534a
        j=json.loads(raw[20:20+size]);start=28+size
        for i,image in enumerate(j.get("images",[])):
            view=j["bufferViews"][image["bufferView"]]; at=start+view.get("byteOffset",0)
            blob=raw[at:at+view["byteLength"]]; assert blob.startswith(b"\x89PNG\r\n\x1a\n") and len(blob)==view["byteLength"]
            w,h=struct.unpack_from(">II",blob,16)
            rows.append(dict(file=p.name,name=image.get("name") or "image_"+str(i),sha=hashlib.sha256(blob).hexdigest(),width=w,height=h))
    return rows
if __name__=="__main__":
    r=collect(Path(sys.argv[1]));Path(sys.argv[2]).write_text(json.dumps({"rows":r}),encoding="utf8");print(len(r),len(set(x["sha"] for x in r)))

