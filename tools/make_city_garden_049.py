"""Original garden foliage derived from the approved 483 leaf construction.
No spheres or painted billboard substitutions. Ground plants only; exact
original tree GLBs are reused by the existing property renderer.
"""
import importlib.util,json,random
from pathlib import Path
from math import pi,sin,cos
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("a483",HERE/'make_benchmark_architecture_483.py')
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=HERE.parent/'src/assets/city_original_049'
m.MAT.update({'flower_rose':('d8808b',.8,0),'flower_cream':('f3cdb0',.8,0),'flower_orange':('e9a169',.8,0)})
def shrub():
    rng=random.Random(483)
    for stalk in range(9):
        angle=stalk*2.399
        x=.22*cos(angle);z=.23*sin(angle);y=.24+rng.random()*.26
        m.tube('bark',(0,.016,0),(x,y,z),.009,6)
        for i in range(9):
            az=angle+i*2.399
            a.foliage(x+.04*cos(az),y-.12+.025*(i%4),z+.04*sin(az),.25+.045*(i%3),.071,az,.15+.06*(i%6),('foliage_fresh','foliage_olive','foliage_dark')[(i+stalk)%3],'ShrubLeaves')
    for i in range(12):
        az=i*2.399
        a.foliage(.17*cos(az),.12,.17*sin(az),.21,.059,az,-.10,'foliage_olive','DetailFine')
def flower():
    m.tube('bark',(0,0,0),(0,.22,0),.004,6)
    for i in range(3):a.foliage(0,.07+.035*i,0,.11,.028,i*2.399,.16,'foliage_olive')
    for i in range(6):
        a.foliage(0,.22,0,.064,.017,i*pi/3,.15,'flower_rose')
    m.lathe('ochre',0,.223,0,[(0,.022),(.021,.017)],12)
stats={'garden_shrub':m.export('garden_shrub',shrub),'garden_flower':m.export('garden_flower',flower)}
(m.OUT/'garden-geometry.json').write_text(json.dumps(stats,indent=2)+'\n')
