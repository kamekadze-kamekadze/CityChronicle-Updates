"""Adapt generation 483's exact authored modules for existing 2/3-floor streets.
No LOD reduction; reproduce with Blender background (2 threads).
The original laboratory GLBs are neither edited nor regenerated.
"""
import importlib.util
import json
from pathlib import Path
spec=importlib.util.spec_from_file_location("architecture483", Path(__file__).with_name("make_benchmark_architecture_483.py"))
arch=importlib.util.module_from_spec(spec)
spec.loader.exec_module(arch)
arch.m.OUT=Path(__file__).resolve().parents[1]/"src/assets/city_original_049"
arch.m.OUT.mkdir(parents=True,exist_ok=True)
counts={f"residential_{floors}":arch.m.export(f"residential_{floors}",lambda floors=floors:arch.house(floors,True)) for floors in (2,3)}
def tree_module(x,z):
    # Use the identical source seed and all authored triangles from the
    # approved street, translated as a whole to its reusable local origin.
    arch.leafy_tree(x,z,1)
    arch.m.box('soil',x,.009,z,1.66,.02,1.43,.24)
    for (group,key),(vs,fs,sm) in arch.m.B.items():
        # Extend only the first trunk ring to meet the original soil cap.
        # The original lab geometry's topology, count and materials remain.
        vs[:]=[(vx-x,.019 if key=="bark" and abs(y-.17)<1e-7 else y,vz-z) for vx,y,vz in vs]
for i,(x,z) in enumerate([(-13.7,11.86),(-7.5,11.71),(7.62,11.63)]):
    counts[f"tree_{i}"]=arch.m.export(f"tree_{i}",lambda x=x,z=z:tree_module(x,z))
(arch.m.OUT/"geometry.json").write_text(json.dumps(counts,indent=2)+"\n")
