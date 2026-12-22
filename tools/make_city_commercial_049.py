"""Original CityChronicle commercial and skyline building modules.
Uses the generation 483 exact Blender geometry utilities, original materials,
rounded joints, window profiles, railings, cabinet and vegetation methods.
Does not change any approved benchmark assets. Metres, frontage +Z.
"""
import importlib.util,json,sys
from pathlib import Path
from math import pi,sin,cos
spec=importlib.util.spec_from_file_location('arch483',Path(__file__).with_name('make_benchmark_architecture_483.py'))
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
m=a.m;m.OUT=Path(__file__).resolve().parents[1]/'src/assets/city_original_049';m.OUT.mkdir(exist_ok=True)
box,tube,lathe,frame=m.box,m.tube,m.lathe,m.frame
F='DetailFine'
PALETTE={'market':'sage','bakery':'copper','bank':'bluegray','clinic':'teal'}
m.MAT['clinic_red']=('b9413e',.64,0)
def shop(kind):
    accent=PALETTE[kind]
    # The exact legacy shop envelope 8x6m and clear central entry (2m).
    # Root in the existing world is rotated 180 degrees to face the street.
    box('concrete',0,.04,0,8,.08,6,.027)
    box('terrazzo',0,.093,0,7.72,.032,5.76,.007)
    for x in (-3.64,3.64):
        box('oak_dark',x,.14,0,.08,.09,5.62,.006)
    for i in range(-5,6):
        box('stone',i*.68,.110,0,.007,.002,5.61,0,group=F)
    m.wall('brick',-3.96,-2.95,3.96,-2.95,1.45,2.8,.19)
    for s in (-1,1):
        # Alcoved side wall with a deep plaster section and masonry piers.
        m.wall('brick',s*3.96,-2.90,s*3.96,2.90,1.45,2.8,.18)
        box('plaster',s*3.84,1.44,0,.04,2.68,5.70,.008)
        box('oak_dark',s*3.80,.192,0,.13,.13,5.70,.008)
        for z in (-2.48,.0,2.48):
            box('stone',s*4.00,1.42,z,.12,2.74,.30,.022)
        # Real cafe-style glazing and lower ledge; width leaves 2 m door.
        frame(s*2.50,1.62,3.00,2.70,2.23,'clear','FrontGlazing')
        box('stone',s*2.50,.37,3.00,2.91,.20,.25,.028,group='FrontGlazing')
        box('brick',s*2.50,.21,2.96,2.89,.29,.17,.013,group='FrontGlazing')
        box('graphite',s*3.88,1.54,3.01,.15,2.83,.24,.024,group='FrontGlazing')
        box('graphite',s*1.05,1.54,3.01,.13,2.83,.24,.024,group='FrontGlazing')
        # Door leaves are real glazed panels in the exterior group; cutaway
        # hides the panels when occupying the same logical shop.
        frame(s*.50,1.48,3.02,.94,2.70,'clear','FrontGlazing')
        tube('brass',(s*.20,1.06,3.10),(s*.20,1.44,3.10),.022,10,'FrontGlazing')
        # Wall lamps and fascia side trim are above entry clearance.
        box('graphite',s*3.64,2.62,3.14,.19,.30,.13,.025,group='FrontGlazing')
        box('warm',s*3.64,2.59,3.22,.11,.18,.044,.012,group='FrontGlazing')
    box('graphite',0,3.07,0,8.22,.23,6.20,.043,group='Roof')
    box(accent,0,3.26,0,8.12,.19,6.10,.04,group='Roof')
    box('stone',0,3.43,0,8.04,.14,6.05,.025,group='Roof')
    for s in (-1,1):
        box('graphite',s*3.96,3.59,0,.13,.18,5.91,.012,group='Roof')
        box('graphite',0,3.59,s*2.95,7.91,.18,.13,.012,group='Roof')
    box('brass',0,3.10,3.14,4.54,.35,.052,.028,group='FrontGlazing')
    # Same architectural shade language as Lipa, no support in the nav path.
    if kind in ('market','bakery'):
        for i in range(12):
            x=-3.73+i*.678
            box(accent if i%2 else 'linen',x,2.92,3.44,.66,.085,.92,.022,group='Canopy')
        for x in (-3.70,3.70):
            tube('graphite',(x,3.06,3.03),(x,2.86,3.90),.025,9,'Canopy')
        box('graphite',0,2.86,3.90,8.06,.085,.085,.010,group='Canopy')
    # Counter and wall shelving preserve the legacy furniture blocking
    # extents: counter z=-1.62, x±2.7; side displays x±3.33.
    box('oak_dark',0,.28,-1.62,5.36,.39,.73,.04)
    box(accent,0,.72,-1.62,5.35,.79,.71,.045)
    box('terrazzo',0,1.18,-1.62,5.58,.13,.84,.035)
    for i in range(21):
        box('oak',-2.48+i*.248,.72,-1.24,.066,.69,.043,.006,group='DetailNear')
    for s in (-1,1):
        x=s*3.33
        # Open shelving, not a solid placeholder that occludes its stock.
        box('oak_dark',x+s*.34,.96,-.72,.075,1.68,3.50,.012)
        box('oak_dark',x,.25,-.72,.77,.30,3.50,.025)
        for z in (-2.42,.98):
            box('oak',x,.98,z,.76,1.66,.07,.012)
        for z in (-1.48,-.32,.72):
            box('oak_dark',x+s*.11,.98,z,.46,1.65,.045,.008)
        box('oak',x,1.85,-.72,.84,.18,3.56,.018)
        for y in (.48,.94,1.40):
            box('stone',x,y,-.72,.70,.058,3.40,.009)
            # Front trim/handles oriented along the shelf.
            tube('brass',(x-s*.36,y+.04,-2.26),(x-s*.36,y+.04,.86),.009,7,F)
        for z in (-2.16,-1.40,-.64,.12,.88):
            # Real individual boxes/bottles, tucked within the old shelves.
            for y in (.54,1.00,1.46):
                if kind=='clinic':
                    box('porcelain',x-s*.15,y+.095,z,.16,.19,.22,.014)
                    box('teal',x-s*.245,y+.10,z,.012,.09,.18,.003)
                elif kind=='bank':
                    box('linen',x-s*.14,y+.08,z,.22,.16,.24,.006)
                    box('brass',x-s*.26,y+.08,z,.012,.024,.11,.003)
                else:
                    key=['ochre','ivory','sage','copper'][int((z+2.2)*4)%4]
                    lathe(key,x-s*.14,y,z,[(0,.062),(.018,.073),(.14,.072),(.155,.061)],12)
                    lathe('steel',x-s*.14,y+.151,z,[(0,.066),(.02,.064)],12)
    for x in (-2.7,0,2.7):
        # Lighting above head-height hides with roof only; the actual light
        # nodes are controlled separately by the renderer profile.
        tube('graphite',(x,2.95,.55),(x,2.64,.55),.012,8,'Roof')
        lathe('brass',x,2.43,.55,[(0,.23),(.045,.22),(.16,.14),(.22,.06)],20,'Roof')
        lathe('warm',x,2.415,.55,[(0,.15),(.022,.15)],20,'Roof')
    if kind=='market':
        for k in range(3):
            x=-1.80+k*1.32
            box('oak_dark',x,1.31,-1.55,1.18,.15,.55,.026)
            for j in range(3):
                for i in range(5):
                    px=x-.44+i*.20; pz=-1.74+j*.18
                    key=['sage','ochre','copper'][k]
                    m.blobs(key,px,1.47,pz,.17,.16,.17,noise=.10)
                    tube('bark',(px,1.54,pz),(px+.01,1.59,pz),.008,5,F)
    elif kind=='bakery':
        # Original bent-glass pastry case language from cafe 483.
        profile=[(1.26,-1.21),(1.61,-1.21),(1.75,-1.31),(1.82,-1.48),(1.82,-1.97)]
        vs=[(x,y,z) for y,z in profile for x in (-2.48,.50)]
        fs=[(i,i+1,i+3,i+2) for i in range(0,len(vs)-2,2)]
        m.add('clear',vs,fs,'Geometry',True)
        for x in (-2.48,.50):
            for (y,z),(uy,uz) in zip(profile,profile[1:]):
                tube('brass',(x,y,z),(x,uy,uz),.012,8)
        for y,z in ((1.27,-1.21),(1.82,-1.97)):
            tube('brass',(-2.48,y,z),(.50,y,z),.012,8)
        box('clear',-1,1.52,-1.61,2.91,.028,.56,.012)
        for j in range(2):
            for i in range(11):
                x=-2.25+i*.247;y=1.25+j*.29
                lathe('cake',x,y,-1.57,[(0,.066),(.027,.084),(.065,.085),(.09,.063)],14)
                lathe('ivory',x,y+.087,-1.57,[(0,.062),(.027,.036),(.04,.015)],12)
        m.mug(1.28,1.25,-1.58,'porcelain')
    elif kind=='bank':
        for x in (-1.62,1.62):
            box('graphite',x,1.28,-1.62,.34,.06,.28,.03)
            tube('steel',(x,1.30,-1.63),(x,1.53,-1.65),.028,10)
            box('graphite',x,1.65,-1.66,.65,.38,.065,.024)
            box('bluegray',x,1.65,-1.62,.59,.32,.012,.012)
            box('warm',x-.19,1.72,-1.607,.16,.012,.003,.002)
            box('black',x,1.27,-1.34,.53,.035,.18,.014)
            for i in range(9):
                for j in range(3):
                    box('bluegray',x-.22+i*.055,1.294,-1.40+j*.056,.042,.009,.043,.003,group=F)
        box('clear',0,1.72,-1.35,.90,.85,.025,0)
        for x in (-.46,.46):tube('brass',(x,1.27,-1.35),(x,2.15,-1.35),.017,8)
    else:
        for x in (-1.72,-.59,.59,1.72):
            box('porcelain',x,1.33,-1.58,.45,.16,.33,.04)
            for j in range(3):
                lathe('porcelain' if j%2 else 'clear',x-.14+j*.14,1.42,-1.58,[(0,.047),(.025,.05),(.20,.045)],12)
                lathe('teal',x-.14+j*.14,1.61,-1.58,[(0,.048),(.055,.048)],12)
        # Recognisable medical signage mounted on both sides at roof level.
        for z in (-3.10,3.10):
            box('clinic_red',0,3.99,z,.46,1.10,.10,.035,group='Roof')
            box('clinic_red',0,3.99,z,1.10,.46,.10,.035,group='Roof')
    # Existing back-counter clearance; small rear plants never occupy open
    # cells. Rear wall panel and trim are above the nav movement band.
    for x in (-3.36,3.36):a.leafy_plant(x,.11,-2.60,.78)
    box('plaster',0,2.22,-2.83,5.50,1.14,.045,.008)
    for y in (1.80,2.35):box('oak_dark',0,y,-2.79,5.44,.037,.048,.007)
    for x in (-1.68,0,1.68):
        # Original cafe-style wall art/sign panels with inset framing.
        box('oak_dark',x,2.08,-2.75,1.34,.44,.065,.018)
        box('linen',x,2.08,-2.71,1.22,.36,.025,.008)
        for k in range(3):
            box(accent,x,2.18-k*.078,-2.692,.94-k*.17,.025,.004,.002)
    
    # Reception/POS unit, original material/layout vocabulary.
    if kind in ('market','bakery','clinic'):
        x=2.06
        box('black',x,1.29,-1.48,.39,.074,.31,.028)
        tube('graphite',(x,1.32,-1.52),(x,1.48,-1.52),.025,9)
        box('graphite',x,1.58,-1.52,.39,.19,.070,.018)
        box('bluegray',x,1.58,-1.48,.34,.14,.011,.009)
        box('warm',x-.10,1.61,-1.47,.12,.010,.004,.002)

def skyline(floors):
    # The existing tower visual envelopes are 6x5.4m and 2m storeys.
    H=2*floors
    box('concrete',0,.10,0,6.0,.20,5.4,.025)
    box('brick',0,H/2,0,5.94,H,5.34,.035)
    for s in (-1,1):
        # Full-depth plaster ribbons and original-style recessed windows.
        box('cream',s*1.87,H/2,s*2.67,1.74,H,.15,.014)
        box('concrete',s*2.98,H/2,0,.12,H,5.39,.014)
        for lev in range(floors):
            y=1.0+2*lev
            for x in (-1.84,0,1.84):
                # Pane and independent frame on both façades, preserving the
                # original profile, mounted externally rather than painted.
                if s>0:frame(x,y,2.765,1.11,1.38,'lightglass' if (lev+round(x))%5==0 else 'glass')
                else:
                    frame(-x,y,2.765,1.11,1.38,'glass',group='RearTmp')
                box('stone',x,y-.75,s*2.785,1.27,.09,.18,.013)
            for z in (-1.47,1.47):
                box('glass',s*3.055,y,z,.025,1.44,1.10,0)
                for dz in (-.58,.58):box('graphite',s*3.077,y,z+dz,.045,1.48,.06,.009)
                for dy in (-.73,.73):box('graphite',s*3.077,y+dy,z,.055,.055,1.17,.009)
        for x in (-2.81,2.81):
            tube('copper',(x,.26,s*2.705),(x,H-.16,s*2.705),.031,9)
    # Mirror complete original window group for the rear face. Retain winding.
    for (group,key),(v,f,sm) in list(m.B.items()):
        if group=='RearTmp':
            m.add(key,[(-x,y,-z) for x,y,z in v],f,'Geometry')
            m.B.pop((group,key))
    for lev in range(1,floors):
        y=2*lev+.08
        for s in (-1,1):
            z=s*2.78
            box('concrete',0,y,z,2.26,.15,.48,.022)
            zz=z+s*.21
            # Original-style railing at authored spacing; no flat painted balcony.
            tube('graphite',(-1.06,y+.76,zz),(1.06,y+.76,zz),.022,9)
            tube('graphite',(-1.06,y+.17,zz),(1.06,y+.17,zz),.017,8)
            for x in [i*.19 for i in range(-5,6)]:
                tube('graphite',(x,y+.12,zz),(x,y+.76,zz),.012,6,'DetailNear' if abs(x)<.9 else 'Geometry')
    box('concrete',0,H+.10,0,6.22,.31,5.60,.025)
    for s in (-1,1):
        box('cream',0,H+.37,s*2.72,6.12,.32,.14,.014)
        box('cream',s*3.01,H+.37,0,.14,.32,5.43,.014)
    box('graphite',.75,H+.66,-.65,1.90,.72,1.65,.035)
    for x in (-1.4,-.85):
        lathe('steel',x,H+.24,-1.35,[(0,.12),(.27,.12),(.33,.16),(.40,.13)],16)
    # Entry group retained on the public-facing elevation.
    frame(0,1.12,2.79,1.45,2.14,'clear')
    box('lightglass',0,1.12,2.74,1.38,2.06,.025,0)
    box('graphite',0,2.29,2.85,2.0,.12,.45,.015)
    for x in (-.36,.36):tube('brass',(x,.80,2.85),(x,1.15,2.85),.016,8)

builds={f'commercial_{k}':lambda k=k:shop(k) for k in PALETTE}
builds.update({f'skyline_{k}':lambda k=k:skyline(k) for k in range(3,9)})
selected=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(builds)
inventory=m.OUT/'commercial-geometry.json'
counts=json.loads(inventory.read_text()) if inventory.exists() else {}
counts.update({k:m.export(k,builds[k]) for k in selected})
inventory.write_text(json.dumps(counts,indent=2)+'\n')
