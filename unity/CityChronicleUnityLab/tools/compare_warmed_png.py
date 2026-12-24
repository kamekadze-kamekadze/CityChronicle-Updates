"""Compare verified Unity desktop repeated render requests to matched native source frames."""
import argparse, json, hashlib
from pathlib import Path
from compare_preview_png import need,read_png,compare,TICKS
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
if __name__=="__main__":
 ap=argparse.ArgumentParser();ap.add_argument("godot",type=Path);ap.add_argument("unity",type=Path);ap.add_argument("output",type=Path);a=ap.parse_args()
 source=json.loads((a.godot/"godot-reference.json").read_text(encoding="utf-8"));need(source["renderMethod"]=="mobile" and source["driver"]=="vulkan","wrong source backend")
 refs={int(x["tick"]):x for x in source["frames"]};a.output.mkdir(exist_ok=False)
 report={"scope":"desktop native steady-state digital-image diagnostics only, no Android perf or visual acceptance","results":[]}
 for segment,tick in TICKS.items():
    r=refs[tick];target=r["target"];need(target["cameraActiveVerified"] and target["cameraTransformVerified"] and target["msaaEnum"]==2,"invalid source camera or samples")
    ref=a.godot/r["png"];need(sha(ref)==r["sha256"],"source png changed")
    stem=a.unity/f"{segment}-{tick}";m=json.loads(stem.with_suffix(".json").read_text(encoding="utf-8"))
    need(m["traceSha256"]==source["traceSha256"] and m["cameraTransformVerified"] and m["activeCameraVerified"] and m["nativeGraphAllocationVerified"],"unverified Unity camera, trace or graph allocation")
    frames=[Path(str(stem)+suffix+".png") for suffix in ("-first","-warm1","-warm2")]
    hashes=[sha(p) for p in frames];need(hashes==[m["pngSha256"],m["settledPngSha256"],m["repeatPngSha256"]],"Unity frame changed")
    need(m["repeatedPixelsStable"]==(hashes[1]==hashes[2]),"inconsistent stability evidence")
    pixels,meta=read_png(ref)
    for idx in (0,2):
      v,unitymeta=read_png(frames[idx]);metrics=compare(pixels,v,a.output/(segment+("-first" if idx==0 else "-warm2")+"-error.png"))
      report["results"].append(dict(segment=segment,tick=tick,setup=("first-submission" if idx==0 else "warm2"),stable=m["repeatedPixelsStable"],sourceSHA=r["sha256"],unitySHA=hashes[idx],traceSHA=m["traceSha256"],submissionMs=[m["firstSubmissionMs"],m["settleSubmissionMs"],m["repeatSubmissionMs"]][idx],**metrics))
      (a.output/"warm-comparison.json").write_text(json.dumps(report,indent=2))
