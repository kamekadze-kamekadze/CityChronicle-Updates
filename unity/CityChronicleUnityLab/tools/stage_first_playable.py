"""Stage private District050 fixtures without touching production. Never downloads assets."""
import argparse
import gzip
import hashlib
import json
import shutil
from pathlib import Path

TRACE = "8829dd4f1613a2c495557cdf8ba7fb571db0d4d5e3c86167cc01d90dcfd0cc26"
CONTROL = "3b5d9c4846e669707ceda636c38cb2a28fdb6f9e"
def digest(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for c in iter(lambda:f.read(1024*1024),b""):
            h.update(c)
    return h.hexdigest()

def safe(root, path):
    p=(root/path).resolve()
    if not p.is_relative_to(root): raise ValueError("input escapes capture")
    return p

# Private Alpha 2 comparison only. Keep this separate from the 426-frame source gate.
RECOVERED_MANIFEST = "0226f2ea32afc2c913fe71f2c14e9121c4e2bc952af55c50717256d1960fcd65"
RECOVERED_FRAMES = "ee41753b3224b13d0f30dce12416faef72dda373f2857a48ab6e8eaab9dc139b"

def stage(root,project):
    root=root.resolve()
    dest=project.resolve()/"Assets/LabImportProbe"; dest.mkdir(exist_ok=True)
    inputs=dest/"FirstPlayableInputs"; inputs.mkdir(exist_ok=True)
    bindings=root/"bindings.candidate.json"
    data=json.loads(bindings.read_bytes()); assert data["sourceCommit"]==CONTROL and len(data["objects"])==158
    recovered=data.get("scope")=="render-only-recovered-alpha2"
    if recovered:
        if digest(bindings)!=RECOVERED_MANIFEST or digest(root/"frames.bytes")!=RECOVERED_FRAMES:
            raise ValueError("Unrecognized Alpha 2 reconstruction")
        if digest(root.parent/"exact-labels-472/labels.json")!="27502b9d29660fb32117fab8a2558233ef979e8413575ed86ea5a5db1466ae8f":
            raise ValueError("Unexpected label bundle")
    for o in data["objects"]:
        src=safe(root,o["path"]); target=dest/src.name
        if digest(src)!=o["sha256"] or digest(safe(root,o["sidecar"]))!=o["sidecarSha256"]:
            raise ValueError("Model or receipt mismatch: "+o["id"])
        if not target.exists(): shutil.copyfile(src,target)
        elif digest(target)!=o["sha256"]: raise ValueError(f"unexpected existing GLB: {target}")
    for src,target,expected in ((bindings,"bindings.json",digest(bindings)),(safe(root,data["headerPath"]),"header.json",data["headerSha256"]),(safe(root,data["rigsPath"]),"rigs.json",data["rigsSha256"])):
        if digest(src)!=expected: raise ValueError("Input mismatch: "+target)
        shutil.copyfile(src,inputs/target)
    if recovered:
        shutil.copyfile(root/"frames.bytes",inputs/"frames.bytes")
        return {"control":CONTROL,"storedFrames":116,"reconstructed":True,"rendererParity":False}
    trace=root/"frames.jsonl"; assert digest(trace)==TRACE
    edges={0,17,18,83,84,100,101,245,246,305,306,425}; n=0
    with trace.open("rb") as f, (inputs/"frames.bytes").open("wb") as out, gzip.GzipFile(filename="",mode="wb",compresslevel=3,mtime=0,fileobj=out) as gz:
        for i,line in enumerate(f):
            if i%4==0 or i in edges: gz.write(line); n+=1
    assert n==116 and i==425
    return {"control":CONTROL,"fullFrames":i+1,"storedFrames":n,"originalModels":len(data["objects"]),"sourceTraceSha256":TRACE}
if __name__=="__main__":
    ap=argparse.ArgumentParser();ap.add_argument("capture",type=Path);ap.add_argument("project",type=Path);a=ap.parse_args()
    print(json.dumps(stage(a.capture,a.project),indent=2))

