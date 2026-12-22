"""Original CityChronicle detail modules. Blender -b -t 2 --python this_file.py.
No external geometry. Preserve the exact existing catalogue and planter footprints.
"""
import importlib.util,json
from pathlib import Path
from math import pi,cos,sin
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("a483",HERE/"make_benchmark_architecture_483.py")
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m
box,tube,lathe,soft=a.box,a.tube,m.lathe,a.soft
m.MAT.update({"terracotta049":("93614b",.85,0),"planter_stone049":("887969",.83,0)})
def planter_rect():
    # Recessed soil within a continuous rounded rim, tapered outer wall.
    levels=[(0,1.84,1.49,.12),(.045,1.96,1.61,.13),(.42,1.97,1.62,.13),(.455,2,1.65,.14),(.50,2,1.65,.14),(.50,1.82,1.47,.12),(.42,1.77,1.42,.10),(.10,1.67,1.32,.09)]
    points=[];n=0
    for y,w,d,r in levels:
        poly=m.rounded(w,d,r,5);n=len(poly);points.extend((x,y,z) for x,z in poly)
    faces=[tuple(range(n)),tuple(reversed(range((len(levels)-1)*n,len(levels)*n)))]
    for k in range(len(levels)-1):
        for j in range(n):
            q=(j+1)%n;faces.append((k*n+q,k*n+j,(k+1)*n+j,(k+1)*n+q))
    m.add("terracotta049",points,faces)
    m.box("soil",0,.414,0,1.74,.026,1.39,.075)
def planter_round():
    lathe("planter_stone049",0,0,0,[(0,.58),(.045,.62),(.48,.68),(.535,.725),(.6,.725),(.6,.62),(.52,.58),(.13,.45)],40)
    lathe("soil",0,0,0,[(.50,.56),(.525,.565)],36)
def office(i):
    # Same physical sitting plane at y=.58. Four different support systems.
    if i==1:
        for x in (-.31,.31):
            for z in (-.31,.31):
                tube("oak",(x*1.10,.025,z*1.10),(x,.41,z),.035,10)
                box("graphite",x*1.10,.022,z*1.10,.085,.035,.085,.013)
    elif i==2:
        for x in (-.32,.32):
            tube("steel",(x,.04,-.34),(x,.04,.34),.028,12)
            for z in (-.31,.31):tube("graphite",(x,.04,z),(x,.41,z*.82),.028,12)
    elif i==3:
        lathe("graphite",0,0,0,[(0,.32),(.045,.35),(.07,.11),(.39,.048)],32)
    else:
        lathe("graphite",0,.055,0,[(0,.075),(.09,.086),(.34,.041)],20)
        for j in range(5):
            t=j*2*pi/5;x=.32*cos(t);z=.32*sin(t)
            tube("graphite",(0,.15,0),(x,.09,z),.028,10)
            a.soft("black",x,.049,z,.10,.084,.075,.45,t)
    soft("olivecloth" if i<3 else "boucle",0,.49,0,.70,.18,.74,.43)
    h=[0,.58,.52,.64,.72][i]
    soft("boucle",0,.58+h*.5,-.30,.65,h,.20,.45)
    a.piping("linen",0,.51,0,.65,.68)
    for x in (-.34,.34):
        tube("graphite",(x,.48,-.17),(x,.72,-.12),.022,10)
        soft("smoke" if i<4 else "boucle",x,.72,-.04,.10,.09,.38,.45)
def pc(i):
    # Workstation real width 1.60 m; preserve clear leg space and screen/front.
    w=1.6;d=.85
    if i==1:
        for x in (-.70,.70):
            for z in (-.31,.31):tube("oak",(x,.025,z),(x*.95,.72,z*.9),.035,10)
    elif i==2:
        for x in (-.68,.68):
            tube("graphite",(x,.04,-.34),(x,.04,.34),.027,12)
            for z in (-.30,.30):tube("steel",(x,.04,z),(x,.72,z),.026,10)
    elif i==3:
        for x in (-.58,.58):
            lathe("graphite",x,0,0,[(0,.18),(.045,.22),(.09,.065),(.72,.045)],26)
    else:
        for x in (-.68,.68):
            box("oak_dark",x,.36,0,.20,.72,.74,.03)
            box("brass",x,.025,0,.22,.05,.76,.015)
    box("oak",0,.765,0,w,.09,d,.04)
    if i==4:
        box("oak_dark",.48,.57,-.035,.30,.29,.69,.025)
        for y in (.49,.61):
            box("oak",.48,y,.325,.285,.112,.022,.008)
            box("brass",.48,y,.35,.105,.014,.022,.005)
    centers=[0] if i<3 else [-.33,.33]
    for x in centers:
        width=.66 if i<3 else .57
        box("graphite",x,.85,-.20,.23,.04,.24,.02)
        tube("steel",(x,.87,-.20),(x,1.05,-.20),.022,10)
        box("graphite",x,1.22,-.20,width,.40,.044,.018)
        box("smoke",x,1.22,-.174,width-.04,.36,.012,.008)
        box("bluegray",x-width*.2,1.29,-.165,width*.42,.19,.003,.002)
    box("black",0,.83,.18,.48,.029,.19,.014)
    for j in range(11):
        for k in range(4):
            box("bluegray",-.21+j*.042,.85,.12+k*.045,.032,.009,.035,.002,group="DetailFine")
    soft("graphite",.34,.845,.20,.075,.045,.115,.45)
    box("graphite",.64,.26,-.12,.21,.49,.41,.025)
    for j in range(4):box("black",.64,.14+j*.08,.09,.16,.022,.008,.002,group="DetailFine")
    box("warm",.64,.46,.094,.025,.018,.005,.002)
m.OUT=HERE.parent/"src/assets/city_original_049"
stats={"garden_planter_rect_049":m.export("garden_planter_rect_049",planter_rect),"garden_planter_round_049":m.export("garden_planter_round_049",planter_round)}
(m.OUT/"planter-geometry.json").write_text(json.dumps(stats,indent=2)+"\n")
m.OUT=m.OUT/"furniture"
stats=json.loads((m.OUT/"style-geometry.json").read_text())
for key,fn in (("office",office),("pc",pc)):
 for i in range(1,5):
    name=f"style{i}_{key}";stats[name]=m.export(name,lambda i=i,fn=fn:fn(i))
    stats[name]["contacts"]={"seat":[0,.58,0]} if key=="office" else {}
    stats[name]["source"]="new original authored 483 pipeline; distinct physical supports"
(m.OUT/"style-geometry.json").write_text(json.dumps(stats,indent=2)+"\n")
