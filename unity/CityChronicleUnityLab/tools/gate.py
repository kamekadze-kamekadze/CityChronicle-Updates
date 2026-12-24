"""Read-only parity gate + stage immutable inputs into the private Unity project."""
import argparse, gzip, hashlib, json, math, re, shutil, sys
from pathlib import Path, PurePosixPath
CONTROL="3b5d9c4846e669707ceda636c38cb2a28fdb6f9e"
def need(condition, msg):
    if not condition: raise ValueError(msg)
def checked_file(root, rel, digest):
    p=PurePosixPath(rel)
    need(not p.is_absolute() and ".." not in p.parts and "\\" not in rel and bool(p.parts),"not a relative input path")
    f=(root/p).resolve()
    need(f.is_relative_to(root.resolve()) and f.is_file(),f"missing input: {rel}")
    with f.open("rb") as s: h=hashlib.file_digest(s,"sha256").hexdigest()
    need(re.fullmatch(r"[a-f0-9]{64}",digest) and h==digest,f"digest mismatch: {rel}")
    return f
def header(h):
    expected=dict(schema="district050-render-replay-v1",sourceCommit=CONTROL,variant="stream",fixedHz=60,width=2712,height=1220)
    for k,v in expected.items(): need(h.get(k)==v,"incorrect header."+k)
def matrix(m):
    need(isinstance(m,list) and len(m)==16 and all(type(x) in (int,float) and math.isfinite(x) for x in m) and m[12:]==[0,0,0,1],"invalid transform")
def order(prev,f):
    need(int(f["tick"])>int(prev["tick"]) and float(f["t"])>float(prev["t"]), "non-monotonic tick/time")
def phases(seen):
    need({"park_day","cafe_day","bus_day"}.issubset(seen), "missing park/cafe/bus day frames")
def unique(records,key):
    keys=[r[key] for r in records];need(len(keys)==len(set(keys)),"duplicate "+key)
def clip_coverage(names,first_visibility):
    need({"first_cafe","bus_approach","bus_arrival","day_park"}.issubset(names),"missing named rendering clip")
    need(first_visibility,"missing first cafe visibility transition")
def payloads(value):
    if isinstance(value,dict):
        for v in value.values():yield from payloads(v)
    elif isinstance(value,list):
        for v in value:yield from payloads(v)
    elif isinstance(value,str) and value.startswith(("textures/","meshdata/")):yield value
def raw_map(nodes):
    hidden=[];renderers=[];groups=[]
    for n in nodes:
        path="@name:"+n["gltfNode"]
        if not n.get("visible",True) and n["path"]!="." and n.get("gltfIndices"):hidden.append(path)
        if n["class"]=="MeshInstance3D" and n.get("gltfIndices"):
            need("layers" in n and "castsShadows" in n,"missing source renderer masks")
            renderers.append(dict(nodePath=path,layers=n["layers"],castsShadows=n["castsShadows"]))
        if n.get("instances"):
            groups.append(dict(parentPath=path,instancePaths=["@name:"+v["gltfNode"] for v in n["instances"]],
              layers=n["layers"],castsShadows=n["castsShadows"],visibilityRange=n["visibilityRange"],hasCustomData=any("color" in v or "custom" in v for v in n["instances"])))
    return dict(initiallyHidden=hidden,rendererSettings=renderers,instanceGroups=groups)
def verify_raw(nodes,asset):
    for k,v in raw_map(nodes).items():need(k in asset and asset[k]==v,"mismatched raw mapping: "+k)
def structural(report,expected):
    need(report.get("structuralPass") is True,"source geometry structural checks did not pass")
    ids=[row[0] for row in report["objects"]]
    need(len(ids)==len(set(ids)) and set(ids)==set(expected),"source geometry coverage mismatch")
def verify_exact_labels(root, review, paths, object_ids):
    receipt=review.get("exactLabels")
    need(isinstance(receipt,dict) and receipt.get("path") in paths and paths[receipt["path"]]==receipt.get("sha256"),"missing reviewed exact label bundle dependency")
    rel=receipt["path"]
    bundle=json.loads(checked_file(root,rel,receipt["sha256"]).read_text(encoding="utf-8"))
    need(bundle.get("schema")=="citychronicle.labels/1" and bundle.get("sourceControl")==CONTROL and bundle.get("exactEngine") is True and bundle.get("structuralPass") is True and bundle.get("calibrationOnly") is False and bundle.get("fontMSDF") is False and bundle.get("engineHash","").startswith("ed1daf0bf"),"wrong exact label source")
    labels=bundle.get("labels",[])
    need(len(labels)==17 and sum(len(l.get("surfaces",[])) for l in labels)==33,"wrong original label/layer coverage")
    unique([dict(key=(l["id"],l["path"],l["gltfNode"])) for l in labels],"key")
    need(all(l["id"] in object_ids for l in labels),"label bind root missing")
    for label in labels:
        for surface in label["surfaces"]:
            atlas=surface["atlas"]
            need(re.fullmatch(r"atlas/[a-f0-9]{64}\.png",atlas) is not None,"invalid exact atlas path")
            path=str(PurePosixPath(rel).parent/PurePosixPath(atlas))
            digest=PurePosixPath(atlas).stem
            need(paths.get(path)==digest,"missing reviewed label atlas dependency "+path)
            checked_file(root,path,digest)
    return bundle

def inputs(root):
    mf=root/"bindings.json"
    need(mf.is_file(),"missing reviewed bindings.json; cannot build a substitute district")
    b=json.loads(mf.read_text(encoding="utf-8")); need(b["schema"]=="city050-unity-bindings-v1" and b["sourceCommit"]==CONTROL,"invalid binding identity")
    need(b["handedness"]=="mirrorX" and b["scope"]=="render-only","wrong coordinate space or scope")
    # Review evidence identifies source -> Unity translations (not a claim of visual/hardware parity).
    paths={}
    def add(path,sha):
        f=checked_file(root,path,sha); need(path not in paths or paths[path]==sha,"conflicting hashes");paths[path]=sha;return f
    trace=add(b["tracePath"],b["traceSha256"])
    h=json.loads(add(b["headerPath"],b["headerSha256"]).read_text(encoding="utf-8")); header(h)
    rigs={r["id"]:r for r in json.loads(add(b["rigsPath"],b["rigsSha256"]).read_text(encoding="utf-8"))}
    need(h.get("logicalResidents")==100 and h.get("performanceMeasurement") is False,"wrong capture scope/resident fixture")
    need(h.get("geometryExportRequested") is True,"capture must include matching geometry")
    assets={a["id"]:a for a in b["objects"]};need(len(assets)==len(b["objects"])>0,"missing/duplicate geometry")
    unused=b["unreferencedReceipts"];unique(unused,"id");not_drawn={r["id"] for r in unused}
    need(not (not_drawn & set(assets)),"ambiguous unused/input binding")
    for r in unused:
        rec=json.loads(add(r["sidecar"],r["sidecarSha256"]).read_text(encoding="utf-8"));need(rec["rootId"]==r["id"] and rec["sourceCommit"]==CONTROL and bool(r["reason"]),"invalid extra source receipt");add(rec["glb"],rec["sha256"])
    structural(json.loads(add("geometry-validation.json",b["geometryValidationSha256"]).read_text(encoding="utf-8")),set(assets)|not_drawn)
    required_adapters=set()
    for a in assets.values():
        need(a["path"].endswith((".glb",".prefab")),"expected imported GLB or reviewed prefab")
        add(a["path"],a["sha256"]); sc=json.loads(add(a["sidecar"],a["sidecarSha256"]).read_text(encoding="utf-8"))
        need(sc["schema"]=="citychronicle.geometry/1" and sc["sourceCommit"]==CONTROL and sc["control"]=="stream" and sc["rootId"]==a["id"],"mismatched source geometry receipt")
        add(sc["glb"],sc["sha256"])
        need("meshStreams" in sc,"missing Godot LOD and shadow-stream receipt")
        required_adapters.update(sc["adapterRequirements"])
        # Raw GLB must restore authored MultiMesh grouping, not draw expanded tree leaves one-by-one.
        if a["path"].endswith(".glb"):
            verify_raw(sc["nodes"],a)
        for relative in set(payloads([sc["meshStreams"],sc["textures"]])):
            if relative not in paths:add(relative,Path(relative).stem)
        need(a["role"] in {"horizon","cafe","actor","vehicle","cell"},"unknown geometry role")
        matrix(a["placement"])
    need({"horizon","cafe","actor","vehicle","cell"}.issubset({a["role"] for a in assets.values()}),"incomplete geometry coverage")
    for dep in b["dependencies"]: add(dep["path"],dep["sha256"])
    review=json.loads(add(b["mappingReview"],b["mappingReviewSha256"]).read_text(encoding="utf-8"))
    for k in ("materials","water","lights","labels","lod","rigs","sky","colorManagement","projection","geometry"):
        need(isinstance(review.get(k),str) and len(review[k].strip())>10 and not review[k].lower().startswith(("todo","pending","missing")),f"missing reviewed {k} mapping")
    for adapter in required_adapters:
        receipt=review.get("adapterEvidence",{}).get(adapter,{})
        need(receipt.get("path") in paths and paths[receipt["path"]]==receipt.get("sha256"),"missing reviewed adapter evidence "+adapter)
    need(review.get("unresolved")==[],"unresolved parity objects; refusing build")
    verify_exact_labels(root,review,paths,set(assets))
    seen=set(); prev=None; keys=set();first_visibility=False;counts={}
    for line in trace.open(encoding="utf-8"):
        f=json.loads(line)
        need(math.isclose(f["t"],f["tick"]/60,abs_tol=0.000002),"simulation time mismatch")
        need(sum(bool(a["inFrustum"]) for a in f["actors"] if a["id"]!="player")==f["visibleNPC"],"visible actor count mismatch")
        if prev:
            order(prev,f)
            if prev["segment"]==f["segment"]:need(f["tick"]==prev["tick"]+1,"tick gap inside segment")
        if prev and prev["segment"]==f["segment"]=="first_cafe" and not prev["cafeVisible"] and f["cafeVisible"]:first_visibility=True
        prev=f;seen.add(f["phase"]);keys.add(f["segment"]);counts[f["segment"]]=counts.get(f["segment"],0)+1
        for records in ("actors","vehicles","cells"):unique(f[records],"id")
        unique(f["actors"],"binding")
        matrix(f["camera"]["world"]);matrix(f["sun"]["world"]);need(0<f["camera"]["near"]<f["camera"]["far"],"bad projection"); env=f["environment"]
        need(all(k in env for k in ("ambientEnergy","fogDensity","fogColor","skyTop","skyHorizon","groundBottom","groundHorizon","tonemap")),"missing environment")
        for actor in f["actors"]:
            a=assets[actor["binding"]];need(a["role"]=="actor","wrong actor binding"); matrix(actor["world"]);matrix(actor["skeletonWorld"])
            rig=rigs[actor["rig"]]; n=len(rig["names"]);need(n>0 and len(actor["bones"])==n*16 and len(a["bonePaths"])==n,"incomplete bone mapping")
            for i in range(n):matrix(actor["bones"][16*i:16*i+16])
        need(f["camera"]["probe"] and len(f["camera"]["probe"]["godotPixelTopLeft"])==2,"missing camera projection oracle")
        for v in f["vehicles"]:
            need(assets[v["id"]]["role"]=="vehicle","missing vehicle");matrix(v["world"])
            need(not v["indicators"] and not v["brakeEmission"] and not v["night"],"vehicle material animation adapter required")
        need(all(l["type"]=="OmniLight3D" for l in f["lights"]),"unsupported captured light mapping")
        if f["cafeVisible"]:matrix(f["cafeWorld"])
        matrix(f["horizonWorld"])
        for c in f["cells"]:
            need("farParts" in c and "shells" in c,"missing visibility paths")
            if c["level"] in (0,1):need(assets[c["binding"]]["role"]=="cell","missing cell")
    phases(seen);clip_coverage(keys,first_visibility);need(counts==dict(first_cafe=84,bus_approach=162,bus_arrival=60,day_park=120),"wrong reference window sizes");need(counts==h["counts"],"header/frame count mismatch")
    need(b["skyPath"] in paths and b["volumePath"] in paths,"missing reviewed sky/filmic profile")
    return b,paths
def make_stage_receipt(dst,bindings,files):
    staged=[]
    for rel,expected in sorted(files.items()):
        if rel==bindings["tracePath"]:
            rel="lab-frames.bytes"
            with gzip.open(dst/rel,"rb") as f:need(hashlib.file_digest(f,"sha256").hexdigest()==expected,"staged trace changed")
            with (dst/rel).open("rb") as f:expected=hashlib.file_digest(f,"sha256").hexdigest()
        else:checked_file(dst,rel,expected)
        staged.append(dict(path=rel,sha256=expected))
    need(json.loads((dst/"bindings.json").read_text(encoding="utf-8"))==bindings,"staged bindings changed")
    with (dst/"bindings.json").open("rb") as f:digest=hashlib.file_digest(f,"sha256").hexdigest()
    staged.append(dict(path="bindings.json",sha256=digest))
    receipt=dict(schema="city050-reviewed-stage-v1",sourceCommit=CONTROL,traceSha256=bindings["traceSha256"],files=staged)
    (dst/"stage-receipt.json").write_text(json.dumps(receipt,sort_keys=True,indent=2))
    return receipt
if __name__=="__main__":
    ap=argparse.ArgumentParser();ap.add_argument("root",type=Path);ap.add_argument("--stage",action="store_true");a=ap.parse_args()
    try:
        b,files=inputs(a.root)
        if a.stage:
            dst=Path(__file__).resolve().parents[1]/"Assets"/"LabInputs"
            need(not dst.exists(),"staging destination exists: move aside before restaging")
            dst.mkdir()
            for p in [*files,"bindings.json"]:
                if p==b["tracePath"]:
                    with (a.root/p).open("rb") as data,(dst/"lab-frames.bytes").open("wb") as target:
                        with gzip.GzipFile(fileobj=target,mode="wb",mtime=0) as packed:shutil.copyfileobj(data,packed)
                    continue
                dest=dst/p;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(a.root/p,dest)
            make_stage_receipt(dst,b,files)
        print("Validated source hashes and input contract. No Editor/device result.")
    except (OSError,ValueError,KeyError,TypeError) as e: sys.exit("BLOCKED: "+str(e))
