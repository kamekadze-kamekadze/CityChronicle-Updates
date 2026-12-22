"""Export complete furniture modules of the approved 483 apartment.
These ranges execute the original authored statements unchanged; they may
be independently fitted to the existing gameplay furniture anchors. No
decimation, no invented LOD, no replacement of the reference apartment.
Run: blender -b -t 2 --python tools/make_city_interior_049.py
"""
import ast, inspect, importlib.util, json, textwrap
from pathlib import Path
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("architecture483",HERE/"make_benchmark_architecture_483.py")
arch=importlib.util.module_from_spec(spec)
spec.loader.exec_module(arch)
arch.m.OUT=HERE.parent/"src/assets/city_original_049/furniture"
arch.m.OUT.mkdir(parents=True,exist_ok=True)
source=textwrap.dedent(inspect.getsource(arch.apartment))
lines=source.splitlines()
# Unique anchors delimiting whole statement ranges (exclusive end).
# Each selected range is checked with Python AST before execution.
RANGES={
 "sofa":[('sectional(-3.64,.55)','box("oak_dark",-5.23')],
 "bed":[('box("oak_dark",-4.25,.47','for x in (-5.68,-2.84)')],
 "low":[('plate(round_rect(1.53,.79,.34,8)','box("oak_dark",-1.41')],
 "table":[('plate(round_rect(1.50,.86,.37,8)','m.seat(-.43,1.59')],
 "chair":[('m.seat(-.43,1.59','m.seat(1.70,1.59')],
 "fridge":[('box("steel",1.66,1.51','cab(.83,.705')],
 "shower":[('box("tile",5.42,1.45','soft("porcelain",3.31,.485')],
 "wc":[('soft("porcelain",3.31,.485','cab(3.13,.705')],
 "basin":[('cab(3.13,.705','box("plaster",3.12,1.304')],
 "washer":[('box("porcelain",5.31,.716','# Visible fixture at each')],
 "plant":[('m.plant(-5.83,.29,3.91,1.32)','# Bed:')],
 "rug":[('box("ribbed",-3.54,.310','sectional(-3.64,.55)')],
 "lamp":[('m.standing_lamp(-5.37,.18)','plate(round_rect(1.53')],
}
def find(prefix):
    matches=[i for i,x in enumerate(lines) if x.strip().startswith(prefix)]
    assert len(matches)==1,(prefix,matches)
    return matches[0]
def module(id):
    ns=dict(arch.__dict__)
    chunks=[]
    for start,end in RANGES[id]:
        a,b=find(start),find(end)
        assert a<b,(id,a,b)
        body=textwrap.dedent("\n".join(lines[a:b]))
        ast.parse(body)
        chunks.append(body)
        exec(compile(body,f"<approved-apartment:{id}>","exec"),ns,ns)
    # The dining chair faces +X in the lab. Restore its local forward +Z
    # before fitting; this is a rigid transform, not a geometry edit.
    if id=="chair":
        import math
        for vs,fs,sm in arch.m.B.values():
            vs[:]=[(z,y,-x) for x,y,z in vs]
stats={}
for id in RANGES:
    stats[id]=arch.m.export(id,lambda id=id:module(id))
    stats[id]["source"]="architecture_483.py apartment() exact statements; full mesh"
(arch.m.OUT/"geometry.json").write_text(json.dumps(stats,indent=2)+"\n")
