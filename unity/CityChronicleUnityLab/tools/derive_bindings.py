"""Derive a candidate from real geometry receipts and matching trace; NEVER self-approve mappings."""
import argparse, hashlib, json
from pathlib import Path
from gate import CONTROL, need, header
def sha(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def derive(root):
    info=json.loads((root/"header.json").read_text());header(info)
    need(info.get("geometryExportRequested") is True,"capture does not include geometry")
    rigs={r["id"]:r for r in json.loads((root/"rigs.json").read_text())}
    req={"horizon":"horizon","cafe":"cafe"}; actor={};used={};placements={}
    for line in (root/"frames.jsonl").open():
        f=json.loads(line);placements["horizon"]=f["horizonWorld"]
        if f["cafeVisible"]:placements["cafe"]=f["cafeWorld"]
        for a in f["actors"]:
            k=a["binding"];req[k]="actor";actor[k]=a["rig"];placements.setdefault(k,a["world"])
        for v in f["vehicles"]:
            k=v["id"];req[k]="vehicle";placements.setdefault(k,v["world"]);used.setdefault(k,set()).update(x["indexPath"] for x in v["parts"])
        for c in f["cells"]:
            used.setdefault("horizon",set()).update(p["indexPath"] for p in c["farParts"])
            if c["level"]<2:
                k=c["binding"];req[k]="cell";placements.setdefault(k,c["world"]);used.setdefault(k,set()).update(p["indexPath"] for p in c["shells"])
    assets=[];work=[]
    for p in sorted((root/"geometry").glob("*.json")):
        s=json.loads(p.read_text());k=s["rootId"]
        need(s["sourceCommit"]==CONTROL and s["control"]=="stream" and (root/s["glb"]).is_file() and sha(root/s["glb"])==s["sha256"],"geometry receipt mismatch "+k)
        if k not in req:continue
        by={n["path"]:n for n in s["nodes"]};parts=[dict(indexPath=q,nodePath="@name:"+by[q]["gltfNode"]) for q in sorted(used.get(k,set()))]
        a=dict(id=k,role=req[k],path=s["glb"],sha256=s["sha256"],sidecar=p.relative_to(root).as_posix(),sidecarSha256=sha(p),parts=parts,placement=placements[k])
        a["initiallyHidden"]=["@name:"+n["gltfNode"] for n in s["nodes"] if not n.get("visible",True) and n["path"]!="." and n.get("gltfIndices")]
        a["rendererSettings"]=[dict(nodePath="@name:"+n["gltfNode"],layers=n["layers"],castsShadows=n["castsShadows"]) for n in s["nodes"] if n["class"]=="MeshInstance3D" and n.get("gltfIndices") and "layers" in n and "castsShadows" in n]
        a["instanceGroups"]=[]
        for n in s["nodes"]:
            if not n.get("instances"):continue
            a["instanceGroups"].append(dict(parentPath="@name:"+n["gltfNode"],instancePaths=["@name:"+v["gltfNode"] for v in n["instances"]],layers=n["layers"],castsShadows=n["castsShadows"],visibilityRange=n["visibilityRange"],hasCustomData=any("color" in v or "custom" in v for v in n["instances"])))
        if k in actor:
            a["rig"]=actor[k];r=rigs[a["rig"]];roots=[n for i,n in enumerate(r["names"]) if r["parents"][i]<0];need(len(roots)==1,"unsupported non-single-root rig")
            a["bonePaths"]=["@name:"+n for n in r["names"]];a["skeletonPath"]="@parent:"+roots[0]
        assets.append(a)
        if s.get("adapterRequirements"):work.append({"id":k,"requirements":s["adapterRequirements"]})
    need(set(req)=={o["id"] for o in assets},"incomplete captured geometry: "+str(set(req)-{o["id"] for o in assets}))
    return dict(schema="city050-unity-bindings-v1",sourceCommit=CONTROL,scope="render-only",handedness="mirrorX",tracePath="frames.jsonl",traceSha256=sha(root/"frames.jsonl"),
         headerPath="header.json",headerSha256=sha(root/"header.json"),rigsPath="rigs.json",rigsSha256=sha(root/"rigs.json"),
         dependencies=[],skyPath="",volumePath="",mappingReview="",mappingReviewSha256="",objects=assets),work
if __name__=="__main__":
    ap=argparse.ArgumentParser();ap.add_argument("root",type=Path);a=ap.parse_args();b,w=derive(a.root)
    for n,data in [("bindings.candidate.json",b),("adapter-worklist.json",w)]:
        p=a.root/n;need(not p.exists(),"existing "+n);p.write_text(json.dumps(data,indent=2))
    print("Candidate bindings generated; not visually accepted or build-ready.")
