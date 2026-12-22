"""Full-size modular copies of original generation 483 street geometry.
The road ends fit the unchanged arterial corridor; no existing asset is rewritten.
"""
import importlib.util,json
from pathlib import Path
from math import pi
spec=importlib.util.spec_from_file_location('arch483',Path(__file__).with_name('make_benchmark_architecture_483.py'))
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=Path(__file__).resolve().parents[1]/'src/assets/city_original_049'
box,tube=m.box,m.tube
def lamp():
    m.lathe('graphite',0,.2,0,[(0,.18),(.16,.18),(.25,.09),(3.23,.043)],15)
    tube('graphite',(0,3.39,0),(.52,3.42,0),.055,8)
    box('graphite',.52,3.38,0,.69,.18,.27,.082)
    box('warm',.55,3.282,0,.44,.022,.14,.025)
def shelter():
    for x in (5.55,8.9):
        tube("graphite",(x-7.22,.2,10.86-11.20),(x-7.22,2.68,10.86-11.20),.056)
        tube("graphite",(x-7.22,.2,11.75-11.20),(x-7.22,2.68,11.75-11.20),.056)
    box("clear",7.24-7.22,1.46,11.75-11.20,3.35,2.25,.055,.02)
    m.profile_prism([(-1.81,-.56),(1.8,-.56),(1.98,.63),(-1.98,.63)],2.65,2.79,"graphite",0,0,bevel=.043)
    m.seat(0,11.39-11.20,.21,0,"oak",True)
    box('bluegray',8.77-7.22,1.71,11.71-11.20,.23,.56,.08,.029)
def sign():
    tube("graphite",(0,.19,0),(0,2.53,0),.04)
    box("bluegray",0,2.32,-.02,.42,.50,.088,.043)
def bench():
    m.seat(0,0,.2,0,'oak',True)
def bin_model():
    m.lathe('graphite',0,.20,0,[(0,.16),(.07,.17),(.48,.19),(.54,.165)],14)
def road():
    # Exact lane width after the central source remap. Top matches 0.064.
    box('asphalt',0,.029,8.8,109.52,.07,4.5,.017)
    for i in range(27):
        x=-52.0+4*i
        box('roadpaint',x,.069,8.8,2.10,.008,.09,.009)
def sidewalks():
    # Two widths/positions are the original remapped main sidewalks with
    # the same paving modules, but extended along the existing boulevard.
    for z,off in ((6.25,-1),(11.25,1)):
        box('concrete',0,.010,z,9.52,.17,.28,.03)
        box('stone',0,.022,z+off*1.14,9.52,.18,2.15,.036)
        for i in range(-4,5):
            for j in range(3):box('concrete',i+(.17 if j%2 else -.27),.117,z+off*(.31+.53*j),.94,.015,.508,.022,group="DetailNear")
builds={'street_lamp':lamp,'street_shelter':shelter,'street_sign':sign,'street_bench':bench,'street_outerroad':road,'street_outerpaving':sidewalks}
counts={name:m.export(name,fn) for name,fn in builds.items()}
(m.OUT/'street-modules-geometry.json').write_text(json.dumps(counts,indent=2)+'\n')
