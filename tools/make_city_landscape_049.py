"""Original continuation of approved 483 landscape and facade work.
Preserve the user's city anchors. Conifer uses tapered woody branches with
layered needle sprays, distinct meshes for landscape distances.
"""
import importlib.util,json,random
from pathlib import Path
from math import sin,cos,pi
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('a483',HERE/'make_benchmark_architecture_483.py')
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=HERE.parent/'src/assets/city_original_049'
box,tube,lathe=a.box,a.tube,m.lathe
def atelier():
    # Ground-level storefront with real glazing, trim and solid recesses.
    box('stone',0,.08,0,9,.16,4.5,.04)
    m.wall('brick',-4.4,-2.16,4.4,-2.16,2.55,4.95,.18)
    for side in (-1,1):
        m.wall('brick',4.4*side,-2.13,4.4*side,2.13,2.55,4.95,.18)
        for x in [side*1.98,side*3.59]:
            m.frame(x,1.42,2.14,1.48,2.34,'clear','FrontGlazing')
            box('stone',x,.23,2.14,1.55,.18,.24,.021)
        m.frame(side*.48,1.31,2.15,.91,2.45,'clear','FrontGlazing')
        tube('brass',(side*.20,1.02,2.24),(side*.20,1.35,2.24),.021,10)
        for x in [side*1.90,side*3.50]:
            box('plaster',x,3.78,2.13,1.58,1.92,.21,.032)
            m.frame(x,3.79,2.26,1.32,1.61,'glass')
            box('stone',x,2.92,2.30,1.51,.14,.30,.020)
    for x in [-4.40,-2.80,-1.01,1.01,2.80,4.40]:
        box('graphite',x,1.39,2.16,.13,2.62,.21,.018)
    box('teal',0,2.79,2.16,9,.40,.25,.028)
    box('cream',0,3.02,2.17,9,.09,.31,.016)
    box('brick',0,3.11,2.04,8.8,.42,.32,.016)
    box('brick',0,4.75,2.10,8.8,.67,.21,.018)
    box('brick',0,3.92,2.11,1.74,1.65,.22,.022)
    box('graphite',0,5.04,0,9.3,.18,4.72,.039)
    box('stone',0,5.16,0,9.31,.12,4.72,.026)
    for x in [-3.1,3.1]:
        box('graphite',x,2.61,2.30,.19,.24,.14,.027)
        box('warm',x,2.57,2.385,.10,.12,.030,.009)
        for y in (.32,1.14):
            box('oak_dark',x,y,1.74,1.45,.08,.50,.018)
            for i in range(5):a.soft(('quilt','linen','olivecloth','teal','satin')[i],x-.55+i*.26,y+.09,1.74,.23,.12,.40,.36)
    for j in range(10):
        x=-3.65+j*.81;box('linen' if j%2 else 'teal',x,2.50,2.56,.80,.065,.83,.022)
    tube('graphite',(-4,2.47,2.93),(4,2.47,2.93),.025,10)
def distant_spray(x,y,z,length,width,angle,key):
    # Sculpted folded foliage fan with jagged margins and a raised ridge.
    # Six short side tips mimic needle groups; source is three-dimensional.
    dx,dz=cos(angle),sin(angle);sx,sz=-dz,dx
    v=[];f=[]
    for j in range(7):
        t=j/6
        w=width*(.13+.87*sin(pi*t)**.62)*(1 if j%2 else .81)
        for k in (-1,0,1):
            v.append((x+dx*length*t+sx*w*k,y+.13*sin(pi*t)+.025*k*k-.12*t,z+dz*length*t+sz*w*k))
    for j in range(6):
        for k in range(2):
            n=j*3+k;quad=(n,n+3,n+4,n+1);f.extend([quad,tuple(reversed(quad))])
    m.add(key,v,f,'TreeLeaves',True)
def conifer(near=True):
    # Evergreen seed, real branch whorls from the trunk, not stacked cones.
    rng=random.Random(483)
    lathe('bark',0,0,0,[(0,.13),(.35,.115),(1.5,.086),(3.4,.047),(4.75,.014)],12 if near else 7)
    levels=10 if near else 8
    for j in range(levels):
        y=.65+j*(3.79/(levels-1))
        radius=1.55*(1-y/5.10)**.77
        branches=7 if near else 6
        for k in range(branches):
            az=k*2*pi/branches+j*2.4
            r=radius*(.82+.18*rng.random())
            x,z=r*cos(az),r*sin(az)
            end=(x,y+.10+.13*(j%3),z)
            tube('bark',(0,y,0),end,.030*(1-y/5.4),7 if near else 5)
            # Low-frequency crown silhouette is present at both levels.
            # Branch sprays overlap towards the trunk, with drooping tips.
            for wing in (-1,0,1):
                ang=az+wing*.30
                shift=.05 if wing==0 else .22
                distant_spray(x*shift,y-.055+wing*.045,z*shift,r*(.95-shift*.45),r*(.30 if wing==0 else .22),ang,('foliage_dark','foliage_olive','foliage_fresh')[(j+k+wing)%3])
            # Cambered needle spray surfaces follow each twig, with a folded
            # cross section and serrated tapered outline. No camera billboard.
            sprays=4 if near else 2
            for t in range(sprays):
                f=(t+1)/(sprays+1);branch_y=y+.11*f
                sx,sz=x*f,z*f
                for side in (-1,1):
                    ang=az+side*(.56+.16*sin(t))
                    leng=r*(.27+.13*(1-f))
                    key=('foliage_dark','foliage_olive','foliage_fresh')[(j+t+(side+1)//2)%3]
                    if near:a.foliage(sx,branch_y,sz,leng,.10*(1-y/6),ang,.26,key,'TreeLeaves')
                    else:pass
                    if near:
                        bx=sx+cos(ang)*leng*.5;bz=sz+sin(ang)*leng*.5
                        tube('bark',(sx,branch_y,sz),(bx,branch_y+.06,bz),.007,5)
                        a.foliage(bx,branch_y+.06,bz,leng*.64,.07,ang+side*.51,.38,key,'TreeLeaves')
            if near:a.foliage(x*.82,y+.18,z*.82,r*.24,.058,az,.46,'foliage_fresh','TreeLeaves')
            else:pass
    a.foliage(0,4.55,0,.42,.065,.1,.9,'foliage_fresh','TreeLeaves')
stats={}
for key,fn in {'residential_4':lambda:a.house(4,True),'atelier_049':atelier,'pine_near_049':lambda:conifer(True),'pine_far_049':lambda:conifer(False)}.items():
    stats[key]=m.export(key,fn)
(m.OUT/'landscape-geometry.json').write_text(json.dumps(stats,indent=2)+'\n')
