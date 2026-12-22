"""Exact architectural source layout at a lower geometric sampling rate.
Preserve all panes, frames, rails, fascia, wall ribbons, doors and colors.
Only sub-pixel bevel steps and round cross-sections change; full GLBs unchanged.
"""
import ast,importlib.util,json
from pathlib import Path
from math import pi,sin,cos
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('a483',HERE/'make_benchmark_architecture_483.py')
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=HERE.parent/'src/assets/city_original_049'
original_box=m.box;original_tube=m.tube;original_lathe=m.lathe
def box(key,x,y,z,w,h,d,r=0,yaw=0,group='Geometry'):
    # At distance a bevel narrower than 3cm projects to less than 1 pixel
    # in the reference city camera. Same outer dimensions, same UV scale.
    original_box(key,x,y,z,w,h,d,0,yaw,group)
def tube(key,p,q,r=.025,sides=8,group='Geometry'):
    original_tube(key,p,q,r,max(4,min(sides,6)),group)
def lathe(key,x,y,z,rings,sides=16,group='Geometry'):
    original_lathe(key,x,y,z,rings,max(6,min(sides,8)),group)
m.box=box;m.tube=tube;m.lathe=lathe
frame=m.frame
# Reuse exactly the author geometry function without importing its
# module-wide exports (which would overwrite the full-resolution GLBs).
source=ast.parse((HERE/'make_city_commercial_049.py').read_text())
fn=next(n for n in source.body if isinstance(n,ast.FunctionDef) and n.name=='skyline')
exec(compile(ast.Module(body=[fn],type_ignores=[]),'<approved-skyline-layout>','exec'),globals())
stats={}
for floors in range(3,9):
    name=f'skyline_far_{floors}'
    stats[name]=m.export(name,lambda floors=floors:skyline(floors))
(m.OUT/'skyline-lod-geometry.json').write_text(json.dumps(stats,indent=2)+'\n')
