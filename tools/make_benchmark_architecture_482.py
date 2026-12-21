"""Original CityChronicle architecture models: Blender background export, metres.
Rebuild with blender -b -t 2 --python tools/make_benchmark_architecture_482.py.
The old module supplies mesh utilities and unchanged architectural envelopes.
"""
import importlib.util
import json
from pathlib import Path
from math import sin, cos, pi, copysign

spec = importlib.util.spec_from_file_location("legacy_arch", Path(__file__).with_name("make_benchmark_architecture_481.py"))
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
m.OUT = Path(__file__).resolve().parents[1] / "src/benchmark/architecture482_assets"
m.OUT.mkdir(parents=True, exist_ok=True)
m.MAT.update({"boucle": ("d1ba9c", .94, 0), "terrazzo": ("e0d9cc", .72, 0),
              "smoke": ("253538", .20, .50), "olivecloth": ("64705a", .92, 0),
              "quilt": ("ab7761", .92, 0), "satin": ("e5dad0", .91, 0),
              "ribbed": ("938473", .83, 0)})
m.UV_METRE.update({"boucle":(.25,.25), "terrazzo":(.9,.9), "ribbed":(.6,.6)})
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
        piping("satin",s,.638,z+.075,.95,.75)
    soft("boucle",x-1.03,.595,z+.66,.99,.278,1.19)
    soft("boucle",x+1.55,.70,z+.02,.28,.50,.94)
    soft("olivecloth",x-1.03,.90,z-.045,.44,.42,.21,.70,.11)
    soft("quilt",x+1.28,.91,z-.095,.42,.42,.20,.70,-.18)
    soft("olivecloth",x+1.01,.83,z+.01,.40,.32,.24,.65,.16)
    fabric("quilt",x-1.04,.728,z+1.02,.76,.59,.14)

def apartment():
    box('concrete',0,.1,0,12.80,.20,9.52,.055)
    box('oak',-2.05,.24,1.15,8.42,.09,6.99,.022)
    box('oak',-3.65,.24,-2.30,5.27,.09,4.66,.025)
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
    for k in range(3):
        box("oak_dark",5.03+k*.43,1.43,2.70,.035,.22,.34,.016)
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
    fabric("satin",-4.25,.936,-2.53,2.15,1.80,.11)
    fabric("quilt",-4.25,.961,-2.08,2.14,.92,.14)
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
    box("oak_dark",5.94,1.61,2.535,.68,.97,.046,.103)
    box("smoke",5.94,1.61,2.563,.623,.912,.013,.091)
    box("steel",1.66,1.51,-4.47,.73,2.22,.63,.063)
    for yy,h in [(1.91,1.36),(.68,.74)]:
        box("steel",1.66,yy,-4.130,.71,h,.060,.032)
        tube("graphite",(1.375,yy-h*.27,-4.080),(1.375,yy+h*.28,-4.080),.016,10)
    cab(.83,.705,-.91,1.93,.77,.91,"oak",2)
    box("terrazzo",.83,1.172,-.91,2.13,.105,1.07,.061)
    for x in (.26,.84,1.42):
        tube("graphite",(x,2.85,-.96),(x,2.02,-.96),.008,8)
        m.lathe("brass",x,1.96,-.96,[(0,.15),(.031,.157),(.080,.125),(.14,.080)],24)
        m.lathe("warm",x,1.952,-.96,[(0,.111),(.009,.111)],18)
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
    box("smoke",3.14,1.65,-2.196,.87,.82,.036,.16)
    box("graphite",3.14,2.15,-2.199,.56,.046,.071,.018)
    box("warm",3.14,2.130,-2.170,.51,.017,.04,.008)
    box("porcelain",5.31,.716,-1.12,.66,.84,.64,.044)
    box("smoke",5.31,.663,-.781,.43,.43,.035,.213)
    ring("steel",5.31,.663,-.757,.223,.019)
    ring("graphite",5.31,.663,-.742,.183,.015)
    box("graphite",5.19,1.013,-.783,.223,.033,.024,.008)
    m.lathe("steel",5.52,1.028,-.770,[(0,.044),(.019,.044)],20)
    for i in range(3):soft("satin",5.34,1.18+i*.065,-1.12,.55,.102,.34,.59)
    # Visible fixture at each virtual illuminant. Retain only recessed beams
    # in the cutaway so fixed comparison cameras aren't obscured.
    for x,y,z in [(-3.5,2.55,2.57),(4.65,2.29,-2.35)]:
        m.lathe("graphite",x,y+.10,z,[(0,.195),(.054,.207),(.086,.20)],24)
        m.lathe("warm",x,y+.092,z,[(0,.17),(.009,.173)],20)

def house():
    m.house()
    for y in (3.14,5.78,8.42,11.06):
        for x in (-4.88,3.84):
            # Privacy louvres, interlocking bracket / separate cap surface.
            for i in range(10):
                box("oak_dark",x-.34+.077*i,y+.78,3.91,.036,1.33,.128,.006,group=FINE)
            for yy in (y+.14,y+1.42):box("graphite",x,yy,3.91,.77,.075,.17,.013)
        for bx in (-3.48,2.26):
            box("copper",bx,y-.218,4.54,3.38,.021,.038,.005,group=FINE)
    for x in (2.60,3.11,3.62):
        m.lathe("steel",x,13.93,-1.58,[(0,.14),(.38,.14),(.45,.19),(.54,.16)],20)
    for x in (-2.13,1.00):
        tube("brass",(x,2.76,3.49),(x,2.76,4.58),.014,8,FINE)
    box("terrazzo",-2.95,.312,4.83,1.42,.052,.66,.10)

def cafe():
    m.cafe()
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

if __name__=="__main__":
    stats={name:m.export(name,builder) for name,builder in [("apartment",apartment),("house",house),("cafe",cafe)]}
    (m.OUT/"geometry.json").write_text(json.dumps(stats,indent=2)+"\n")
