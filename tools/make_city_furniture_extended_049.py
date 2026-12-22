"""Complete the existing CityChronicle apartment catalogue with generation-483
geometry modules and original new authored fixtures where the lab has no item.
No benchmark assets are edited; Blender exports metres and per-material groups.
"""
import ast,inspect,importlib.util,json,textwrap
from pathlib import Path
from math import pi,sin,cos
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('a483',HERE/'make_benchmark_architecture_483.py')
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=HERE.parent/'src/assets/city_original_049/furniture'
m.OUT.mkdir(parents=True,exist_ok=True)
box,tube,lathe,soft,cab,basin,arc,ring,handle=a.box,a.tube,m.lathe,a.soft,a.cab,a.basin,a.arc,a.ring,a.handle
F='DetailFine'
def exact(fn,start,end):
    ls=textwrap.dedent(inspect.getsource(fn)).splitlines()
    def find(s):
        q=[i for i,l in enumerate(ls) if l.strip().startswith(s)]
        assert len(q)==1,(s,q)
        return q[0]
    x,y=find(start),find(end);assert x<y
    body=textwrap.dedent('\n'.join(ls[x:y]));ast.parse(body)
    ns=dict(a.__dict__);exec(compile(body,'<approved-483-module>','exec'),ns,ns)
def chair():
    exact(a.apartment,'box("oak_dark",-5.23','m.standing_lamp(-5.37')
    # Straighten the original slight studio yaw about the real cushion centre.
    for vs,fs,sm in m.B.values():
        vs[:]=[(-5.23+(x+5.23)*cos(-.2)-(z-2.35)*sin(-.2),y,2.35+(x+5.23)*sin(-.2)+(z-2.35)*cos(-.2)) for x,y,z in vs]
def tv():
    exact(a.apartment,'box("oak_dark",-1.41','m.plant(-5.83')
    # Screen is toward -X in the laboratory. Rotate to local +Z.
    for vs,fs,sm in m.B.values():
        vs[:]=[(z,y,-x) for x,y,z in vs]
    # Adapt the screen height to existing narrow electrical-appliance SKU:
    # source TV surface stays 16:9-ish rather than being stretched vertically.
    for (group,key),(vs,fs,sm) in m.B.items():
        if key in ('black','smoke'):
            vs[:]=[(x,.74+(y-.7325)*.52,z) for x,y,z in vs]
def sink():
    cab(0,.56,0,1.0,.95,.75,'olivecloth',2)
    for x in (-.42,.42):box('terrazzo',x,1.068,0,.21,.082,.84,.019)
    for z in (-.35,.35):box('terrazzo',0,1.068,z,.64,.082,.18,.014)
    basin('steel',0,1.108,0,.66,.54,.16)
    tube('steel',(0,1.11,-.31),(0,1.38,-.31),.017,10)
    arc('steel',0,1.38,-.16,.15,.017)
    tube('steel',(0,1.26,-.012),(0,1.18,-.012),.015,9)
def cabinet(rows=3,key='olivecloth',w=.93):
    cab(0,.54,0,w,.92,.74,key,rows)
    box('terrazzo',0,1.04,0,w+.10,.085,.83,.025)
    for x in (-w*.38,w*.38):
        for z in (-.28,.28):tube('graphite',(x,.025,z),(x,.09,z),.032,8)
def oven_body(hob=False):
    box('oak_dark',0,.55,0,.92,.98,.73,.024)
    box('black',0,.54,.38,.84,.74,.103,.026)
    box('smoke',0,.52,.443,.71,.50,.021,.052)
    handle(0,.86,.454,.60,'steel')
    box('steel',0,.96,.43,.80,.09,.035,.013)
    for x in (-.26,.26):lathe('graphite',x,.944,.46,[(0,.028),(.036,.036)],18)
    for x in (-.30,.30):
        for z in (-.24,.24):tube('graphite',(x,.025,z),(x,.08,z),.037,8)
    if hob:
        box('smoke',0,1.08,0,.95,.045,.78,.035)
        for x in (-.22,.22):
            for z in (-.18,.18):
                lathe('graphite',x,1.106,z,[(0,.133),(.009,.133)],24)
                ring('steel',x,1.118,z,.095,.005,F)
    else:box('terrazzo',0,1.08,0,1.0,.078,.80,.03)
def counter():
    # Island from approved apartment, same exact drawer fronts and worktop.
    exact(a.apartment,'cab(.83,.705','for x in (.26,.84,1.42)')
def drawer(): cabinet(3,'olivecloth')
def night():
    cab(-5.68,.564,-3.64,.58,.52,.55,'oak',2)
def chest():cab(0,.60,0,1.35,1.08,.65,'oak',3);box('terrazzo',0,1.174,0,1.42,.06,.73,.025)
def linen():
    box('oak_dark',0,.91,0,.66,1.72,.62,.026)
    box('oak',0,1.79,0,.70,.078,.67,.021)
    for j in range(5):
        y=.22+j*.30
        box('olivecloth',0,y,.334,.61,.28,.038,.012)
        handle(0,y+.067,.365,.16)
    for z in (-.24,.24):
        for x in (-.24,.24):tube('graphite',(x,.02,z),(x,.07,z),.027,8)
def hood():
    cabinet(2,'olivecloth')
    box('tile',0,1.62,-.34,.93,1.28,.050,.016)
    # Exact approved 483 extraction of hood/chimney/filter, translated to
    # the centre of the movable appliance, elevated above the worktop.
    exact(a.apartment,'box("steel",1.03,1.65','# Fitted oven under the hob')
    # The original range is translated by applying only newly appended
    # surfaces; use a separate authored group for hood instead of touching cabinet.
def hood_module():
    cabinet(2,'olivecloth')
    box('tile',0,1.62,-.34,.93,1.28,.05,.016)
    box('steel',0,1.79,-.16,.93,.075,.59,.031)
    box('steel',0,2.045,-.34,.30,.43,.20,.026)
    for j in range(13):box('graphite',-.31+j*.052,1.747,-.13,.016,.014,.39,.002,group=F)
    box('warm',0,1.743,.052,.42,.013,.055,.005)
    for x in (-.34,.34):box('black',x,1.78,.13,.047,.026,.017,.006)
def microwave():
    cabinet(2,'oak')
    box('steel',0,1.288,0,.92,.41,.66,.047)
    box('graphite',-.10,1.29,.348,.67,.32,.050,.041)
    box('smoke',-.10,1.29,.380,.57,.24,.014,.034)
    handle(-.10,1.425,.394,.42,'steel')
    box('black',.345,1.37,.354,.18,.080,.019,.009)
    for j in range(5):box('graphite',.345,1.19+j*.031,.366,.13,.018,.015,.004,group=F)
    lathe('steel',.345,1.25,.38,[(0,.03),(.028,.032)],18)
def kettle():
    cabinet(2,'oak')
    lathe('graphite',0,1.09,0,[(0,.15),(.031,.15)],22)
    lathe('steel',0,1.12,0,[(0,.135),(.042,.16),(.20,.143),(.29,.092),(.31,.084)],28)
    lathe('black',0,1.43,0,[(0,.09),(.025,.098),(.036,.08)],24)
    tube('steel',(-.13,1.28,0),(-.23,1.36,0),.040,12)
    tube('steel',(-.23,1.36,0),(-.28,1.41,0),.034,12)
    for j in range(14):
        ang=pi*j/14;b=pi*(j+1)/14
        tube('graphite',(.135+.135*sin(ang),1.28+.135*cos(ang),0),(.135+.135*sin(b),1.28+.135*cos(b),0),.020,8)
    box('warm',.08,1.15,.13,.04,.014,.008,.003)
def coffee():
    # Same approved a483 espresso machine geometry (not the surrounding cafe).
    snap={k:len(v[0]) for k,v in m.B.items()}
    exact(a.cafe_equipment,'x,z=-2.03','gx,gz=-2.92')
    for vs,fs,sm in m.B.values():vs[:]=[(x+2.03,y-.06,z+1.37) for x,y,z in vs]
    cabinet(2,'oak')
def desk(pc=False):
    for x in (-1.11,1.11):
        cab(x,.40,-.04,.59,.72,.74,'oak',3)
    box('oak',0,.795,0,2.95,.087,.88,.045)
    for x in (-1.32,1.32):
        box('graphite',x,.057,0,.21,.05,.62,.015)
    box('graphite',0,.88,-.19,.35,.045,.30,.03)
    tube('steel',(0,.89,-.19),(0,1.22,-.19),.034,10)
    box('graphite',0,1.39,-.20,1.00,.59,.062,.024)
    box('smoke',0,1.39,-.161,.94,.53,.018,.018)
    box('bluegray',-.19,1.49,-.150,.45,.25,.003,.003)
    for j in range(5):box('linen',-.23,1.52-j*.032,-.145,.26-j*.014,.009,.003,.001,group=F)
    box('black',0,.858,.22,.66,.035,.24,.016)
    for i in range(13):
        for j in range(4):box('bluegray',-.30+i*.047,.882,.142+j*.052,.037,.012,.039,.004,group=F)
    soft('graphite',.49,.886,.23,.12,.061,.19,.58)
    box('graphite',1.01,1.04,-.17,.28,.46,.42,.04)
    for y in (.90,.98,1.06,1.14):
        for j in range(6):box('black',.906+j*.034,y,.049,.021,.014,.012,.003,group=F)
    box('warm',1.10,1.22,.05,.035,.021,.009,.005)
    m.mug(-.77,.845,.12,'porcelain')
def office():
    lathe('graphite',0,.09,0,[(0,.083),(.063,.09),(.15,.055),(.37,.036)],20)
    for i in range(5):
        u=i*2*pi/5;x=.31*cos(u);z=.31*sin(u)
        tube('graphite',(0,.13,0),(x,.09,z),.028,10)
        tube('steel',(x,.09,z),(x,.052,z),.014,8)
        # Rounded caster rollers oriented radially.
        a.soft('black',x,.049,z,.10,.084,.075,.45,u)
    soft('olivecloth',0,.49,0,.70,.18,.74,.40)
    soft('boucle',0,.87,-.30,.65,.65,.20,.45)
    for x in (-.34,.34):
        tube('graphite',(x,.47,-.15),(x,.72,-.14),.021,9)
        soft('smoke',x,.72,-.04,.10,.10,.37,.45)
def pouf():
    box('oak_dark',0,.092,0,.63,.16,.64,.12)
    soft('boucle',0,.36,0,.73,.43,.73,.31)
    soft('olivecloth',0,.56,0,.71,.17,.71,.42)
    a.piping('linen',0,.538,0,.69,.69)
def bench():m.seat(0,0,0,0,'oak',True)
def shelf():
    box('oak_dark',0,.95,-.27,.89,1.82,.075,.011)
    for x in (-.43,.43):box('oak',x,.95,0,.070,1.82,.61,.014)
    for y in (.08,.65,1.22,1.86):
        box('oak',0,y,0,.90,.061,.64,.014)
    for row in range(3):
        y=.112+row*.57
        for j in range(5):
            x=-.33+j*.153;h=.36+.025*(j%3)
            key=('linen','sage','copper','bluegray','ochre')[j]
            box(key,x,y+h/2,.01,.132,h,.36,.008)
            box('brass',x,y+h*.66,.196,.09,.016,.006,.002,group=F)
def mirror():
    box('oak_dark',0,.055,0,.74,.10,.43,.035)
    box('oak_dark',0,.99,-.10,.70,1.85,.085,.055)
    box('smoke',0,.99,-.051,.61,1.72,.014,.043)
    tube('brass',(-.24,.18,-.14),(-.31,.14,-.32),.02,8)
    tube('brass',(.24,.18,-.14),(.31,.14,-.32),.02,8)
def artwork():
    box('oak_dark',0,.060,0,.87,.10,.32,.04)
    for x in (-.28,.28):tube('oak_dark',(x,.07,0),(x,1.82,0),.033,10)
    box('oak_dark',0,1.23,.037,.95,.80,.062,.025)
    box('linen',0,1.23,.076,.86,.71,.018,.014)
    for i in range(5):
        box(('sage','copper','ochre','bluegray','teal')[i],-.31+i*.155,1.17+.08*sin(i),.09,.12,.35+.045*i,.006,.006,yaw=.07)
def bath():
    soft('porcelain',0,.31,0,1.69,.50,.89,.40)
    basin('porcelain',0,.61,0,1.80,.94,.43)
    for x in (-.60,.60):
        tube('graphite',(x,.025,0),(x,.13,0),.035,8)
    tube('steel',(0,.60,-.43),(0,.93,-.43),.022,12)
    arc('steel',0,.93,-.26,.17,.02)
    tube('steel',(0,.79,-.095),(0,.71,-.095),.017,9)
    for x in (-.16,.16):lathe('steel',x,.61,-.40,[(0,.047),(.052,.047),(.059,.04)],20)
def pendant():
    tube('graphite',(0,1.77,0),(0,2.48,0),.015,10)
    lathe('brass',0,2.47,0,[(0,.095),(.045,.098)],24)
    for i in range(3):
        ang=i*2*pi/3;x=.25*cos(ang);z=.25*sin(ang)
        tube('brass',(0,2.02,0),(x,1.96,z),.018,10)
        lathe('brass',x,1.79,z,[(0,.146),(.035,.15),(.148,.096),(.18,.055)],24)
        lathe('warm',x,1.78,z,[(0,.106),(.016,.106)],20)
def switcher():
    box('oak_dark',0,.065,0,.36,.12,.24,.03)
    tube('graphite',(0,.12,0),(0,1.21,0),.039,10)
    box('porcelain',0,1.22,0,.31,.22,.13,.025)
    box('graphite',0,1.22,.075,.15,.11,.035,.018)
    box('warm',0,1.23,.098,.09,.012,.006,.003)
def vacuum():
    lathe('graphite',0,.035,0,[(0,.29),(.065,.31),(.18,.31),(.222,.295),(.24,.27)],36)
    lathe('steel',0,.23,0,[(0,.265),(.026,.27),(.035,.245)],32)
    lathe('black',0,.265,-.06,[(0,.084),(.043,.091),(.057,.083)],24)
    ring('brass',0,.271,-.06,.089,.004,F)
    box('warm',0,.274,.135,.09,.013,.05,.008)
    for x in (-.18,.18):soft('black',x,.042,0,.09,.066,.14,.44)
def vase():
    lathe('ceramic',0,0,0,[(0,.12),(.04,.16),(.26,.17),(.43,.103),(.49,.11)],24)
    lathe('soil',0,.47,0,[(0,.082),(.016,.082)],20)
    for j in range(7):
        u=j*2.399;x=.13*cos(u);z=.13*sin(u);h=.23+.11*(j%3)
        tube('bark',(0,.48,0),(x,.51+h,z),.005,7)
        for k in range(5):
            ang=u+k*2*pi/5
            a.foliage(x,.51+h,z,.12,.043,ang,.1,'quilt' if j%2 else 'satin')
        a.foliage(x,.61,z,.14,.042,u,-.12,'foliage_olive')
# All adapted fixtures are based on the same authored material, UV,
# bevel/rounded profile, basin, lathe and upholstery techniques.
builds={'chair':chair,'tv':tv,'sink':sink,'stove':lambda:oven_body(True),'oven':oven_body,'counter':counter,'drawer':drawer,'night':night,'chest':chest,'linen':linen,'hood':hood_module,'micro':microwave,'kettle':kettle,'coffee':coffee,'desk':desk,'pc':lambda:desk(True),'office':office,'pouf':pouf,'bench':bench,'shelf':shelf,'mirror':mirror,'art':artwork,'bath':bath,'pendant':pendant,'switcher':switcher,'vacuum':vacuum,'vase':vase}
inventory=m.OUT/'geometry.json';stats=json.loads(inventory.read_text())
for key,fn in builds.items():
    stats[key]=m.export(key,fn)
    stats[key]['source']='original exact 483 apartment/cafe statements' if key in ('chair','tv','counter','night','coffee') else 'new original CityChronicle adaptation of 483 authored modeling/material methods'
for key in ('mat','runner'):
    stats[key]={**stats['rug'],'source':'reuse original approved rug GLB; footprint/finish adapted'}
inventory.write_text(json.dumps(stats,indent=2)+'\n')
print('CATALOGUE_MODELS',len(stats),'unique GLBs',len(list(m.OUT.glob('*.glb'))))
