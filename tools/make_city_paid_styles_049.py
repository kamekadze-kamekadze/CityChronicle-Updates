"""Author differentiated paid furniture styles using the 483 modeling pipeline.
Units are metres; contact points are supplied in GLTF local coordinates.
No base asset or purchased SKU / layout / price is changed.
"""
import importlib.util, json, math
from pathlib import Path
from math import sin,cos,pi
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('a483',HERE/'make_benchmark_architecture_483.py')
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=HERE.parent/'src/assets/city_original_049/furniture'
box,tube,lathe,soft,piping,handle=a.box,a.tube,m.lathe,a.soft,a.piping,a.handle
F='DetailFine'
contacts={}
def feet(w,d,h,i):
    if i==3:
        lathe('oak_dark',0,0,0,[(0,min(w,d)*.36),(.035,min(w,d)*.38),(.08,.105),(h,.073)],28)
    elif i==4:
        box('oak_dark',0,h*.5,0,w*.88,h,d*.85,.06)
        box('brass',0,.04,0,w*.91,.07,d*.88,.028)
    else:
        for x in [-w*.39,w*.39]:
            for z in [-d*.37,d*.37]:
                tube('oak' if i==1 else 'graphite',(x*1.08,.017,z*1.08),(x,h,z),.035,12)
            if i==2:tube('graphite',(x,.035,-d*.41),(x,.035,d*.41),.025,8)
def seating(key,i):
    w,d={'sofa':(3.25,1.4),'chair':(.96,.9),'bench':(1.65,.64),'pouf':(.75,.75)}[key]
    seat=.61 if key!='pouf' else .60
    feet(w,d,.26,i)
    circular=key=='pouf' and i in (1,3,4)
    if circular:
        lathe('oak_dark',0,.25,0,[(0,w*.43),(.1,w*.45)],32)
        soft('boucle',0,.44,0,w,.32,d,.83)
        soft('olivecloth',0,.55,0,w*.97,.12,d*.97,.94)
        for k in range(5 if i==4 else 1):
            angle=k*2*pi/5;rr=.18 if i==4 else 0
            lathe('brass',rr*cos(angle),.61,rr*sin(angle),[(0,.015),(.006,.022)],14)
        contacts['seat']=[0,.61,0]
        return
    box('oak_dark',0,.35,0,w*.97,.18,d*.92,.07)
    box('brass' if i==4 else 'oak',0,.438,0,w*.97,.045,d*.92,.014)
    n=[0,2,3,2,4][i] if key=='sofa' else 1
    armw=.12 if key in ('chair','sofa') else 0
    avail=w-2*armw-.07
    cushion_d=d*(.72 if key in ('chair','sofa') or key=='bench' and i>=3 else .91)
    for k in range(n):
        x=(k+.5-n/2)*avail/n
        soft('boucle',x,.525,.075,avail/n-.018,.17,cushion_d,.39 if i!=3 else .63)
        piping('linen',x,.535,.075,avail/n-.052,cushion_d-.045)
        if key in ('chair','sofa') or key=='bench' and i>=3:
            h=[0,.53,.45,.74,.65][i]
            soft('quilt',x,seat+h/2,-d*.39,avail/n-.023,h,.22,.45 if i!=3 else .66)
            if i>=3:
                soft('sateen',x,.89,-d*.25,.23,.25,.07,.68)
    if key in ('chair','sofa'):
        for direction in (-1,1):
            x=direction*(w*.5-armw*.56-.015)
            if i==2:
                for z in (-d*.37,d*.34):tube('graphite',(x,.34,z),(x,.80,z),.034,12)
                box('oak',x,.805,0,.115,.09,d*.82,.037)
            else:
                soft('quilt',x,.69,0,.18,.40,d*.93,.56 if i==3 else .36)
                piping('linen',x,.69,0,.16,d*.90)
    if key=='bench' and i==1:
        for k in range(6):box('oak',0,.628,(k-2.5)*d*.145,w*.98,.044,d*.111,.014)
        seat=.65
    contacts['seat']=[-.5*avail/n if n%2==0 else 0,seat,.11]
def bed(i):
    w,d=2.4,2.35
    feet(w,d,.27,i)
    box('oak_dark',0,.41,0,w,.27,d,.07)
    soft('satin',0,.67,0,w*.95,.28,d*.96,.34)
    a.draped_cloth('sateen',0,.20,w*.97,d*.72,.864,w*.95,d*.48,.11,'BedDuvet')
    for x in [-w*.23,w*.23]:soft('satin',x,.89,-d*.33,w*.40,.20,.42,.62)
    n=[0,6,2,3,7][i]
    for k in range(n):
        x=(k+.5-n/2)*w/n
        h=[0,1.06,1.26,1.51-.45*abs(x),1.69][i]
        if i<=2:box('oak' if i==1 else 'graphite',x,h/2,-d*.46,w/n-.025,h,.07,.025)
        else:soft('quilt',x,h/2,-d*.46,w/n-.023,h,.15,.46)
    if i==2:box('oak',0,1.28,-d*.46,w,.075,.11,.03)
    contacts['bed']=[0,.864,0]
def table(key,i):
    w,d,h={'table':(1.8,1.14,.77),'low':(1.8,.9,.46),'desk':(3.0,1.17,.79)}[key]
    feet(w,d,h-.045,i)
    if i==3 and key!='desk':
        # Closed bevelled elliptical solid, not a plane.
        verts=[(w*.5*cos(k*2*pi/64),d*.5*sin(k*2*pi/64)) for k in range(64)]
        m.profile_prism(verts,h-.06,h+.02,'oak',bevel=.025)
    else:box('oak',0,h,0,w,.09,d,.055)
    if i==4:box('terrazzo',0,h+.055,0,w,.035,d,.023)
    if i==2:box('oak_dark',0,h*.42,0,w*.79,.055,d*.61,.023)
    if key=='desk':
        for x in ([-.72,.72] if i==4 else [0]):
            box('graphite',x,h+.06,-.21,.36,.04,.30,.018)
            tube('steel',(x,h+.08,-.21),(x,1.24,-.21),.028,12)
            box('graphite',x,1.42,-.21,1.10,.61,.065,.027)
            box('smoke',x,1.42,-.172,1.025,.54,.019,.018)
            box('bluegray',x-.20,1.46,-.160,.45,.28,.004,.003)
            for j in range(5):box('linen',x-.21,1.53-j*.040,-.156,.26-j*.020,.012,.003,.002,group=F)
        box('black',0,h+.067,.29,.62,.034,.22,.023)
        for ix in range(13):
            for j in range(4):box('bluegray',-.28+ix*.043,h+.09,.21+j*.049,.033,.011,.037,.003,group=F)
        soft('graphite',.53,h+.08,.30,.12,.066,.18,.64)
        if i==3:m.mug(.86,h+.045,-.05,'porcelain')
    else:
        # Low decorative bowl with actual turned rim.
        lathe('ceramic',0,h+.045,0,[(0,.09),(.02,.11),(.11,.19),(.12,.19),(.117,.172),(.035,.072)],32)
        for k in range(3):soft('ochre',-.09+k*.09,h+.17,.01,.08,.08,.08,.78)
def storage(key,i):
    w,d,h={'shelf':(.95,.70,1.88),'night':(.74,.66,.66),'chest':(1.48,.78,1.2),'linen':(.69,.68,1.90),'tv':(1.05,.60,.68),'coffee':(.94,.80,.85),'sink':(1.22,1.17,.90)}[key]
    feet(w,d,.14,i)
    box('oak_dark',0,(h+.14)/2,-d*.44,w,h-.14,.05,.012)
    for x in [-w*.47,w*.47]:box('oak',x,(h+.14)/2,0,.058,h-.14,d*.93,.023)
    rows=([0,3,4,3,5][i] if h>1.5 else [0,2,1,3,2][i])
    step=(h-.14)/rows
    for j in range(rows):
        y=.14+j*step
        if key=='shelf' or key=='linen' and j==rows-1:
            box('oak',0,y+.023,0,w*.94,.045,d*.91,.014)
            for k in range(4):
                x=(k-1.5)*w*.21;ht=max(.06,step*.67-.035*(k%3))
                box(('linen','sage','ochre','teal')[k],x,y+.046+ht*.5,.04,w*.18,ht,d*.45,.009)
                box('brass',x,y+.05+ht*.68,d*.23+.04,w*.1,.014,.007,.002,group=F)
        else:
            cols=2 if i in (2,4) else 1
            for k in range(cols):
                x=(k+.5-cols/2)*w*.91/cols
                box('olivecloth' if i!=1 else 'oak',x,y+step/2,d*.405,w*.9/cols-.022,step-.021,.05,.013)
                handle(x,y+step*.64,d*.44,min(.15,w*.28/cols),'brass' if i in (3,4) else 'steel')
    box('terrazzo' if i==4 else 'oak',0,h,0,w,.06,d,.026)
    if key=='tv':
        tube('graphite',(0,h+.03,-.08),(0,1.05,-.08),.035,12)
        box('oak_dark' if i==3 else 'graphite',0,1.14,-.08,w, .57,.12,.055)
        box('smoke',0,1.14,-.008,w*.88,.48,.023,.025)
        if i==3:
            for x in (-.1,.1):tube('steel',(x,1.40,-.10),(x*2,1.64,-.10),.009,8)
    elif key=='coffee':
        box('steel',0,1.22,-.13,w*.84,.65,d*.69,.065)
        box('graphite',0,1.12,d*.24,w*.79,.42,.14,.035)
        box('steel',0,1.49,d*.13,w*.81,.16,.32,.033)
        for x in ([-.20,.20] if i>=3 else [0]):
            tube('steel',(x,1.41,.20),(x,1.32,.20),.039,12)
            m.mug(x,h+.064,.19,'porcelain')
        for x in (-.30,.30):lathe('graphite',x,1.56,-.15,[(0,.029),(.022,.03)],18)
    elif key=='sink':
        a.basin('steel' if i==2 else 'porcelain',0,h+.055,0,w*.75,d*.64,.17)
        tube('steel',(0,h+.07,-d*.33),(0,1.34,-d*.33),.02,12)
        a.arc('steel',0,1.34,-d*.18,.16,.018)
        tube('steel',(0,1.18,-d*.045),(0,1.14,-d*.045),.017,10)
def rug(i):
    if i==3:
        def ellipse(w,d,y0,y1,mat):
            m.profile_prism([(w*.5*cos(k*2*pi/64),d*.5*sin(k*2*pi/64)) for k in range(64)],y0,y1,mat,bevel=.002)
        ellipse(2.5,2,.005,.024,'boucle');ellipse(2.35,1.85,.024,.026,'linen');ellipse(2.17,1.68,.026,.029,'quilt')
        ellipse(1.12,.9,.029,.031,'sateen')
    else:
        box('boucle',0,.017,0,2.5,.025,2,.045)
        box('linen',0,.030,0,2.34,.006,1.84,.016)
        box('quilt',0,.034,0,2.18,.004,1.68,.016)
        if i==4:
            for x in [-.66,0,.66]:box('sateen',x,.038,0,.39,.004,.39,.013,yaw=pi/4)
        else:
            for j in range(5):box('linen' if i==1 else 'oak_dark',0,.038,(j-2)*.33,2.03,.004,.075 if i==1 else .13,.008)
def lamp(i):
    lathe('graphite',0,0,0,[(0,.27),(.06,.27),(.09,.20)],32)
    if i==2:
        for x in (-.14,.14):tube('graphite',(x,.08,0),(x,1.6,0),.022,12)
        box('oak',0,1.70,0,.58,.32,.50,.05);box('warm',0,1.532,0,.48,.017,.42,.02)
    elif i==4:
        tube('brass',(0,.08,0),(0,1.78,0),.024,12)
        for k in range(3):
            angle=k*2*pi/3;x=.21*cos(angle);z=.21*sin(angle);y=1.55-k*.23
            tube('brass',(0,y+.16,0),(x,y+.16,z),.016,10)
            lathe('linen',x,y,z,[(0,.16),(.015,.16),(.21,.102),(.23,.09)],24)
            lathe('warm',x,y-.006,z,[(0,.105),(.013,.105)],20)
    else:
        tube('oak' if i==1 else 'brass',(0,.08,0),(0,1.59,0),.029,16)
        m.lampshade(0,1.44,0,'linen' if i==1 else 'quilt',.28)
    contacts['lamp']=[0,1.52,0]
def fridge(i):
    w,d,h=1.04,.95,2.02
    box('steel',0,h/2,-.035,w,h,d*.89,.07)
    if i==4:
        for x in (-.255,.255):
            box('cream',x,h/2,.43,.49,h-.07,.10,.04)
            tube('steel',(x*.25,.88,.505),(x*.25,1.34,.505),.019,12)
        box('black',.28,1.47,.488,.18,.20,.018,.018)
    else:
        cut=[0,.61,1.42,1.10][i]
        for y,height in [(cut/2,cut-.035),((cut+h)/2,h-cut-.035)]:
            box('cream' if i==1 else 'steel',0,y,.43,w-.065,height,.10,.045)
            tube('brass' if i==3 else 'steel',(-.37,y-.18,.50),(-.37,y+.18,.50),.021,12)
def washer(i):
    box('steel',0,.52,-.025,.91,1.02,.88,.065)
    if i==1:
        box('graphite',0,1.035,0,.76,.055,.70,.048)
        box('smoke',0,1.07,0,.63,.016,.54,.043)
        handle(0,1.079,.29,.30,'steel')
        box('black',0,.96,.423,.66,.075,.035,.015)
    else:
        # Drum rings have genuine 3D rims, turned on to the front.
        snap={k:len(v[0]) for k,v in m.B.items()}
        lathe('steel',0,0,0,[(0,.34),(.045,.345),(.070,.31),(.075,.26),(.05,.25)],40)
        lathe('smoke',0,.04,0,[(0,.249),(.012,.25),(.025,.22)],40)
        for k,(vs,fs,sm) in m.B.items():
            start=snap.get(k,0)
            vs[start:]=[(x,.48-z,.42+y) for x,y,z in vs[start:]]
        box('black',0,.91,.428,.76,.13,.045,.019)
        for k in range(i):box('warm',.29-k*.12,.91,.455,.052,.025,.010,.004)
    box('graphite',.28,.94,.475,.10,.075,.035,.018)
def stove(i):
    box('steel',0,.52,0,.97,1.0,.90,.051)
    box('graphite',0,.48,.458,.87,.67,.10,.035)
    box('smoke',0,.47,.52,.75,.49,.017,.046)
    handle(0,.75,.534,.68,'brass' if i==3 else 'steel')
    box('smoke',0,1.04,0,.98,.065,.91,.026)
    for x in [-.23,.23]:
        for z in [-.22,.22]:
            lathe('graphite',x,1.078,z,[(0,.139),(.023 if i==3 else .009,.139)],28)
            a.ring('steel',x,1.109,z,.107,.006,F)
    for k in range(i+1):box('steel',.34-k*.14,.91,.475,.08,.062,.04,.016)
def wc(i):
    soft('porcelain',0,.32,0,.53,.56,.63,.36 if i==2 else .64)
    box('porcelain',0,.79,-.36,.60,.77,.26,.068)
    a.basin('porcelain',0,.689,.07,.62,.70,.23,True)
    # Seat ring uses the same controlled open-basin geometry; no solid disc.
    box('steel',0,1.18,-.36,.13,.025,.07,.007)
    if i==4:
        box('oak_dark',0,.13,-.01,.49,.12,.56,.045)
    contacts['seat']=[0,.689,.11]
def shower(i):
    # Curved tray in Retro, rectangular genuine bevelled basin otherwise.
    if i==3:
        a.basin('porcelain',0,.29,0,1.34,1.34,.13)
        for k in range(24):
            u=k*2*pi/24;v=(k+1)*2*pi/24
            tube('brass',(.66*cos(u),.26,.66*sin(u)),(.66*cos(v),.26,.66*sin(v)),.02,8)
    else:
        box('porcelain',0,.16,0,1.4,.26,1.4,.045)
        for x in (-.65,.65):box('porcelain',x,.295,0,.095,.095,1.35,.025)
        for z in (-.65,.65):box('porcelain',0,.295,z,1.35,.095,.095,.025)
    box('stone',0,1.27,-.66,1.37,2.02,.065,.022)
    for x in (-.65,.65):
        tube('steel',(x,.32,-.65),(x,2.30,-.65),.027,12)
        tube('steel',(x,.32,.65),(x,2.30,.65),.027,12)
        box('clear',x,1.30,0,.018,1.94,1.29,.007)
    for z in (-.65,.65):tube('steel',(-.65,2.30,z),(.65,2.30,z),.027,12)
    tube('steel',(0,.67,-.59),(0,2.12,-.59),.023,12)
    tube('steel',(0,2.12,-.59),(0,2.12,-.28),.021,12)
    lathe('steel',0,2.08,-.28,[(0,.14),(.02,.146),(.05,.07)],30)
    box('steel',0,.30,-.12,.20,.014,.20,.006)
    for j in range(i):box('oak_dark',0,.52+j*.27,-.57,.88,.055,.12,.021)
    contacts['shower']=[0,.29 if i!=3 else .16,.05]
def pendant(i):
    tube('graphite',(0,1.90,0),(0,2.49,0),.019,14)
    lathe('brass',0,2.46,0,[(0,.085),(.035,.09)],26)
    n=3+i
    for k in range(n):
        t=k*2*pi/n;x=.30*cos(t);z=.30*sin(t)
        tube('brass',(0,2.04,0),(x,2.04,z),.014,10)
        lathe('linen',x,1.81,z,[(0,.105),(.02,.107),(.17,.072),(.20,.045)],22)
        lathe('warm',x,1.805,z,[(0,.075),(.015,.075)],20)
    contacts['lamp']=[0,1.82,0]
# Existing variants for these families had distinctive physical shapes.
# Shared variants only where the former renderer varied color alone.
groups={'bed':bed,'sofa':lambda i:seating('sofa',i),'chair':lambda i:seating('chair',i),'bench':lambda i:seating('bench',i),'pouf':lambda i:seating('pouf',i),'table':lambda i:table('table',i),'low':lambda i:table('low',i),'desk':lambda i:table('desk',i),'rug':rug,'lamp':lamp,'fridge':fridge,'washer':washer,'stove':stove,'pendant':pendant,'wc':wc,'shower':shower}
for k in ('shelf','night','chest','linen','tv','coffee','sink'):
    groups[k]=lambda i,k=k:storage(k,i)
stats=json.loads((m.OUT/'style-geometry.json').read_text())
for key,builder in groups.items():
    for i in range(1,5):
        if key=='bed' and i==4:continue # preserve original exact 483 bed + existing canopy
        idea=f'style{i}_{key}';contacts.clear()
        stats[idea]=m.export(idea,lambda i=i,builder=builder:builder(i))
        stats[idea]['contacts']=dict(contacts)
        stats[idea]['source']='new original authored 483 modeling pipeline; paid legacy style morphology'
(m.OUT/'style-geometry.json').write_text(json.dumps(stats,indent=2)+'\n')
print('DISTINCT_PAID_STYLES',len(stats)-1)
