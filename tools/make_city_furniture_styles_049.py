"""Distinct authored geometry for saved luxury canopy bed; source coordinates
match the approved 483 bed. Other styles retain professional base + palette.
"""
import importlib.util,json
from pathlib import Path
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('a483',HERE/'make_benchmark_architecture_483.py')
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=HERE.parent/'src/assets/city_original_049/furniture'
def canopy():
    for x in (-5.24,-3.26):
        for z in (-3.72,-1.70):
            m.tube('brass',(x,.36,z),(x,2.19,z),.023,14)
            m.lathe('brass',x,2.15,z,[(0,.032),(.055,.032),(.082,.028)],14)
        m.tube('brass',(x,2.17,-3.72),(x,2.17,-1.70),.019,12)
    for z in (-3.72,-1.70):m.tube('brass',(-5.24,2.17,z),(-3.26,2.17,z),.019,12)
    for x in (-5.24,-3.26):
        for z in (-3.72,-1.70):m.lathe('oak_dark',x,.333,z,[(0,.043),(.077,.043)],12)
stats={'style4_bed_canopy':m.export('style4_bed_canopy',canopy)}
(m.OUT/'style-geometry.json').write_text(json.dumps(stats,indent=2)+'\n')
