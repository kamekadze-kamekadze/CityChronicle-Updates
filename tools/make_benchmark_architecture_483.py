"""Original CityChronicle architecture models: Blender background export, metres.
Rebuild with blender -b -t 2 --python tools/make_benchmark_architecture_483.py.
The old module supplies mesh utilities and unchanged architectural envelopes.
"""
import importlib.util
import json
from pathlib import Path
from math import sin, cos, pi, copysign, sqrt
import random
import sys

spec = importlib.util.spec_from_file_location("legacy_arch", Path(__file__).with_name("make_benchmark_architecture_481.py"))
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
m.OUT = Path(__file__).resolve().parents[1] / "src/benchmark/architecture483_assets"
m.OUT.mkdir(parents=True, exist_ok=True)
m.MAT.update({"boucle": ("d1ba9c", .94, 0), "terrazzo": ("e0d9cc", .72, 0),
              "smoke": ("253538", .20, .50), "olivecloth": ("64705a", .92, 0),
              "quilt": ("ab7761", .92, 0), "satin": ("e5dad0", .91, 0),
              "ribbed": ("938473", .83, 0), "knit": ("92736a", .97, 0), "sateen": ("ab937d", .94, 0)})
m.UV_METRE.update({"boucle":(.25,.25), "terrazzo":(.9,.9), "ribbed":(.6,.6), "knit":(.40,.40), "sateen":(.34,.34), "foliage_olive":(.19,.42), "foliage_fresh":(.19,.42), "foliage_dark":(.19,.42)})
box, tube, plate, round_rect = m.box, m.tube, m.profile_prism, m.rounded
FINE = "DetailFine"

def soft(key, x,y,z, w,h,d, power=.43, angle=0., ripple=.015, group="Geometry"):
    """Closed upholstered mesh with curved corner transitions and edge inflation."""
    v=[(x,y-h*.5,z)]
    faces=[]
    n=24;r=14
    def sp(t,p): return copysign(abs(t)**p,t)
    for j in range(1,r):
        a=-pi*.5+pi*j/r
        for i in range(n):
            b=2*pi*i/n
            lift=1+ripple*sin(5*b+2*a)*cos(a)
            dx=w*.5*sp(cos(a),power)*sp(cos(b),power)
            dz=d*.5*sp(cos(a),power)*sp(sin(b),power)
            v.append((x+lift*(dx*cos(angle)-dz*sin(angle)),y+h*.5*sp(sin(a),power),z+lift*(dz*cos(angle)+dx*sin(angle))))
    v.append((x,y+h*.5,z))
    for i in range(n):
        b=(i+1)%n
        faces.append((0,1+i,1+b))
        for j in range(r-2):
            k=1+j*n
            faces.append((k+i,k+i+n,k+b+n,k+b))
        faces.append((len(v)-1,1+(r-2)*n+b,1+(r-2)*n+i))
    m.add(key,v,faces,group,True)

def fabric(key,x,y,z,w,d,fall=.05,curtain=False):
    """Quilt drapes over its far edge; curtains have vertical pleat folds."""
    v=[];f=[]
    n=36;r=24
    for j in range(r+1):
        u=j/r
        for i in range(n+1):
            t=i/n; crease=sin(7*pi*t)*(0.5+0.5*sin(pi*u))
            if curtain:
                v.append((x+(t-.5)*w*(.85+.15*u)+.014*sin(5*u),y-u*d+.016*sin(t*6)*u**7,z+fall*crease))
            else:
                over=max(0,u-.83)/.17
                v.append((x+(t-.5)*w+.014*sin(8*u),y+fall*(.32*crease*sin(u*8)-1.65*over**1.63),z+(u-.5)*d+.015*sin(8*t)))
    for j in range(r):
        for i in range(n):
            a=j*(n+1)+i
            quad=(a,a+n+1,a+n+2,a+1)
            f.append(quad)
    m.add(key,v,f,"Geometry",True)

def draped_cloth(key, x, z, width, length, top, support_w, support_front, fall, group):
    """Closed, single shell. In the support footprint even the underside clears
    the upholstery; curves only descend after crossing the support edge."""
    n,r=28,26
    thickness=.009 if key=="knit" else .032
    def blend(a):
        a=max(0,min(1,a)); return a*a*(3-2*a)
    v=[]
    for j in range(r+1):
        u=j/r
        for i in range(n+1):
            t=i/n
            xx=x+(t-.5)*width+.018*sin(u*6)*(2*t-1)**2
            zz=z+(u-.5)*length+.013*sin(8*t)*u**4
            side=blend((abs(xx-x)-support_w*.5)/max(.02, (width-support_w)*.5))
            tail=blend((zz-support_front)/max(.03, z+length*.5-support_front))
            over=max(side,tail)
            fold=.010*cos(11*pi*t+.80*sin(9*u))*(.60+.40*sin(pi*u)) + .006*sin(u*18+6*t) + .009*sin(pi*t)**2
            yy=top+fold+(.018*sin(6*pi*t+3*u)-fall)*over
            if abs(xx-x)<=support_w*.5 and zz<=support_front:
                assert yy-thickness>=top-.048, "fabric lower shell penetrates its support clearance"
            v.append((xx,yy,zz))
    size=len(v); v += [(xx,yy-thickness,zz) for xx,yy,zz in v]
    fs=[]
    for j in range(r):
        for i in range(n):
            a=j*(n+1)+i
            quad=(a,a+n+1,a+n+2,a+1)
            fs.append(quad)
            fs.append(tuple(p+size for p in reversed(quad)))
    border=list(range(n+1))+[j*(n+1)+n for j in range(1,r+1)]+[r*(n+1)+i for i in range(n-1,-1,-1)]+[j*(n+1) for j in range(r-1,0,-1)]
    for a,b in zip(border,border[1:]+border[:1]):
        fs.append((a,b,b+size,a+size))
    m.add(key,v,fs,group,True)

def foliage(x,y,z,l,w,az,tilt,key,group="Geometry"):
    """Cambered, lanceolate leaf with silhouette serrations and an explicit vein."""
    V=[]; F=[]
    ax,azx=cos(az),sin(az); bx,bz=-azx,ax
    steps=4 if group in ("TreeLeaves",FINE,"ShrubLeaves") else 6
    for i in range(steps+1):
        t=i/steps
        for j in (-1,0,1):
            width=w*(.026+.974*sin(pi*t)**.81)*(1-.17*(i%2))*j
            h=y+l*(tilt*t+.18*sin(pi*t))-.22*abs(width)
            V.append((x+ax*l*t+bx*width,h,z+azx*l*t+bz*width))
    for i in range(steps):
        for j in range(2):
            k=i*3+j
            F.append((k,k+3,k+4,k+1)) # Blender exports this as two-sided.
    m.add(key,V,F,group,False)

def leafy_plant(x,y,z,s=1):
    rng=random.Random(round(x*100)+round(z*100)*31)
    m.lathe("ceramic",x,y,z,[(0,.16*s),(.022*s,.18*s),(.34*s,.231*s),(.355*s,.224*s)],18)
    m.lathe("soil",x,y+.334*s,z,[(0,.198*s),(.015*s,.199*s)],18)
    for i in range(13):
        a=i*2.399
        h=s*(.19+.30*rng.random())
        xx=x+cos(a)*h*.52; zz=z+sin(a)*h*.52
        yy=y+s*.35+h
        tube("bark",(x,y+s*.34,z),(xx,yy,zz),.0052*s,5)
        for i2 in range(3):
            az=a+(i2-1)*1.24
            foliage(xx,yy,zz,s*(.225+.09*rng.random()),s*(.057+.03*rng.random()),az,.20 if i2%2 else -.16,("foliage_fresh","foliage_olive","foliage_dark")[(i+i2)%3])

def leafy_tree(x,z,s=1):
    rng=random.Random(round(x*100)+round(z*100)*31)
    m.lathe("bark",x,.17,z,[(0,.14*s),(.66*s,.116*s),(1.75*s,.085*s),(2.43*s,.048*s),(3.15*s,.018*s)],10)
    for b in range(8):
        az=b*2.399
        yy=1.38+s*.123*b
        dx,dz=cos(az),sin(az)
        reach=(1.31-.055*b)*s
        p=(x+.55*reach*dx,yy+.65*s,z+.55*reach*dz)
        end=(x+reach*dx,yy+1.19*s,z+reach*dz)
        tube("bark",(x,yy,z),p,.048*s,6)
        tube("bark",p,end,.029*s,6)
        for j in range(7):
            u=.33+j*.104
            a=az+(j%2-.5)*1.7
            start=tuple(p[k]+(end[k]-p[k])*u for k in range(3))
            tip=(start[0]+cos(a)*.43*s,start[1]+(.20+.39*rng.random())*s,start[2]+sin(a)*.43*s)
            tube("bark",start,tip,.011*s,5)
            for k in range(7):
                angle=a+k*2.399
                t=.44+k*.077
                pt=tuple(start[v]+(tip[v]-start[v])*t for v in range(3))
                foliage(*pt,(.28+.12*rng.random())*s,(.095+.041*rng.random())*s,angle,rng.uniform(-.55,.62),("foliage_fresh","foliage_olive","foliage_dark")[(b+j+k)%3], "TreeLeaves" if k<5 else FINE)

m.MAT.update({"foliage_fresh":("778c4f",.86,0), "foliage_olive":("546c43",.91,0), "foliage_dark":("3d563e",.89,0)})
m.plant=leafy_plant
m.tree=leafy_tree

def basin(key,x,y,z,w,d,depth=.17,toilet=False):
    """Recessed sanitary shell; five stitched rings, non-coplanar bowl interior."""
    rings=[(1,-depth*.88),(1,-.018),(.92,0),(.73,-.018),(.47,-depth),(.15,-depth)]
    v=[];f=[]
    for s,h in rings:
        for i in range(32):
            a=2*pi*i/32
            xx=copysign(abs(cos(a))**(.91 if toilet else .58),cos(a))
            zz=copysign(abs(sin(a))**(.94 if toilet else .58),sin(a))
            v.append((x+w*.5*s*xx,y+h,z+d*.5*s*zz))
    for j in range(len(rings)-1):
        for i in range(32):
            k=j*32+i;n=j*32+(i+1)%32
            f.append((k,k+32,n+32,n))
    f.append(tuple(reversed(range(len(v)-32,len(v)))))
    m.add(key,v,f,"Geometry",True)
    m.lathe("steel",x,y-depth+.002,z,[(0,.029),(.008,.029)],16)
    for i in range(-1,2):
        box("black",x+i*.012,y-depth+.012,z,.003,.003,.020,group=FINE)

def arc(key, x,y,z, r, t=.016, rotate=False):
    for i in range(16):
        a=i*pi/16;b=(i+1)*pi/16
        pts=[(x+r*cos(j),y+r*sin(j),z) if rotate else (x,y+r*sin(j),z+r*cos(j)) for j in (a,b)]
        tube(key,*pts,t,9)

def ring(key,x,y,z,r,t=.018,group="Geometry"):
    for i in range(28):
        a=i*2*pi/28;b=(i+1)*2*pi/28
        tube(key,(x+r*cos(a),y+r*sin(a),z),(x+r*cos(b),y+r*sin(b),z),t,6,group)

def handle(x,y,z,w=.14,key="brass"):
    for q in (-w/2,w/2): tube(key,(x+q,y,z),(x+q,y,z+.031),.009,7)
    tube(key,(x-w/2,y,z+.031),(x+w/2,y,z+.031),.010,8)

def cab(x,y,z,w,h,d,key="sage",drawers=2):
    box("oak_dark",x,y,z,w,h,d,.016)
    for k in range(drawers):
        fy=y+(h/drawers)*(k-(drawers-1)*.5)
        box(key,x,fy,z+d/2+.018,w-.025,h/drawers-.021,.042,.014)
        handle(x,fy+.048,z+d/2+.041,min(.16,w*.45))

def piping(key,x,y,z,w,d):
    p=round_rect(w,d,min(w,d)*.16,5)
    for (a,b),(c,e) in zip(p,p[1:]+p[:1]):tube(key,(x+a,y,z+b),(x+c,y,z+e),.007,6,FINE)

def sectional(x,z):
    """Curved sculpted seat shapes are independent of the wooden frame."""
    box("oak_dark",x,.45,z,3.08,.20,.93,.12)
    box("oak_dark",x-1.04,.45,z+.79,1.00,.20,1.56,.12)
    for dx in (-1.35,1.35):
        for dz in (-.33,.32):tube("oak_dark",(x+dx,.294,z+dz),(x+dx,.45,z+dz),.047,8)
    for i in range(3):
        s=x+(i-1)*.96
        soft("boucle",s,.59,z+.09,.99,.27,.78)
        soft("boucle",s,.87,z-.34,.985,.72,.34,.42,.03*(i-1))
        # Seam follows the cushion panel instead of slicing through its top.
    soft("boucle",x-1.03,.595,z+.66,.99,.278,1.19)
    soft("boucle",x+1.55,.70,z+.02,.28,.50,.94)
    soft("olivecloth",x-1.03,.90,z-.045,.44,.42,.21,.70,.11)
    soft("quilt",x+1.28,.91,z-.095,.42,.42,.20,.70,-.18)
    soft("olivecloth",x+1.01,.83,z+.01,.40,.32,.24,.65,.16)
    draped_cloth("knit",x-1.03,z+1.076,1.12,1.16,.764,.99,z+1.255,.22,"SofaThrow")

def apartment():
    box('concrete',0,.1,0,12.80,.20,9.52,.055)
    # One continuous plank slab replaces two coplanar intersecting floor faces.
    box('oak',-2.04,.24,.01,8.40,.09,9.30,.019)
    box('terrazzo',4.25,.241,-2.59,4.02,.09,4.05,.018)
    box('stone',4.26,.241,1.72,4.01,.09,4.52,.021)
    # Correct architectural apertures; south is open for the comparison camera.
    for a,b in [(-6.24,-5.52),(-3.18,-.89),(1.64,6.24)]:
        m.doorwall(a,-4.62,b,-4.62)
    for x,w in [(-4.35,2.34),(.376,2.51)]:
        box('plaster',x,.49,-4.62,w,.54,.15,.012)
        box('plaster',x,2.67,-4.62,w,.34,.15,.014)
        # Transparent comparison windows have open areas as well as glazing.
        m.frame(x,1.65,-4.61,w-.03,1.89,'clear')
        box('oak',x,.766,-4.49,w+.17,.079,.38,.016)
        tube('graphite',(x-w*.64,2.67,-4.30),(x+w*.64,2.67,-4.30),.014,9)
        for s in (-1,1): fabric("satin",x+s*w*.47,2.65,-4.31,.56,2.33,.049,True)
    for q in [(-6.29,-4.64,-6.29,.55),(6.29,-4.64,6.29,-1.09),(2.19,-4.6,2.19,-1.47),(-1.13,-4.6,-1.13,-1.47)]:
        m.doorwall(*q)
        a,b,c,d=q
        m.wall("oak_dark",a-.019,b+.022,c-.019,d+.022,.29,.075,.13)
    for x in (-5.87,-2.26,1.81,3.89,5.72):
        box("porcelain",x,.465,-4.51,.127,.080,.025,.01,group=FINE)
        for dx in (-.027,.027):box("black",x+dx,.465,-4.49,.008,.020,.012,.001,group=FINE)
    # Entry, shoe storage, glazed vestibule door and framed artwork.
    cab(5.46,.64,2.91,1.26,.66,.44,"olivecloth",3)
    box("terrazzo",5.46,1.007,2.92,1.29,.064,.48,.018)
    box("wool",4.53,.301,3.49,2.18,.025,1.16,.12)
    m.plant(3.30,.29,3.0,1.04)
    # Entry art and mirror are fixed on a backing partition, not free-hanging.
    box("plaster",5.51,1.504,2.470,1.57,2.44,.106,.012,group="EntryWall")
    box("oak_dark",5.51,.354,2.531,1.56,.128,.028,.006,group="EntryWall")
    for k in range(2):
        box("oak_dark",4.96+k*.41,1.50,2.539,.31,.32,.030,.012,group="EntryWall")
        box("linen",4.96+k*.41,1.50,2.558,.262,.28,.012,.007,group="EntryWall")
    # Lounge: hand-upholstered sectional, compression-seamed chair and soft rug.
    box("ribbed",-3.54,.310,1.62,4.59,.031,3.16,.19)
    for i in range(56):
        x=-5.62+i*.077
        tube("satin",(x,.32,3.01),(x-.013*sin(i),.324,3.18),.0047,5,FINE)
    sectional(-3.64,.55)
    box("oak_dark",-5.23,.44,2.34,.72,.18,.76,.10,.20)
    soft("quilt",-5.23,.58,2.35,.77,.32,.82,.46,.20)
    soft("quilt",-5.19,.84,2.08,.77,.63,.31,.45,.20)
    soft("satin",-5.20,.78,2.28,.35,.32,.17,.56,.20)
    m.standing_lamp(-5.37,.18)
    plate(round_rect(1.53,.79,.34,8),.687,.759,"terrazzo",-3.25,2.01,.14,bevel=.023)
    plate(round_rect(.42,.51,.10,6),.296,.70,"oak_dark",-3.30,2.04,.14,bevel=.032)
    m.mug(-3.52,.765,2.11);m.mug(-3.25,.765,2.02,"ceramic")
    box("oak_dark",-1.41,.51,2.21,.51,.41,2.07,.038)
    for z in (1.55,2.21,2.87):
        box("ribbed",-1.676,.54,z,.031,.31,.61,.019)
        for i in range(15):
            box("oak",-1.700,.54,z-.273+i*.039,.013,.25,.007,group=FINE)
    box("black",-1.42,1.25,2.21,.093,1.035,1.78,.031)
    box("smoke",-1.472,1.25,2.21,.010,.985,1.727,.026)
    m.plant(-5.83,.29,3.91,1.32)
    # Bed: real layers, upholstered headboard, pillow/piping and overhanging duvet.
    box("wool",-4.28,.307,-2.46,3.76,.031,3.56,.21)
    box("oak_dark",-4.25,.47,-2.71,2.16,.30,2.29,.11)
    soft("boucle",-4.25,.73,-2.71,2.02,.27,2.19,.48)
    for i in range(5):
        soft("olivecloth",-4.25+(i-2)*.42,1.11,-3.82,.45,1.04,.22,.36)
    for x in (-4.77,-3.74):
        soft("satin",x,.933,-3.42,.81,.21,.51,.62,.06)
        piping("boucle",x,.92,-3.42,.787,.49)
        soft("boucle",x,.938,-3.13,.70,.17,.32,.66,-.05)
    draped_cloth("sateen",-4.25,-2.425,2.26,1.87,.916,2.02,-1.615,.236,"BedDuvet")
    for x in (-5.68,-2.84):
        cab(x,.564,-3.64,.58,.52,.55,"oak",2)
        m.lathe("brass",x,.83,-3.63,[(0,.117),(.041,.111),(.052,.018),(.27,.018)],18)
        m.lampshade(x,1.12,-3.63,'satin',.19)
    for z in (-3.82,-3.03):
        box("oak_dark",-1.79,1.34,z,1.02,2.09,.75,.032)
        box("oak",-2.309,1.34,z,.031,1.98,.725,.018)
        tube("brass",(-2.34,1.04,z-.23),(-2.34,1.45,z-.23),.012,8)
    # Cabinet fronts, worktop channels, deep sink and indirect light strip.
    for x in (-.63,.05,.73,1.41):
        cab(x,.695,-3.93,.663,.79,.67,"olivecloth",3 if x != .73 else 2)
    # Two separated slabs: negative sink space.
    box("terrazzo",-.83,1.126,-3.93,.29,.085,.76,.020)
    box("terrazzo",.839,1.126,-3.93,1.78,.085,.76,.020)
    for sz in (-4.244,-3.609):box("terrazzo",-.38,1.126,sz,.68,.085,.145,.013)
    basin("steel",-.38,1.163,-3.92,.68,.53,.15)
    tube("steel",(-.40,1.16,-4.227),(-.40,1.44,-4.227),.016,10)
    arc("steel",-.40,1.44,-4.08,.147,.016)
    box("smoke",1.02,1.179,-3.92,.59,.018,.52,.026)
    for x in (.87,1.17):
        for z in (-4.065,-3.78):m.lathe("graphite",x,1.191,z,[(0,.100),(.009,.100)],24)
    for x in (-.56,.16,.88):
        box("oak",x,2.062,-4.39,.69,.49,.38,.021)
        handle(x,1.88,-4.185,.117)
    box("warm",.15,1.804,-4.21,1.96,.012,.026,.004)
    box("steel",1.03,1.65,-4.14,.63,.060,.46,.026)
    box("steel",1.03,1.86,-4.34,.24,.38,.17,.019)
    for j in range(9):
        box("graphite",.83+j*.048,1.618,-4.105,.013,.013,.25,.001,group=FINE)
    # Fitted oven under the hob; thick window and projecting pull bar.
    box("black",.77,.696,-3.560,.59,.65,.105,.026)
    box("smoke",.77,.674,-3.502,.49,.44,.016,.031)
    handle(.77,.927,-3.500,.39,"steel")
    box("steel",.77,.987,-3.502,.52,.078,.019,.007)
    for x in (.59,.95):
        box("black",x,.986,-3.487,.046,.046,.021,.018,group=FINE)
    # An inset hall mirror and tactile frames separate entry from living.
    box("oak_dark",5.94,1.61,2.535,.57,.91,.046,.103,group="EntryWall")
    box("smoke",5.94,1.61,2.563,.517,.858,.013,.091,group="EntryWall")
    box("steel",1.66,1.51,-4.47,.73,2.22,.63,.063)
    for yy,h in [(1.91,1.36),(.68,.74)]:
        box("steel",1.66,yy,-4.130,.71,h,.060,.032)
        tube("graphite",(1.375,yy-h*.27,-4.080),(1.375,yy+h*.28,-4.080),.016,10)
    cab(.83,.705,-.91,1.93,.77,.91,"oak",2)
    box("terrazzo",.83,1.172,-.91,2.13,.105,1.07,.061)
    for x in (.26,.84,1.42):
        tube("graphite",(x,2.85,-.96),(x,2.02,-.96),.008,8,"CeilingCutaway")
        m.lathe("brass",x,1.96,-.96,[(0,.15),(.031,.157),(.080,.125),(.14,.080)],24,group="CeilingCutaway")
        m.lathe("warm",x,1.952,-.96,[(0,.111),(.009,.111)],18,group="CeilingCutaway")
    plate(round_rect(1.50,.86,.37,8),1.03,1.10,"oak",.65,1.53,bevel=.029)
    for x in (.08,1.22):
        for z in (1.23,1.84):tube("oak_dark",(x,.290,z),(x,1.07,z),.033,9)
    m.seat(-.43,1.59,.285,pi*.5,key="olivecloth")
    m.seat(1.70,1.59,.285,-pi*.5,key="olivecloth")
    m.mug(.65,1.103,1.43);m.mug(.89,1.103,1.51,"ceramic")
    # Bathroom: fitted shower, glass panel, vanity bowl, open toilet profile.
    box("tile",5.42,1.45,-4.501,1.59,2.33,.063,.018)
    box("terrazzo",5.37,.328,-3.60,1.7,.084,1.61,.078)
    box("black",5.38,.374,-4.198,1.20,.012,.039,.006)
    box("clear",5.24,1.26,-2.794,1.42,1.81,.017,.005)
    for x in (4.53,5.95):
        tube("graphite",(x,.40,-2.794),(x,2.19,-2.794),.015,9)
    tube("graphite",(4.54,2.16,-2.794),(5.94,2.16,-2.794),.019,9)
    tube("steel",(5.91,1.10,-3.84),(5.91,2.14,-3.84),.020,10)
    tube("steel",(5.91,2.14,-3.84),(5.54,2.14,-3.84),.018,10)
    m.lathe("steel",5.54,2.085,-3.84,[(0,.130),(.02,.144),(.052,.083)],28)
    m.lathe("black",5.54,2.074,-3.84,[(0,.121),(.011,.114)],22)
    for q in range(9):
        a=2*pi*q/9
        m.lathe("steel",5.54+.085*cos(a),2.071,-3.84+.085*sin(a),[(0,.008),(.006,.008)],6,group=FINE)
    soft("porcelain",3.31,.485,-3.81,.48,.41,.60,.48)
    box("porcelain",3.31,.77,-4.21,.54,.75,.31,.09)
    basin("porcelain",3.31,.727,-3.69,.56,.66,.22,True)
    cab(3.13,.705,-1.82,1.14,.65,.60,"oak",2)
    box("terrazzo",3.13,1.035,-1.82,1.20,.077,.69,.055)
    basin("porcelain",3.13,1.147,-1.80,.64,.47,.12)
    tube("steel",(3.15,1.073,-2.098),(3.15,1.31,-2.098),.017,10)
    arc("steel",3.15,1.31,-1.986,.109,.017)
    box("plaster",3.12,1.304,-2.285,1.18,2.04,.110,.012,group="VanityWall")
    box("graphite",3.14,1.65,-2.218,.94,.89,.040,.17,group="VanityWall")
    box("smoke",3.14,1.65,-2.185,.87,.82,.036,.16,group="VanityWall")
    box("graphite",3.14,2.15,-2.195,.56,.046,.071,.018,group="VanityWall")
    box("warm",3.14,2.130,-2.163,.51,.017,.04,.008,group="VanityWall")
    box("porcelain",5.31,.716,-1.12,.66,.84,.64,.044)
    box("smoke",5.31,.663,-.781,.43,.43,.035,.213)
    ring("steel",5.31,.663,-.757,.223,.019)
    ring("graphite",5.31,.663,-.742,.183,.015)
    box("graphite",5.19,1.013,-.783,.223,.033,.024,.008)
    m.lathe("steel",5.52,1.028,-.770,[(0,.044),(.019,.044)],20)
    for i in range(3):soft("satin",5.34,1.18+i*.065,-1.12,.55,.102,.34,.59)
    # Visible fixture at each virtual illuminant. Retain only recessed beams
    # in the cutaway so fixed comparison cameras aren't obscured.
    # Eye level restores the room envelope with its physical attachments.
    # The overview hides all of these faces together.
    box("plaster",0,2.88,0,12.69,.14,9.37,.003,group="CeilingCutaway")
    box("plaster",-6.29,1.546,2.59,.148,2.51,4.191,.005,group="CeilingCutaway")
    box("oak_dark",-6.203,.365,2.59,.027,.128,4.17,.004,group="CeilingCutaway")
    box("plaster",6.29,1.546,1.78,.148,2.51,5.82,.005,group="CeilingCutaway")
    for a,b in [(-6.29,-5.1),(-2.1,6.29)]:
        m.wall("plaster",a,4.61,b,4.61,1.546,2.51,.147,"CeilingCutaway")
    box("plaster",-3.60,.505,4.61,3,.43,.149,.005,group="CeilingCutaway")
    box("plaster",-3.60,2.68,4.61,3,.25,.149,.005,group="CeilingCutaway")
    m.frame(-3.6,1.63,4.613,2.96,1.81,"clear","CeilingCutaway")
    box("oak",-3.6,.718,4.56,3.10,.061,.23,.012,group="CeilingCutaway")
    for x,y,z in [(-3.5,2.55,2.57),(4.65,2.29,-2.35)]:
        tube("graphite",(x,y+.18,z),(x,2.88,z),.016,8,"CeilingCutaway")
        m.lathe("graphite",x,y+.10,z,[(0,.195),(.054,.207),(.086,.20)],24,group="CeilingCutaway")
        m.lathe("warm",x,y+.092,z,[(0,.17),(.009,.173)],20,group="CeilingCutaway")

def house(floors=5, dual_entry=False):
    m.house(floors, dual_entry)
    cut=2.64*(5-floors)
    for y in (3.14,5.78,8.42,11.06)[:floors-1]:
        for x in (-4.88,3.84):
            # Privacy louvres, interlocking bracket / separate cap surface.
            for i in range(10):
                box("oak_dark",x-.34+.077*i,y+.78,3.91,.036,1.33,.128,.006,group=FINE)
            for yy in (y+.14,y+1.42):box("graphite",x,yy,3.91,.77,.075,.17,.013)
        for bx in (-3.48,2.26):
            box("copper",bx,y-.218,4.54,3.38,.021,.038,.005,group=FINE)
    for x in (2.60,3.11,3.62):
        m.lathe("steel",x,13.93-cut,-1.58,[(0,.14),(.38,.14),(.45,.19),(.54,.16)],20)
    for x in (-2.13,1.00):
        tube("brass",(x,2.76,3.49),(x,2.76,4.58),.014,8,FINE)
    box("terrazzo",-2.95,.312,4.83,1.42,.052,.66,.10)

def cafe_equipment():
    # References: generic three-group commercial espresso workstations; this
    # original geometry has no commercial logo or trademark.
    x,z=-2.03,-1.37
    shape=[(-.58,-.29),(.54,-.29),(.58,-.235),(.58,.12),(.52,.22),(-.53,.22),(-.58,.16)]
    plate(shape,1.37,1.765,"steel",x,z,bevel=.053)
    for dx in (-.54,.52):
        box("teal",x+dx,1.56,z+.013,.091,.42,.59,.043)
    plate(round_rect(1.15,.66,.13,8),1.151,1.225,"graphite",x,z+.094,bevel=.024)
    plate(round_rect(1.02,.33,.095,7),1.226,1.254,"steel",x,z+.239,bevel=.009)
    # Exposed drain tray slots, rocker switches, shot groups and steam wands.
    for i in range(27):
        q=x-.48+i*.036
        box("black",q,1.257,z+.238,.010,.007,.272,.002,group=FINE)
    box("graphite",x,1.657,z+.224,1.04,.166,.041,.028)
    for dx in (-.32,0,.32):
        gx=x+dx
        m.lathe("steel",gx,1.440,z+.206,[(0,.077),(.026,.083),(.088,.073)],24)
        tube("brass",(gx,1.455,z+.22),(gx-.025,1.455,z+.33),.016,10)
        tube("graphite",(gx-.025,1.455,z+.33),(gx-.052,1.455,z+.47),.021,10)
        for front in (-.033,.033):
            tube("steel",(gx+front,1.449,z+.205),(gx+front,1.415,z+.225),.012,8)
        for j in range(3):
            box("warm" if j==1 else "graphite",gx-.057+j*.057,1.66,z+.253,.036,.027,.012,.011)
    for dx in (-.425,.49):
        tube("steel",(x+dx,1.602,z+.27),(x+dx,1.385,z+.33),.014,10)
        tube("steel",(x+dx,1.385,z+.33),(x+dx+.031,1.305,z+.393),.012,10)
    for tx in (-2.33,-2.02,-1.71):
        m.mug(tx,1.254,z+.334,"porcelain")
    gx,gz=-2.92,-1.31
    m.lathe("graphite",gx,1.151,gz,[(0,.139),(.033,.155),(.238,.120),(.401,.133),(.418,.106)],22)
    m.lathe("smoke",gx,1.562,gz,[(0,.087),(.067,.132),(.270,.116),(.289,.126)],22)
    m.lathe("black",gx,1.853,gz,[(0,.134),(.032,.121)],20)
    box("steel",gx,1.451,gz+.122,.16,.085,.079,.018)
    box("graphite",gx,1.218,gz+.141,.162,.086,.042,.016)
    box("wood",-.11,1.222,-1.18,1.40,.12,.70,.058)
    # Bakery case is a closed strip of shaped safety glass, not two unjoined
    # orthogonal planes; the rim's radius follows the bent glass.
    profile=[(1.285,-.84),(1.565,-.84),(1.68,-.90),(1.746,-1.01),(1.765,-1.18),(1.765,-1.51)]
    vs=[];faces=[]
    for y,pz in profile: vs.extend(((-.787,y,pz),(.567,y,pz)))
    for i in range(0,len(vs)-2,2): faces.append((i,i+1,i+3,i+2))
    m.add("clear",vs,faces,"Geometry",True)
    for px in (-.788,.565):
        for (y,pz),(e,qz) in zip(profile,profile[1:]):
            tube("brass",(px,y,pz),(px,e,qz),.012,8)
    for zz,yy in [(-1.51,1.76),(-.84,1.29)]:
        tube("brass",(-.79,yy,zz),(.57,yy,zz),.011,8)
    plate(round_rect(1.25,.40,.07,5),1.414,1.444,"clear",-.11,-1.219,bevel=.009)
    for row in range(2):
        for i in range(5):
            cx=-.624+i*.248; cy=1.289+row*.155; cz=-1.18-row*.067
            fill="coffee" if i%2 else "cake"
            m.lathe(fill,cx,cy,cz,[(0,.064),(.021,.077),(.049,.081),(.067,.073)],14)
            m.lathe("ivory",cx,cy+.065,cz,[(0,.055),(.025,.041),(.038,.026)],12)
            m.lathe("copper",cx,cy+.099,cz,[(0,.015),(.014,.013)],7,group=FINE)
    px,pz=1.16,-1.09
    box("black",px,1.185,pz,.34,.069,.295,.033)
    tube("graphite",(px,1.209,pz),(px,1.353,pz+.015),.032,10)
    box("teal",px,1.378,pz+.035,.35,.16,.060,.015)
    box("smoke",px,1.379,pz+.070,.306,.123,.018,.011)
    box("warm",px-.084,1.399,pz+.081,.12,.011,.004,.003)

def cafe():
    # Keep measured 0.4.8.2 camera spaces and seating. Replace solid blob leaves
    # only, then add more legible detail where inspected close up.
    blob=m.blobs
    def cafe_blob(k,x,y,z,w,h,d,*args,**kwargs):
        if k in ("leaf","leaf_light"):
            for j in range(20):
                a=j*2.399
                foliage(x+.32*w*cos(a),y+(j%4)*.05,z+.31*d*sin(a),.22+.015*(j%3),.066,a,(-.3+.13*(j%7)),("foliage_fresh","foliage_olive","foliage_dark")[j%3])
        else: blob(k,x,y,z,w,h,d,*args,**kwargs)
    m.blobs=cafe_blob
    try: m.cafe(equipment=cafe_equipment)
    finally: m.blobs=blob
    for x,k in [(-3.17,"satin"),(-2.56,"olivecloth"),(-1.97,"quilt")]:
        soft(k,x,.767,-3.57,.37,.35,.17,.65,.09)
    for x in (-2.89,-1.55,1.35,3.44):
        for z in (3.43,3.54):
            box("copper",x,.274,z,.31,.012,.028,.012,group=FINE)
    for x in (-4.70,-4.27,-3.84):
        m.lathe("clear",x,.793,-2.76,[(0,.08),(.13,.087),(.25,.077),(.263,.085)],18)
        m.lathe("brass",x,1.05,-2.76,[(0,.092),(.021,.093),(.044,.063)],16)
    for x in (.27,.53,.79,1.05):
        m.mug(x,1.12,-3.65,"porcelain")
        tube("steel",(x,1.11,-3.68),(x-.076,1.17,-3.83),.005,7,FINE)
    for i in range(15):
        box("oak_dark",3.22,.58,-2.46+.066*i,.045,.53,.018,.003,group=FINE)

def street():
    blob=m.blobs
    def foliage_patch(key,x,y,z,w,h,d,*args,**kwargs):
        if not key.startswith("leaf"): return blob(key,x,y,z,w,h,d,*args,**kwargs)
        for i in range(23):
            az=i*2.399
            foliage(x+.25*w*cos(az),y+.045*(i%5),z+.24*d*sin(az),.29,.093,az,.15+.06*(i%6),("foliage_fresh","foliage_olive","foliage_dark")[i%3],"ShrubLeaves")
    m.blobs=foliage_patch
    try: m.street()
    finally: m.blobs=blob

if __name__=="__main__":
    builds={"apartment":apartment,"house":house,"cafe":cafe,"street":street}
    selected=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else list(builds)
    inventory=m.OUT/"geometry.json"
    stats=json.loads(inventory.read_text()) if inventory.exists() else {}
    stats.update({name:m.export(name,builds[name]) for name in selected})
    inventory.write_text(json.dumps(stats,indent=2)+"\n")
