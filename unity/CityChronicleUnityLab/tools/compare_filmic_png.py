"""Same-HDR-input source filmic candidate, desktop diagnostic only."""
import argparse,json,hashlib
from pathlib import Path
from compare_preview_png import read_png,compare,need,TICKS
if __name__=="__main__":
 ap=argparse.ArgumentParser();ap.add_argument("source",type=Path);ap.add_argument("candidate",type=Path);ap.add_argument("out",type=Path);a=ap.parse_args()
 ref=json.loads((a.source/"godot-reference.json").read_text(encoding="utf-8"));refs={int(f["tick"]):f for f in ref["frames"]};a.out.mkdir(exist_ok=False)
 report={"scope":"desktop same-HDR-attachment identity vs exact Godot filmic curve candidate; no full Mobile luminance/quantization/IBL proof","results":[]}
 for seg,tick in TICKS.items():
   r=refs[tick];need(r["target"]["cameraActiveVerified"] and r["target"]["cameraTransformVerified"],"unverified source camera")
   p=a.source/r["png"];need(hashlib.sha256(p.read_bytes()).hexdigest()==r["sha256"],"source digest")
   inp,meta=read_png(p);stem=a.candidate/f"{seg}-{tick}";m=json.loads(stem.with_suffix(".json").read_text(encoding="utf-8"))
   need(m["repeatedPixelsStable"] and m["traceSha256"]==ref["traceSha256"] and m["nativeGraphAllocationVerified"] and m["cameraTransformVerified"],"unstable or unverified candidate")
   for tag,suffix in [("identity","-warm2"),("source-filmic","-source-filmic-candidate")]:
      path=Path(str(stem)+suffix+".png");digest=hashlib.sha256(path.read_bytes()).hexdigest()
      if tag=="source-filmic" and m.get("sourceFilmicPngSha256"):need(digest==m["sourceFilmicPngSha256"],"filmic output digest mismatch")
      if tag=="identity":need(digest==m["repeatPngSha256"],"warm input digest mismatch")
      pixels,meta=read_png(path);metrics=compare(inp,pixels,a.out/(seg+"-"+tag+"-error.png"));report["results"].append(dict(segment=seg,tick=tick,setup=tag,pngSha256=digest,traceSha256=m["traceSha256"],**metrics))
      (a.out/"filmic-comparison.json").write_text(json.dumps(report,indent=2))
