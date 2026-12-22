"""Original CityChronicle test block. Rebuild: blender -b -t 2 --python this_file.py
Coordinate input is in Godot metres, +Z is the public face of architecture.
Each GLB has one aggregated indexed mesh per material and architectural group.
"""
from pathlib import Path
from math import sin, cos, pi, sqrt, atan2
from collections import defaultdict
import random
import bpy

OUT=Path(__file__).resolve().parents[1]/"src/benchmark/architecture_assets"
OUT.mkdir(parents=True,exist_ok=True)
B={}
# Base colors are authored in sRGB then converted to Blender linear values.
MAT={
 "brick":("805444",.85,0), "cream":("d5c4ad",.85,0), "concrete":("8b8b83",.84,0),
 "plaster":("d9d0be",.88,0), "graphite":("343d42",.54,.42), "brass":("bd9663",.30,.62),
 "copper":("89624f",.42,.65), "wood":("966746",.72,0), "oak":("b88b5d",.72,0),
 "oak_dark":("654a39",.70,0), "glass":("68848a",.22,.6), "clear":("9cb1b1",.21,.17),
 "lightglass":("d69852",.39,.2), "warm":("ffc483",.41,0), "porcelain":("e3e4de",.29,0),
 "stone":("9e9786",.76,0), "tile":("5f7770",.60,0), "steel":("afbab7",.29,.76),
 "sage":("67756a",.78,0), "teal":("43564e",.92,0), "linen":("b4ab9d",.96,0),
 "ochre":("a5774c",.93,0), "wool":("88867d",.94,0), "ivory":("ddd7ca",.92,0),
 "asphalt":("444849",.97,0), "roadpaint":("c4c0a9",.92,0), "grass":("638257",.94,0),
 "leaf":("496747",.89,0), "leaf_light":("69834f",.9,0), "bark":("514435",.83,0),
 "soil":("534739",.98,0), "ceramic":("956b52",.62,0), "coffee":("70462e",.80,0),
 "cake":("b28b6b",.85,0), "black":("2d302e",.56,.13), "bluegray":("576671",.88,0),
}
def lin(x): return x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4
def mat(key):
    m=bpy.data.materials.get(key)
    if m: return m
    hx,r,metal=MAT[key]; col=[lin(int(hx[i:i+2],16)/255) for i in (0,2,4)]
    m=bpy.data.materials.new(key);m.use_nodes=True;m.diffuse_color=(*col,1)
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=r;bs.inputs['Metallic'].default_value=metal
    if key=='clear':
        bs.inputs['Alpha'].default_value=.24
        m.diffuse_color=(*col,.24)
        m.surface_render_method='DITHERED'
    if key=='warm':
        bs.inputs['Emission Color'].default_value=(1,.49,.22,1)
        bs.inputs['Emission Strength'].default_value=1.6
    return m
def add(key, vs, faces, group="Geometry", smooth=False):
    v,f,sm=B.setdefault((group,key),([],[],[])); start=len(v);v.extend(vs)
    f.extend(tuple(i+start for i in p) for p in faces);sm.extend([smooth]*len(faces))

def profile_prism(poly, low, high, key, cx=0, cz=0, yaw=0, group="Geometry", bevel=0):
    # poly CCW in x,z; tapered end rings make true bevels, not edge textures.
    mx=sum(p[0] for p in poly)/len(poly);mz=sum(p[1] for p in poly)/len(poly)
    co,si=cos(yaw),sin(yaw)
    levels=[(low,bevel),(low+bevel,0),(high-bevel,0),(high,bevel)] if bevel>0 and high-low>2*bevel else [(low,0),(high,0)]
    v=[]
    for y,inset in levels:
        for x,z in poly:
            dx,dz=x-mx,z-mz;s=max(sqrt(dx*dx+dz*dz),.0001)
            x-=dx*inset/s;z-=dz*inset/s
            v.append((cx+x*co-z*si,y,cz+x*si+z*co))
    n=len(poly);f=[tuple(range(n)),tuple(reversed(range((len(levels)-1)*n,len(levels)*n)))]
    for ring in range(len(levels)-1):
        for j in range(n):
            k=(j+1)%n; f.append((n*ring+k,n*ring+j,n*(ring+1)+j,n*(ring+1)+k))
    add(key,v,f,group)
def rounded(w,d,r=0,segments=3):
    r=min(r,w*.49,d*.49)
    if r<=.00001: return [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]
    result=[]
    for i,(x,z) in enumerate([(w/2-r,d/2-r),(-w/2+r,d/2-r),(-w/2+r,-d/2+r),(w/2-r,-d/2+r)]):
        for j in range(segments+1):
            a=(i+j/segments)*pi/2
            result.append((x+r*cos(a),z+r*sin(a)))
    return result
def box(key,x,y,z,w,h,d,r=0,yaw=0,group="Geometry"):
    rv=min(r,w*.28,d*.28,h*.28)
    profile_prism(rounded(w,d,r),y-h/2,y+h/2,key,x,z,yaw,group,rv)
def wall(key,x1,z1,x2,z2,y,h,t=.18,group="Geometry"):
    dx,dz=x2-x1,z2-z1
    box(key,(x1+x2)/2,y,(z1+z2)/2,sqrt(dx*dx+dz*dz),h,t,.01,atan2(dz,dx),group)
def lathe(key,x,y,z,rings,sides=16, group="Geometry"):
    v=[]
    for height,r in rings:
        for i in range(sides):
            a=2*pi*i/sides;v.append((x+r*cos(a),y+height,z+r*sin(a)))
    L=len(rings);f=[tuple(range(sides)),tuple(reversed(range((L-1)*sides,L*sides)))]
    for j in range(L-1):
        for i in range(sides): f.append((j*sides+(i+1)%sides,j*sides+i,(j+1)*sides+i,(j+1)*sides+(i+1)%sides))
    add(key,v,f,group,True)
def tube(key,a,b,r=.025,sides=8,group="Geometry"):
    d=tuple(b[i]-a[i] for i in range(3)); L=sqrt(sum(q*q for q in d))
    if L<.0001:return
    d=tuple(q/L for q in d); ref=(0,1,0) if abs(d[1])<.97 else (1,0,0)
    cross=lambda p,q:(p[1]*q[2]-p[2]*q[1],p[2]*q[0]-p[0]*q[2],p[0]*q[1]-p[1]*q[0])
    u=cross(d,ref);l=sqrt(sum(q*q for q in u));u=tuple(q/l for q in u);v=cross(d,u)
    pts=[tuple(a0[j]+r*cos(i*2*pi/sides)*u[j]+r*sin(i*2*pi/sides)*v[j] for j in range(3)) for a0 in (a,b) for i in range(sides)]
    fs=[tuple(reversed(range(sides))),tuple(range(sides,2*sides))]
    for i in range(sides):fs.append((i,(i+1)%sides,(i+1)%sides+sides,i+sides))
    add(key,pts,fs,group,True)
def blobs(key,x,y,z,w,h,d, group="Geometry", noise=0):
    # Smooth tapered silhouette, low-irregularity crown (not a sphere object).
    S=14;R=8;verts=[];RNG=random.Random(round((x+13*y+130*z)*1000))
    for j in range(R+1):
        phi=pi*j/R
        for i in range(S):
            a=2*pi*i/S;q=1+noise*(RNG.random()-.5)
            verts.append((x+w*sin(phi)*cos(a)*q/2,y+h*cos(phi)*q/2,z+d*sin(phi)*sin(a)*q/2))
    fs=[]
    for j in range(R):
        for i in range(S): fs.append((j*S+i,j*S+(i+1)%S,(j+1)*S+(i+1)%S,(j+1)*S+i))
    add(key,verts,fs,group,True)
def frame(x,y,z,w,h,kind="glass",group="Geometry"):
    box(kind,x,y,z,w,h,.023,0,group=group)
    for xx in (x-w/2,x+w/2):box('graphite',xx,y,z+.03,.065,h+.065,.07,.008,group=group)
    for yy in (y-h/2,y+h/2):box('graphite',x,yy,z+.03,w,.065,.067,.008,group=group)
    if w>1.15: box('graphite',x+.22*w,y,z+.03,.04,h,.057,.005,group=group)
def rail(x1,z1,x2,z2,y):
    tube("graphite",(x1,y+.98,z1),(x2,y+.98,z2),.032)
    tube("graphite",(x1,y+.14,z1),(x2,y+.14,z2),.019)
    n=round(sqrt((x2-x1)**2+(z2-z1)**2)/.19)
    for i in range(n+1):
        x=x1+(x2-x1)*i/n;z=z1+(z2-z1)*i/n
        tube("graphite",(x,y+.12,z),(x,y+.99,z),.014 if i%n else .026,6,"DetailNear" if i%n else "Geometry")
def plant(x,y,z,s=1):
    lathe("ceramic",x,y,z,[(0,.18*s),(.035*s,.19*s),(.39*s,.26*s),(.42*s,.24*s)],13)
    lathe("soil",x,y+.40*s,z,[(0,.205*s),(.02*s,.205*s)],13)
    for i in range(5):
        a=i*2.39; h=(.28+i*.056)*s;dx=cos(a)*h/2;dz=sin(a)*h/2
        tube("bark",(x,y+.40*s,z),(x+dx,y+.46*s+h,z+dz),.012*s,5)
        blobs("leaf" if i%2 else "leaf_light",x+dx,y+.5*s+h,z+dz,.34*s,.23*s,.21*s)
def steps(x,z,w,n=3):
    for k in range(n):
        box("stone",x,(k+1)*.07,z-k*.25,w,(k+1)*.14,.84-k*.18,.025)
def seat(x,z,y=0,yaw=0,key="teal",bench=False):
    w=1.22 if bench else .49
    for xx in (-w*.4,w*.4):
        for zz in (-.18,.18):
            a=(x+xx*cos(yaw)-zz*sin(yaw),y+.02,z+xx*sin(yaw)+zz*cos(yaw))
            tube("graphite",a,(a[0],y+.455,a[2]),.022)
    box(key,x,y+.47,z,w,.105,.46,.06,yaw)
    dx=-.20;box(key,x-dx*sin(yaw),y+.73,z+dx*cos(yaw),w,.46,.09,.037,yaw)
def table(x,z,r=.44,height=.72,key="oak",y=0):
    lathe("graphite",x,y,z,[(0,r*.62),(.058,r*.68),(.086,r*.52),(.105,.065),(height-.05,.055)],17)
    lathe(key,x,y,z,[(height-.055,r-.026),(height-.041,r),(height-.012,r),(height,r-.014)],28)
def mug(x,y,z,key="porcelain"):
    lathe(key,x,y,z,[(0,.047),(.01,.055),(.083,.062),(.089,.059)],13)
    lathe("coffee",x,y+.085,z,[(0,.046),(.003,.046)],13)
    for j in range(8):
        a=(-pi/2)+j*pi*2/8;b=(-pi/2)+(j+1)*pi*2/8
        tube(key,(x+.057+.032*cos(a),y+.049+.026*sin(a),z),(x+.057+.032*cos(b),y+.049+.026*sin(b),z),.007,5)
def tree(x,z,s=1):
    R=random.Random(round(x*200+z*200))
    lathe("bark",x,0,z,[(0,.16*s),(1.4*s,.12*s),(2.9*s,.056*s),(3.65*s,.019*s)],9)
    for j in range(6):
        a=j*2.4;dx=cos(a)*s*R.uniform(.42,1.05);dz=sin(a)*s*R.uniform(.48,1.1)
        yy=s*R.uniform(2.2,3.8)
        tube("bark",(x,1.75*s,z),(x+dx*.91,yy,z+dz*.9),.074*s,7)
        blobs('leaf' if j%2 else 'leaf_light',x+dx,yy+.67*s,z+dz,1.9*s,1.85*s,1.8*s,noise=.28)
def walllamp(x,y,z):
    box("graphite",x,y,z,.21,.33,.13,.04);box("warm",x,y-.045,z+.077,.12,.19,.034,.013)

def house(floors=5, dual_entry=False):
    """The approved five-storey source remains the default. Other storey
    counts use the same authored modules, not a reduced-polygon asset."""
    assert 2<=floors<=5
    cut=2.64*(5-floors)
    floor_y=(3.14,5.78,8.42,11.06)[:floors-1]
    def checkpoint():
        return {key:(len(v),len(f)) for key,(v,f,sm) in B.items()}
    def mirror_front(saved, move_x=0.0, depth_offset=0.0):
        # The rear references exactly the original front meshes with
        # mirrored winding, not duplicated coplanar or interpolated faces.
        for (group,key),(v,f,sm) in list(B.items()):
            n,m=saved.get((group,key),(0,0))
            if len(v)==n: continue
            vv=[(x+move_x,y,-z-depth_offset) for x,y,z in v[n:]]
            ff=[tuple(i-n for i in reversed(face)) for face in f[m:]]
            if not ff: continue
            source_smooth=sm[m:].copy()
            add(key,vv,ff,group)
            sm[-len(ff):]=source_smooth

    box("concrete",0,.14,0,11.9,.28,7.2,.055)
    box("stone",0,.44,0,11.45,.65,6.85,.075)
    box("brick",0,6.96-cut/2,-.18,11.15,13.27-cut,6.55,.074)
    box("cream",-3.52,6.95-cut/2,2.94,3.62,13.28-cut,.46,.055)
    box("concrete",4.36,6.90-cut/2,2.95,1.96,13.45-cut,.53,.03)
    box("graphite",-.58,7.20-cut/2,3.32,2.38,10.75-cut,.34,.024)
    box("concrete",0,13.72-cut,0,11.6,.37,7.07,.05)
    wall("cream",-5.74,3.4,5.74,3.4,13.96-cut,.28,.26)
    wall("cream",-5.74,-3.35,5.74,-3.35,13.96-cut,.28,.26)
    wall("concrete",-5.66,3.45,-5.66,-3.4,13.96-cut,.28,.26)
    wall("concrete",5.66,3.45,5.66,-3.4,13.96-cut,.28,.26)
    box("cream",-2,14.28-cut,-1.2,2.3,.88,2.12,.05)
    box("graphite",-2,14.73-cut,-1.2,2.4,.12,2.22,.023)
    for y in floor_y:
        front=checkpoint() if dual_entry else None
        for x,w in ((-4.13,1.54),(-2.32,1.40),(-.57,1.35),(1.42,1.40),(3.23,1.45),(4.6,1.05)):
            z=3.42 if -.60<x<-.54 else (3.26 if x<-1.8 or x>4.3 else 3.13)
            frame(x,y+.86,z,w,1.67,'lightglass' if (round(x*20)+round(y*20))%4==1 else 'glass')
            box("stone",x,y+.01,z+.06,w+.18,.112,.23,.019)
        for bx in (-3.48,2.26):
            slab_z=3.77;box("concrete",bx,y-.08,slab_z,3.46,.20,1.66,.07)
            box("graphite",bx,y-.105,4.62,3.44,.075,.03,.008)
            rail(bx-1.68,4.61,bx+1.68,4.61,y)
            rail(bx-1.68,3.22,bx-1.68,4.61,y)
            rail(bx+1.68,3.22,bx+1.68,4.61,y)
            if bx>0 and y<10:
                box("ceramic",bx+.97,y+.24,4.30,.75,.48,.28,.05)
                for i in range(4):blobs("leaf_light",bx+.72+i*.165,y+.57,4.30,.26,.35,.25,noise=.2)
        # Rear brick face extends .36m farther than the front base face.
        # Translate the complete window/balcony modules outward so the
        # rear glazing is not hidden inside the solid structural shell.
        if dual_entry: mirror_front(front,depth_offset=.42)
        for side in (-1,1):
            xx=side*5.61
            for zz in (-1.95,.1,1.87):
                box("glass",xx,y+.90,zz,.04,1.53,1.02,.014)
                box("graphite",xx+side*.026,y+1.65,zz,.06,.06,1.15,.009)
                box("graphite",xx+side*.026,y+.15,zz,.06,.07,1.14,.009)
                for delta in (-.52,.52):box("graphite",xx+side*.024,y+.9,zz+delta,.05,1.54,.06,.008)
        box("steel",5.68,y+.23,1.86,.25,.33,.68,.06)
        for j in range(5):box("graphite",5.814,y+.13+j*.055,1.86,.021,.013,.49,.004,group="DetailFine")
    for xx in (-5.16,5.18):
        tube("copper",(xx,.37,3.44),(xx,13.63-cut,3.44),.045,12)
        tube("copper",(xx,13.38-cut,3.44),(xx,13.53-cut,3.1),.047,12)
        for y in range(1,14-round(cut)):box("graphite",xx,y,3.435,.13,.08,.11,.007,group="DetailFine")
    front=checkpoint() if dual_entry else None
    box("stone",-.62,1.44,3.26,3.22,2.82,.38,.052)
    frame(-.62,1.52,3.487,2.59,2.22,"clear")
    box("lightglass",-.62,1.55,3.426,2.45,2.16,.031,0)
    for xx in (-1.24,-.02):
        tube('brass',(xx,1.29,3.55),(xx,1.63,3.55),.024)
    box("graphite",-.64,2.90,4.00,3.42,.14,1.62,.025)
    for xx in (-2.1, .88):tube("graphite",(xx,2.86,4.60),(xx,3.47,3.38),.037)
    steps(-.62,4.7,3.04)
    for x in (-2.22,.99):walllamp(x,2.02,3.44)
    for x in (-4.6,4.5):plant(x,.21,3.69,1.20)
    box("stone",3.14,.25,4.17,1.82,.51,.75,.055)
    for i in range(6):blobs("leaf",2.45+i*.27,.67,4.19,.47,.47,.59,noise=.3)
    box("brass",-2.42 if dual_entry else -1.77,2.62,3.5,.62,.23,.044,.018)
    if dual_entry: mirror_front(front)
    # Vertically varied masonry ribbons and roof ducts.
    for k in range(3):box("copper",-3.92+k*.52,14-cut,-2.45,.31,.36,.47,.035)

def cafe(equipment=None):
    box('concrete',0,.08,0,10.75,.16,8.58,.035)
    box('oak',0,.185,-.18,10.40,.08,8.15,.015)
    for i in range(21):
        z=-4.03+i*.385
        box('oak_dark',0,.229,z,10.28,.002,.009)
    wall("brick",-5.22,-4.23,5.22,-4.23,1.83,3.25,.24)
    wall("brick",-5.2,-4.23,-5.2,4.24,1.83,3.25,.24)
    wall("brick",5.2,-4.23,5.2,4.24,1.83,3.25,.24)
    wall("wood",-5.03,-4.1,5.03,-4.1,1.03,1.60,.08)
    for k in range(13):
        x=-4.93+k*.812
        box('plaster',x,2.30,-4.06,.80,1.05,.035)
    for x,w in ((-3.5,2.8),(-.72,2.35),(2.81,3.04)):
        frame(x,1.76,4.15,w,2.42,'clear',group="FrontGlazing")
        box("stone",x,.38,4.15,w+.10,.16,.28,.04)
    for x in (-5.17,-2.02,.48,1.15,4.49,5.17):
        box("graphite",x,1.79,4.19,.12,3.13,.18,.025)
    frame(.83,1.576,4.22,.61,2.43,"clear",group="FrontGlazing")
    tube('brass',(.98,1.05,4.29),(.98,1.42,4.29),.029)
    box("graphite",0,3.23,4.19,10.83,.47,.29,.045)
    box("copper",0,3.68,0,10.90,.20,8.81,.054,group="Roof")
    box("graphite",0,3.51,0,10.70,.16,8.62,.043,group="Roof")
    box("brass",0,3.23,4.36,4.28,.35,.058,.025)
    for x in (-4.8,4.8):walllamp(x,2.71,4.32)
    for x in (-5.0,4.91):
        tube("graphite",(x,2.88,4.25),(x,2.68,5.80),.028)
    profile_prism([(-5.2,-.75),(5.2,-.75),(5.2,.75),(-5.2,.75)],2.71,2.78,"copper",0,4.96,group="Canopy",bevel=.028)
    box("graphite",0,2.69,5.73,10.59,.13,.10,.02,group="Canopy")
    # Cafe service island. Layered ribbed timber/glass, inset stone corners.
    profile_prism([(-2.6,-.48),(1.67,-.48),(2.46,-.28),(2.59,.08),(2.31,.44),(-2.6,.44)],.23,1.07,"teal",-1.02,-1.14,bevel=.057)
    profile_prism([(-2.7,-.53),(1.77,-.53),(2.54,-.28),(2.68,.11),(2.38,.54),(-2.7,.54)],1.03,1.15,"stone",-1.02,-1.14,bevel=.039)
    for i in range(20):
        x=-3.55+i*.213;box("oak",x,.66,-.684,.082,.72,.069,.013,group="DetailNear")
    if equipment is not None:
        equipment()
    else:
        box("steel",-2,1.48,-1.36,1.01,.6,.54,.105)
        box("black",-2,1.5,-1.05,.85,.37,.125,.058)
        for x in (-2.26,-1.94,-1.68):
            lathe("brass",x,1.64,-.973,[(0,.066),(.055,.066)],12)
            mug(x,1.16,-.93)
        lathe("black",-2.88,1.15,-1.31,[(0,.15),(.37,.12),(.43,.09)],15)
        lathe("clear",-2.88,1.62,-1.31,[(0,.095),(.065,.15),(.24,.12),(.27,.09)],18)
        box("stone",-.11,1.22,-1.18,1.37,.11,.70,.062)
        box("clear",-.11,1.51,-.82,1.35,.53,.042,.01)
        box("clear",-.11,1.77,-1.16,1.35,.045,.64,.013)
        for i in range(5):
            blobs("cake",-.62+i*.248,1.30,-1.11,.16,.11,.15)
            blobs("ivory",-.62+i*.248,1.35,-1.11,.096,.055,.12)
        box("black",1.16,1.28,-1.11,.34,.23,.26,.044)
        box("teal",1.16,1.415,-1.02,.31,.065,.19,.016)
    # Rear cabinetry and display shelves with cups and canisters.
    box("wood",-.7,.73,-3.74,7.36,1.02,.63,.031)
    box("stone",-.7,1.28,-3.74,7.41,.13,.7,.034)
    for y in (1.87,2.44):
        box('oak',-.44,y,-3.82,6.3,.092,.38,.023)
        for i in range(12):
            if (i%4)!=3: mug(-3.33+i*.47,y+.05,-3.785,'ivory' if i%3 else 'ochre')
    # Guest seating and terrace.
    for x,z in [(3.30,-2.2),(3.25,.17),(3.42,2.19),(-3.15,2.18),(-3.12,6.1),(2.85,6.1)]:
        table(x,z,.53,.85,'oak',.22 if z<5 else 0)
        seat(x-.73,z,.22 if z<5 else 0,pi/2)
        seat(x+.73,z,.22 if z<5 else 0,-pi/2)
        mug(x-.19,1.09 if z<5 else .86,z-.11)
    box('teal',4.69,.64,.26,.64,.49,5.02,.14)
    box('teal',4.96,1.00,.26,.17,.74,5.05,.075)
    for j in range(5):box('linen',4.82,1.05,-1.68+j*.98,.23,.48,.84,.082)
    for x,z,y in ((-4.66,3.67,.23),(4.51,3.66,.23),(-4.66,6.18,0),(4.55,6.18,0)):
        plant(x,y,z,.94)
    for x in (-3.58,-1.73,.02,1.83,3.62):
        tube('graphite',(x,3.42,1.3),(x,2.67,1.3),.011)
        lathe('brass',x,2.40,1.3,[(0,.24),(.04,.23),(.16,.15),(.24,.049)],16)
        lathe('warm',x,2.386,1.3,[(0,.147),(.025,.146)],16)

def sofa(x,z,w=2.47,yaw=0):
    box('oak_dark',x,.19,z,w,.21,.91,.094,yaw)
    box('sage',x,.39,z,w,.30,.99,.15,yaw)
    for i in (-1,0,1):
        a=i*w*.298
        box('sage',x+a*cos(yaw),.555,z+a*sin(yaw),w*.284,.18,.68,.089,yaw)
        a2=-.38
        box('sage',x+a*cos(yaw)-a2*sin(yaw),.87,z+a*sin(yaw)+a2*cos(yaw),w*.299,.49,.22,.106,yaw)
    for i in (-1,1):
        a=i*w*.465
        box('sage',x+a*cos(yaw),.73,z+a*sin(yaw),.23,.44,.91,.104,yaw)
    for dx,dz,c in ((-.63,-.25,'ochre'),(.59,-.24,'linen')):
        dx*=w/2.47
        box(c,x+dx*cos(yaw)-dz*sin(yaw),.82,z+dx*sin(yaw)+dz*cos(yaw),.42,.43,.25,.11,yaw+.18)
def lampshade(x,y,z,k="linen",r=.27):
    lathe(k,x,y,z,[(0,r),(.02,r),(.34,r*.64),(.36,r*.61)],20)
    lathe('warm',x,y-.009,z,[(0,r*.7),(.021,r*.7)],15)
def standing_lamp(x,z):
    lathe('graphite',x,0,z,[(0,.29),(.065,.28),(.08,.22),(.09,.033),(1.58,.018)],18)
    lampshade(x,1.47,z)
def doorwall(x1,z1,x2,z2,h=2.64):
    wall('plaster',x1,z1,x2,z2,h*.5+.16,h,.15)
    wall('oak_dark',x1,z1,x2,z2,.226,.14,.175)
def appliance(x,y,z,w,h,d,key='steel'):
    box(key,x,y,z,w,h,d,.06)
    box("graphite",x,y-h*.05,z+d*.5+.009,w*.78,h*.63,.035,.054)
    box("glass",x,y-h*.055,z+d*.5+.03,w*.64,h*.49,.025,.046)
    tube("steel",(x-w*.38,y+h*.295,z+d*.5+.061),(x+w*.38,y+h*.295,z+d*.5+.061),.024)
def linen_panel(x,y,z,w,d,key='ivory'):
    box(key,x,y,z,w,.14,d,.072)
    # Curved quilt seams are true shallow geometry close to the game camera.
    for i in range(5):
        xx=x-w*.37+i*w*.184
        for j in range(6):
            a=z-d*.43+j*d*.145; b=a+d*.145
            tube(key,(xx+.017*sin(j),y+.073,a),(xx+.017*sin(j+1),y+.075,b),.013,6,"DetailFine")
def apartment():
    box('concrete',0,.10,0,12.80,.20,9.52,.057)
    box('oak',-2.05,.24,1.15,8.42,.09,6.99,.022)
    box('oak',-3.65,.24,-2.2,5.27,.09,4.88,.025)
    box('tile',4.25,.241,-2.59,4.02,.09,4.05,.018)
    box('stone',4.26,.241,1.72,4.01,.09,4.52,.021)
    # Plank joints oriented along rooms, tile geometry recessed into the floor.
    for i in range(22):
        z=-4.54+i*.399
        box('oak_dark',-2.19,.287,z,8.16,.002,.006)
    for i in range(11):
        x=2.31+i*.373
        box('concrete',x,.288,-2.56,.009,.002,3.85)
    for i in range(11):
        z=-4.47+i*.372
        box('concrete',4.18,.288,z,3.87,.002,.009)
    # Cutaway keeps south (+Z) unobstructed. Real back window apertures.
    for a,b in [(-6.24,-5.52),(-3.18,-.89),(1.64,6.24)]:
        doorwall(a,-4.62,b,-4.62)
    for x,w in [(-4.35,2.34),(.376,2.51)]:
        box('plaster',x,.49,-4.62,w,.54,.15,.012)
        box('plaster',x,2.67,-4.62,w,.34,.15,.014)
        frame(x,1.65,-4.61,w-.03,1.89,'clear')
        box("stone",x,.759,-4.48,w+.12,.102,.43,.023)
        for side in (-1,1):
            for i in range(6):
                xx=x+side*(w*.44+.028*i)
                box("linen",xx,1.58,-4.34+.024*cos(i*2.2),.081,1.94,.093,.019)
        tube('graphite',(x-w*.65,2.68,-4.31),(x+w*.65,2.68,-4.31),.019,8)
    doorwall(-6.29,-4.64,-6.29,.48)
    doorwall(6.29,-4.64,6.29,-1.09)
    doorwall(2.19,-4.60,2.19,-1.47)
    doorwall(-1.13,-4.60,-1.13,-1.47)
    doorwall(2.19,-.3,4.31,-.3,.98)
    # Living room.
    box('wool',-3.46,.306,1.63,4.75,.037,3.12,.21)
    for j in range(16):
        x=-5.69+j*.292
        box('linen',x,.33,2.98,.024,.003,.21,group="DetailFine")
    sofa(-3.65,.66,2.68)
    sofa(-5.37,2.19,.98,pi*.49)
    table(-3.5,2.16,.67,.61,'oak_dark',.29)
    mug(-3.4,.907,2.23)
    box("teal",-3.17,.916,2.06,.28,.045,.20,.023,.11)
    box("oak_dark",-1.51,.55,2.22,.47,.48,2.18,.047)
    box("black",-1.49,1.23,2.22,.10,1.13,1.78,.04)
    box("glass",-1.551,1.24,2.22,.024,1.04,1.67,.037)
    standing_lamp(-5.37,.18)
    plant(-5.81,.29,3.91,1.25)
    # Bedroom.
    box("ochre",-4.27,.324,-2.44,3.05,.038,3.28,.16)
    box("oak_dark",-4.25,.51,-2.73,2.11,.31,2.24,.09)
    box("sage",-4.25,1.06,-3.79,2.15,1.12,.23,.12)
    box("linen",-4.25,.716,-2.71,1.96,.26,2.12,.13)
    linen_panel(-4.25,.878,-2.39,1.92,1.43,'ivory')
    linen_panel(-4.25,.934,-1.94,1.93,.56,'ochre')
    for x in (-4.78,-3.72):box("linen",x,.94,-3.44,.78,.235,.46,.095)
    for x in (-5.68,-2.84):
        box("oak",x,.585,-3.64,.59,.59,.56,.063)
        tube("brass",(x-.102,.665,-3.344),(x+.102,.665,-3.344),.017)
        lathe("brass",x,.887,-3.63,[(0,.103),(.049,.101),(.065,.014),(.30,.014)],13)
        lampshade(x,1.12,-3.63,'linen',.20)
    box("wood",-1.88,1.29,-3.52,.96,2.06,1.62,.052)
    for z in (-3.87,-3.11):tube("brass",(-2.379,1.01,z),(-2.379,1.46,z),.017)
    # Kitchen, island and dining.
    box("sage",.48,.71,-3.9,3.07,.88,.74,.04)
    box("stone",.48,1.176,-3.9,3.14,.11,.81,.033)
    for x in (-.49,.20,.90,1.58):
        box("teal",x,.74,-3.498,.62,.66,.053,.035)
        tube('brass',(x-.14,.96,-3.451),(x+.14,.96,-3.451),.016)
    box("graphite",.84,1.238,-3.86,.62,.034,.51,.031)
    for xx in (.67,1.02):
        for zz in (-4.02,-3.73):lathe("steel",xx,1.255,zz,[(0,.107),(.011,.097)],16)
    box("steel",-.52,1.249,-3.874,.60,.053,.47,.093)
    box("graphite",-.52,1.279,-3.874,.46,.017,.34,.081)
    tube('steel',(-.46,1.254,-4.14),(-.46,1.569,-4.14),.031)
    tube('steel',(-.46,1.569,-4.14),(-.46,1.569,-3.90),.031)
    appliance(1.69,1.46,-4.01,.62,2.22,.69)
    appliance(-.51,1.63,-4.23,.57,.35,.40)
    box("wood",.14,2.11,-4.33,1.25,.48,.38,.039)
    box("sage",.83,.72,-.92,2.06,.88,.97,.049)
    box("stone",.83,1.185,-.92,2.18,.13,1.08,.042)
    table(.58,1.60,.83,1.041,'oak')
    seat(-.43,1.64,.28,pi/2);seat(1.57,1.64,.28,-pi/2)
    mug(.83,1.04,1.65)
    for x in (.26,.84,1.42):
        tube('graphite',(x,2.86,-.96),(x,2.07,-.96),.01)
        lathe('brass',x,1.93,-.96,[(0,.14),(.04,.149),(.14,.1)],14)
        lathe('warm',x,1.92,-.96,[(0,.11),(.015,.11)],14)
    # Bathroom. Distinct sanitary shell profiles and glass enclosure.
    profile_prism(rounded(1.57,1.91,.31),.36,.83,"porcelain",5.11,-3.42,bevel=.09)
    profile_prism(rounded(1.33,1.66,.27),.837,.88,"porcelain",5.11,-3.42,bevel=.017)
    profile_prism(rounded(1.16,1.48,.31),.884,.897,"tile",5.11,-3.42)
    box("clear",5.11,1.48,-2.48,1.60,1.37,.036,.014)
    for x in (4.31,5.91):tube("steel",(x,.86,-2.456),(x,2.2,-2.456),.025)
    blobs("porcelain",3.26,.56,-3.81,.65,.58,.71)
    box("porcelain",3.28,.98,-4.29,.65,.68,.31,.13)
    lathe("porcelain",3.25,.746,-3.72,[(0,.23),(.078,.299),(.095,.271)],19)
    lathe("tile",3.25,.844,-3.72,[(0,.211),(.011,.21)],19)
    box("oak_dark",3.16,.696,-1.85,1.16,.82,.64,.047)
    box("porcelain",3.16,1.144,-1.85,1.22,.09,.72,.07)
    box("tile",3.16,1.195,-1.84,.67,.027,.46,.106)
    box("glass",3.15,1.74,-2.18,.83,.83,.049,.156)
    appliance(5.29,.69,-1.13,.69,.84,.66,'porcelain')
    for i in range(3):box("linen",5.38,.47+i*.152,-.42,.72,.127,.27,.055)
    # Entry console and fabrics.
    box("wood",5.53,.76,2.82,1.10,.90,.47,.043)
    box("graphite",5.53,1.227,2.82,1.11,.075,.51,.029)
    plant(3.55,.29,2.8,1.05)
    box("ochre",4.24,.303,3.66,1.53,.027,.84,.10)
    for j in range(3):
        x=4.06+j*.55
        box("black",x,.379,4.01,.20,.12,.34,.069,.15)

def street():
    box("grass",0,-.105,0,43,.20,31,.08)
    box("asphalt",0,.017,5.5,41,.07,7.13,.017)
    box("asphalt",0,.011,9.38,41,.05,.62,.017)
    for z in (1.77,9.46):
        box("concrete",0,.085,z,41,.17,.28,.03)
        off=-1 if z<3 else 1
        box("stone",0,.097,z+off*1.14,41,.18,2.15,.036)
        for x in range(-20,21):
            for j in range(3):
                box("concrete",x+(.17 if j%2 else -.27),.192,z+off*(.31+.53*j),.94,.015,.508,.022,group="DetailNear")
    for x in range(-19,21,4):box("roadpaint",x,.059,5.56,2.10,.008,.09,.009)
    for j in range(8):box("roadpaint",1.8,.065,2.34+j*.87,1.86,.006,.38,.017)
    for x,z in [(-13.7,11.86),(-7.5,11.71),(7.62,11.63),(14.53,11.51),(-16.14,.15),(16.47,.47)]:
        tree(x,z,1)
        box('soil',x,.009,z,1.66,.02,1.43,.24)
    for x,z in [(-12.2,1.03),(9.82,1.03),(-15.3,10.33),(14.8,10.48)]:
        lathe('graphite',x,.2,z,[(0,.18),(.16,.18),(.25,.09),(3.23,.043)],15)
        tube('graphite',(x,3.39,z),(x+.52,3.42,z),.055,8)
        box('graphite',x+.52,3.38,z,.69,.18,.27,.082)
        box('warm',x+.55,3.282,z,.44,.022,.14,.025)
    for x,z,yaw in [(-11.4,10.48,0),(11.8,10.48,pi),(-15.3,1.03,0)]:
        seat(x,z,.2,yaw,'oak',True)
    # Bus stop shelter, seat, timetable and destination signage.
    for x in (5.55,8.9):
        tube("graphite",(x,.2,10.86),(x,2.68,10.86),.056)
        tube("graphite",(x,.2,11.75),(x,2.68,11.75),.056)
    box("clear",7.24,1.46,11.75,3.35,2.25,.055,.02)
    profile_prism([(-1.81,-.56),(1.8,-.56),(1.98,.63),(-1.98,.63)],2.65,2.79,"graphite",7.22,11.20,bevel=.043)
    seat(7.22,11.39,.21,0,"oak",True)
    box('bluegray',8.77,1.71,11.71,.23,.56,.08,.029)
    tube("graphite",(9.78,.19,11.34),(9.78,2.53,11.34),.04)
    box("bluegray",9.78,2.32,11.32,.42,.50,.088,.043)
    for x in (-10.37,10.51):
        lathe('graphite',x,.20,10.71,[(0,.16),(.07,.17),(.48,.19),(.54,.165)],14)
    for x in (-18,-16.25,-14.65,14.47,16.11,18.37):
        for j in range(3):
            blobs("leaf_light",x+j*.32,.52,12.58,.85,.81,.89,noise=.25)

UV_METRE={'brick':(2.,.75),'oak':(2.1,1.8),'oak_dark':(2.1,1.8),'asphalt':(2.85,2.85),'stone':(2.15,2.15),'plaster':(2.35,2.35),'concrete':(2.4,2.4),'sage':(.85,.85),'linen':(.8,.8),'wool':(.8,.8)}
def export(name, fn):
    B.clear()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    fn()
    counts=defaultdict(int)
    for (group,key),(vs,fs,sm) in B.items():
        mesh=bpy.data.meshes.new(f'{group}_{key}')
        mesh.from_pydata([(x,-z,y) for x,y,z in vs],[],fs)
        mesh.validate(verbose=False)
        mesh.update()
        uv=mesh.uv_layers.new(name="UVMap")
        scale=UV_METRE.get(key,(2.0,2.0))
        for p in mesh.polygons:
            if p.index<len(sm):p.use_smooth=sm[p.index]
            normal=p.normal
            axis=max(range(3),key=lambda j:abs(normal[j]))
            for li in p.loop_indices:
                v=mesh.vertices[mesh.loops[li].vertex_index].co
                u,v_=(v.y,v.z) if axis==0 else ((v.x,v.z) if axis==1 else (v.x,v.y))
                uv.data[li].uv=(u/scale[0],v_/scale[1])
        mesh.materials.append(mat(key))
        obj=bpy.data.objects.new(f'{group}_{key}',mesh)
        bpy.context.collection.objects.link(obj)
        counts['vertices']+=len(mesh.vertices); counts['triangles']+=sum(p.loop_total-2 for p in mesh.polygons)
    counts['batches']=len(B);counts['materials']=len({key for group,key in B})
    path=OUT/f'{name}.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,export_materials='EXPORT')
    counts['bytes']=path.stat().st_size
    print(f'ASSET {name}: {dict(counts)}',flush=True)
    return dict(counts)

if __name__=='__main__':
    import json
    counts={name:export(name,builder) for name,builder in [('house',house),('cafe',cafe),('apartment',apartment),('street',street)]}
    (OUT/'geometry.json').write_text(json.dumps(counts,indent=2)+'\n')
