"""Only source-identifiable glyph-region diagnostics, not full graphic parity."""
import argparse,json,hashlib
from pathlib import Path
from compare_preview_png import need,read_png
ROIS={"first_cafe":(321,(1190,375,1470,425)),"bus_approach":(2388,(1345,410,1490,456))}
def crop(pixels,box):
 x0,y0,x1,y1=box
 return b"".join(pixels[(y*2712+x0)*3:(y*2712+x1)*3] for y in range(y0,y1))
def mae(a,b):return sum(abs(x-y) for x,y in zip(a,b))/len(a)
if __name__=="__main__":
 ap=argparse.ArgumentParser();ap.add_argument("source",type=Path);ap.add_argument("baseline",type=Path);ap.add_argument("candidate",type=Path);ap.add_argument("output",type=Path);a=ap.parse_args()
 src=json.loads((a.source/"godot-reference.json").read_text(encoding="utf-8"));refs={int(f["tick"]):f for f in src["frames"]}
 report={"scope":"same pose source-glyph-region code-value diagnostic; fixed hand-selected regions from source screenshots, visual lighting/alpha equivalence still open","results":[]}
 for seg,(tick,box) in ROIS.items():
   ref=refs[tick];need(ref["target"]["cameraTransformVerified"] and ref["target"]["cameraActiveVerified"],"unverified source camera")
   path=a.source/ref["png"];need(hashlib.sha256(path.read_bytes()).hexdigest()==ref["sha256"],"source image changed")
   data,_=read_png(path);target=crop(data,box);row={"segment":seg,"tick":tick,"roi":box}
   for tag,root in [("withoutExactLabels",a.baseline),("withExactLabels",a.candidate)]:
     stem=root/f"{seg}-{tick}";m=json.loads(stem.with_suffix(".json").read_text(encoding="utf-8"));need(m["traceSha256"]==src["traceSha256"] and m["repeatedPixelsStable"] and m["nativeGraphAllocationVerified"] and m["cameraTransformVerified"],"invalid paired Unity reference")
     path=Path(str(stem)+"-warm2.png");need(hashlib.sha256(path.read_bytes()).hexdigest()==m["repeatPngSha256"],"candidate png changed");pixels,_=read_png(path);area=crop(pixels,box);row[tag+"MAE"]=mae(target,area);row[tag+"LabelCount"]=m.get("exactSourceLabels",0)
   report["results"].append(row)
 a.output.write_text(json.dumps(report,indent=2),encoding="utf-8")
