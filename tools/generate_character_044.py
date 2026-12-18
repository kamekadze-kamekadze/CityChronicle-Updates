"""Original CityChronicle pilot. From repo root:
blender -b -t 2 --python tools/generate_character_044.py
Coordinates use meters, Blender -Y forward; glTF produces +Z forward.
The generator is the editable source; no external geometry, textures or motion.
"""
import bpy
import math
from mathutils import Euler, Quaternion, Vector
from pathlib import Path
from math import sin, cos, pi

OUT = Path(__file__).resolve().parents[1] / "src/assets/characters"
OUT.mkdir(parents=True, exist_ok=True)
COLORS = {
    "Skin": (.57,.30,.193), "Hair": (.053,.025,.019),
    "Eye": (.067,.16,.118), "EyeWhite": (.72,.68,.62),
    "Top": (.068,.22,.214), "Pants": (.044,.073,.11),
    "Shoes": (.05,.052,.059), "Trim": (.62,.46,.26),
    "Lip": (.31,.087,.075),
}
BONES = {
    "pelvis": ((0,0,.92),(0,0,1.015),None),
    "spine": ((0,0,1.015),(0,0,1.22),"pelvis"),
    "chest": ((0,0,1.22),(0,0,1.43),"spine"),
    "neck": ((0,0,1.43),(0,0,1.52),"chest"),
    "head": ((0,0,1.52),(0,0,1.76),"neck"),
}

for s, side in [(1,"L"),(-1,"R")]:
    hip=(s*.092,0,.936); knee=(s*.101,-.026,.52); ankle=(s*.102,.015,.106)
    shoulder=(s*.195,0,1.376); elbow=(s*.239,.009,1.127)
    hand=(s*.254,-.025,.904)
    BONES.update({
        f"thigh.{side}": (hip,knee,"pelvis"),
        f"shin.{side}": (knee,ankle,f"thigh.{side}"),
        f"foot.{side}": (ankle,(s*.102,-.135,.068),f"shin.{side}"),
        f"upper_arm.{side}": (shoulder,elbow,"chest"),
        f"forearm.{side}": (elbow,hand,f"upper_arm.{side}"),
        f"hand.{side}": (hand,(s*.26,-.039,.795),f"forearm.{side}"),
    })


class Geometry:
    def __init__(self, detail):
        self.detail = detail
        self.vert, self.faces, self.mat, self.weights = [], [], [], []

    def rings(self, rows, n, mat, weights, tweak=None):
        """Rows (z, x, y, half width, half depth), from bottom to top."""
        start=len(self.vert)
        for row, (z,x,y,rx,ry) in enumerate(rows):
            for j in range(n):
                a = 2*pi*j/n
                off = tweak(row, a) if tweak else (0,0,0)
                self.vert.append((x+rx*cos(a)+off[0],y+ry*sin(a)+off[1],z+off[2]-.025))
                self.weights.append(weights(z) if callable(weights) else {weights:1})
        def face(ids):
            self.faces.append(tuple(ids)); self.mat.append(mat)
        face(reversed(range(start,start+n)))
        for i in range(len(rows)-1):
            lo=start+i*n; hi=lo+n
            for j in range(n):
                k=(j+1)%n
                face((lo+j,lo+k,hi+k,hi+j))
        end=start+(len(rows)-1)*n
        face(range(end,end+n))

    def ell(self, center, axes, mat, bone, n, rows):
        x,y,z=center; rx,ry,rz=axes
        rr=[]
        for i in range(rows+1):
            a=-pi/2+pi*(.016+.968*i/rows)
            rr.append((z+rz*sin(a),x,y,rx*cos(a),ry*cos(a)))
        self.rings(rr,n,mat,bone)

    def body(self):
        d=self.detail; n=(18,14,5)[d]
        def spine(z):
            return blend(z, [(1.00,"pelvis"),(1.14,"spine"),(1.28,"chest")])
        def leg(z,side):
            return blend(z, [(.12,f"foot.{side}"),(.20,f"shin.{side}"),
                             (.433,f"shin.{side}"),(.596,f"thigh.{side}"),
                             (.822,f"thigh.{side}"),(.956,"pelvis")])
        def arm(z,side):
            return blend(z, [(.893,f"hand.{side}"),(.957,f"forearm.{side}"),
                             (1.071,f"forearm.{side}"),(1.190,f"upper_arm.{side}")])
        def shoulder(z,side):
            return blend(z, [(1.291,f"upper_arm.{side}"),(1.404,"chest")])
        torso=[
            (.965,0,.009,.150,.094),(1.004,0,.008,.151,.094),
            (1.08,0,.003,.145,.088),(1.155,0,.006,.152,.093),
            (1.215,0,.005,.173,.102),(1.28,0,.007,.185,.108),
            (1.339,0,.012,.192,.097),(1.380,0,.013,.191,.081),
            (1.403,0,.010,.149,.073),(1.426,0,.002,.083,.063)]
        self.rings(thin(torso,d),n,"Top",spine)
        self.rings([(1.421,0,.001,.081,.061),(1.439,0,0,.071,.055)],n,"Trim","chest")
        self.rings([(1.432,0,0,.061,.050),(1.477,0,-.002,.056,.049),(1.531,0,-.007,.055,.049)],n,"Skin","neck")
        self.rings([(.867,0,.005,.138,.088),(.909,0,.006,.167,.102),(.967,0,.008,.153,.094),(.977,0,.007,.149,.092)],n,"Pants","pelvis")
        for s,side in [(1,"L"),(-1,"R")]:
            leg_rows=[
                (.103,s*.103,.014,.045,.047),(.117,s*.103,.014,.051,.051),
                (.178,s*.103,.018,.052,.054),(.25,s*.108,.023,.058,.060),
                (.338,s*.107,.02,.066,.070),(.445,s*.103,-.009,.064,.067),
                (.518,s*.100,-.026,.067,.069),(.585,s*.101,-.024,.074,.077),
                (.71,s*.091,-.005,.081,.084),(.822,s*.088,.005,.086,.094),
                (.906,s*.085,.008,.079,.084),(.942,s*.084,.006,.061,.064),
            ]
            self.rings(thin(leg_rows,d),n,"Pants",lambda z:leg(z,side))
            self.rings([(.025,s*.102,-.059,.058,.107),(.038,s*.102,-.059,.060,.108),(.047,s*.102,-.058,.058,.105)],n,"Trim",f"foot.{side}")
            self.rings(thin([(.043,s*.102,-.057,.057,.103),(.064,s*.102,-.056,.058,.106),(.086,s*.102,-.043,.056,.094),(.107,s*.102,-.018,.048,.067),(.135,s*.102,.008,.040,.044)],d),n,"Shoes",f"foot.{side}")
            # Jacket/tee sleeves; contiguous arm thickness is based on its centerline.
            self.rings(thin([(1.236,s*.227,-.005,.058,.057),(1.253,s*.226,-.002,.060,.061),(1.313,s*.209,.003,.068,.069),(1.362,s*.197,.008,.071,.071),(1.397,s*.180,.010,.057,.054),(1.416,s*.169,.012,.031,.034)],d),n,"Top",lambda z:shoulder(z,side))
            self.rings([(1.234,s*.226,-.004,.057,.056),(1.25,s*.226,-.003,.060,.062)],n,"Trim",f"upper_arm.{side}")
            self.rings(thin([(.886,s*.252,-.028,.026,.030),(.918,s*.252,-.020,.029,.032),(.99,s*.250,-.006,.035,.038),(1.052,s*.243,.011,.044,.045),(1.111,s*.240,.016,.045,.048),(1.158,s*.234,.008,.045,.043),(1.222,s*.228,.002,.052,.050),(1.266,s*.218,.004,.050,.048)],d),n,"Skin",lambda z:arm(z,side))
            hand=f"hand.{side}"
            self.ell((s*.254,-.033,.869),(.029,.035,.055),"Skin",hand,n,(8,6,4)[d])
            if d<2:
                for i in range(4):
                    shift=(i-1.5)*.013
                    self.ell((s*.254+shift,-.038+.005*abs(i-1.5),.819+abs(i-1.2)*.005),(.009,.012,.028-.003*abs(i-1.2)),"Skin",hand,(12,8)[d],(8,5)[d])
                self.ell((s*.227,-.049,.853),(.013,.018,.027),"Skin",hand,12,7)

    def head(self):
        d=self.detail; n=(34,24,9)[d]
        rows=[
          (1.496,0,-.021,.026,.029),(1.507,0,-.022,.047,.047),
          (1.52,0,-.015,.063,.061),(1.539,0,-.010,.076,.080),
          (1.556,0,-.005,.086,.091),(1.572,0,-.001,.092,.096),
          (1.589,0,.002,.094,.097),(1.605,0,.004,.093,.094),
          (1.624,0,.010,.093,.095),(1.644,0,.014,.094,.094),
          (1.664,0,.016,.095,.091),(1.686,0,.018,.094,.087),
          (1.707,0,.020,.091,.081),(1.729,0,.022,.081,.074),
          (1.750,0,.023,.066,.059),(1.766,0,.023,.038,.032),(1.774,0,.023,.006,.007)]
        rows=thin(rows,d)
        def contours(row,a):
            z,x,y,rx,ry=rows[row]; xx=rx*cos(a)
            if sin(a)>0: return (0,0,0)
            # Model sockets, cheek ridges and nose directly into the head surface.
            socket=.009*math.exp(-((abs(xx)-.037)/.019)**2-((z-1.626)/.014)**2)
            cheek=.010*math.exp(-((abs(xx)-.055)/.022)**2-((z-1.594)/.027)**2)
            bridge=.011*math.exp(-(xx/.012)**2-((z-1.614)/.032)**2)
            nose=.020*math.exp(-(xx/.016)**2-((z-1.593)/.013)**2)
            return (0,(socket-cheek-bridge-nose)*(-sin(a))**4,0)
        self.rings(rows,n,"Skin","head",contours)
        for s in (-1,1):
            self.ell((s*.092,.010,1.595),(.015,.021,.032),"Skin","head",(20,12,6)[d],(10,7,4)[d])
            self.ell((s*.038,-.069,1.626),(.021,.014,.0095),"EyeWhite","head",(20,12,6)[d],(10,6,4)[d])
            self.ell((s*.038,-.082,1.627),(.009,.004,.0085),"Eye","head",(24,12,6)[d],(10,6,4)[d])
            if d==0:
                self.ell((s*.038,-.0856,1.627),(.0038,.0017,.004),"Hair","head",16,8)
                for i in range(3):
                    self.ell((s*(.019+i*.017),-.079+i*.0011,1.649+.005*sin(pi*i/2)),(.010,.003,.0031),"Hair","head",12,6)
            else:
                self.ell((s*.039,-.076,1.649),(.023,.005,.0034),"Hair","head",12,5)
        self.ell((0,-.097,1.593),(.016,.017,.014),"Skin","head",(28,14,6)[d],(12,7,4)[d])
        self.ell((0,-.090,1.551),(.029,.008,.0054),"Lip","head",(26,16,8)[d],(9,6,4)[d])
        # Haircap geometry defines a raised front hairline, low nape and sideburns.
        cap=[
          (1.585,0,.025,.098,.092),(1.602,0,.025,.100,.094),
          (1.623,0,.024,.100,.096),(1.649,0,.023,.101,.101),
          (1.675,0,.025,.103,.103),(1.704,0,.027,.103,.101),
          (1.726,0,.027,.101,.097),(1.748,0,.029,.089,.087),
          (1.768,0,.026,.074,.076),(1.785,0,.022,.049,.055),
          (1.797,0,.022,.017,.022),(1.799,0,.024,.003,.003)]
        cap=thin(cap,d)
        def hairline(i,a):
            front=max(0,-sin(a))
            fall=max(0,(1.751-cap[i][0])/.166)
            wave=sin(11*a+3*i)*.0009 if d<2 else 0
            return (wave*cos(a),wave*sin(a),fall*(.091*front**.60+.011*front*cos(a)))
        self.rings(cap,n,"Hair","head",hairline)
        if d<2:
            for i in range(4 if d==0 else 2):
                self.ell((-.048+.019*i,-.023+.002*i,1.775-.003*i),
                         (.031,.047,.014),"Hair","head",(20,12)[d],(9,5)[d])

    def build(self):
        self.body()
        self.head()
        mesh=bpy.data.meshes.new("CitizenGeometry")
        mesh.from_pydata(self.vert,[],self.faces)
        mesh.validate(); mesh.update()
        ob=bpy.data.objects.new("CitizenMesh",mesh)
        bpy.context.collection.objects.link(ob)
        ids={}
        for key,col in COLORS.items():
            mat=bpy.data.materials.new("CC_"+key)
            mat.diffuse_color=(*col,1.0)
            mat.use_nodes=True
            bsdf=mat.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs["Base Color"].default_value=(*col,1)
            bsdf.inputs["Roughness"].default_value=.86 if key in {"Top","Pants"} else .68
            ids[key]=len(mesh.materials)
            mesh.materials.append(mat)
        for p,mat in zip(mesh.polygons,self.mat):
            p.material_index=ids[mat]; p.use_smooth=True
        groups={name:ob.vertex_groups.new(name=name) for name in BONES}
        for i,weights in enumerate(self.weights):
            for name,w in weights.items():
                if w>0:
                    groups[name].add([i],w,"REPLACE")
        mesh.calc_loop_triangles()
        return ob,len(mesh.loop_triangles)


def thin(rows,d):
    stride=(1,2,4)[d]
    return rows[::stride]+([rows[-1]] if (len(rows)-1)%stride else [])


def blend(z, keys):
    if z<=keys[0][0]: return {keys[0][1]:1}
    for (a,left),(b,right) in zip(keys,keys[1:]):
        if z<=b:
            t=(z-a)/(b-a)
            return {left:1-t,right:t}
    return {keys[-1][1]:1}


def make_rig(ob):
    arm=bpy.data.armatures.new("CitizenSkeleton")
    rig=bpy.data.objects.new("CitizenRig",arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    for name,(h,t,parent) in BONES.items():
        b=arm.edit_bones.new(name)
        b.head=Vector(h)-Vector((0,0,.025)); b.tail=Vector(t)-Vector((0,0,.025))
        if parent is not None: b.parent=arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    ob.parent=rig
    mod=ob.modifiers.new("Skin","ARMATURE"); mod.object=rig
    return rig


DURATIONS = {"idle":72, "walk":26, "run":20, "turn":24, "stop":20, "talk":50}


def clamped(v, lo=0., hi=1.):
    return min(hi, max(lo, v))


def eased(v):
    return v*v*(3-2*v)


def angle_between(v):
    """Pitch (about Blender +X) of a down-pointing bone in the YZ plane."""
    return math.atan2(v.y, -v.z)


def sagittal_rotation(rig, name, angle):
    # Map the model's sagittal axis into the bone's rest frame. This avoids
    # x-roll assumptions at mirrored knees, toes, elbows and shoulders.
    axis = rig.data.bones[name].matrix_local.to_quaternion().inverted() @ Vector((1,0,0))
    return Quaternion(axis, angle)


def solve_leg(rig, side, model, translation, heel_pitch, rotations):
    """Analytical, offline IK bake. The foot sticks to its target in stance."""
    thigh=f"thigh.{side}"; shin=f"shin.{side}"; foot=f"foot.{side}"
    hip=Vector(BONES[thigh][0])+translation
    bend=Vector(BONES[shin][0])
    ankle=Vector(BONES[foot][0])
    target=Vector((hip.x, model[0], model[1]))
    knee0=bend-Vector(BONES[thigh][0]); shin0=ankle-bend
    a=knee0.length; b=shin0.length
    ray=target-hip
    dist=min(a+b-.0005,max(abs(a-b)+.0005,ray.length))
    ray=ray.normalized()
    proj=(a*a-b*b+dist*dist)/(2*dist)
    knee=hip+ray*proj+Vector((0,ray.z,-ray.y))*math.sqrt(max(0,a*a-proj*proj))
    endpoint=hip+ray*dist
    first=angle_between(knee-hip)-angle_between(knee0)
    total=angle_between(endpoint-knee)-angle_between(shin0)
    for key,angle in [(thigh,first),(shin,total-first),(foot,heel_pitch-total)]:
        rotations[key]=sagittal_rotation(rig,key,angle)


def gait_target(t, running, stride_scale=1.):
    """Relative ankle path; horizontal stance speed matches nominal game speed."""
    stance=.38 if running else .58
    stride=(3.25*20/30 if running else 1.65*26/30)*stance*stride_scale
    reach=stride/2
    if t<=stance:
        q=t/stance
        # The ball/heel is slightly raised during planting and toe-off. The
        # envelope keeps the outsole from intersecting the floor during roll.
        pitch=(.09*(1-q)**5-.23*q**7)*stride_scale
        return -reach+2*reach*q, .106+.105*abs(sin(pitch)), pitch
    swing=(t-stance)/(1-stance)
    lift=(.245 if running else .132)*stride_scale*sin(pi*swing)**1.35
    pitch=(-.23*(1-swing)-.31*sin(pi*swing)+.09*swing)*stride_scale
    return reach-2*reach*eased(swing), .106+lift+.105*abs(sin(pitch)), pitch


def motion(rig, name):
    action=bpy.data.actions.new(name)
    rig.animation_data_create()
    rig.animation_data.action=action
    for f in range(DURATIONS[name]+1):
        t=f/DURATIONS[name]
        a=2*pi*t
        body={}
        limbs={}
        move=Vector((0,0,0))
        if name=="idle":
            body["chest"]=(.011*sin(a),.012*sin(a),.008*sin(a))
            body["head"]=(.014*sin(a),.025*sin(a),-.009*sin(a))
            move.z=-.006+.003*sin(a)
        if name in ("walk","run","stop"):
            running=name=="run"
            warmup=1. if name!="stop" else (1-t)**2
            # Lowest at the long-stride contact, highest when feet pass. IK
            # absorbs height changes in the knees, not by stretching bones.
            move.z=warmup*(-.086-.061*cos(2*a) if running else -.073-.059*cos(2*a))
            body["spine"]=(.055*sin(a)*warmup,0,.022*sin(a)*warmup)
            body["chest"]=((-.115 if running else -.029)*warmup,.09*sin(a)*warmup,-.025*sin(a)*warmup)
            body["head"]=(.024*cos(2*a)*warmup,-.05*sin(a)*warmup,.014*sin(a)*warmup)
            for s,side in [(1,"L"),(-1,"R")]:
                phase=(t+(0.0 if s==1 else .5))%1.
                y,z,pitch=gait_target(phase,running,warmup)
                y+=.015
                solve_leg(rig,side,(y,z),move,pitch,limbs)
                swing=cos(2*pi*phase)
                limbs[f"upper_arm.{side}"]=sagittal_rotation(rig,f"upper_arm.{side}",(-.63 if running else -.34)*swing*warmup)
                limbs[f"forearm.{side}"]=sagittal_rotation(rig,f"forearm.{side}",(-1.13 if running else -.18)*warmup-.18*max(0,swing)*warmup)
                limbs[f"hand.{side}"]=sagittal_rotation(rig,f"hand.{side}",.09*swing*warmup)
        elif name=="turn":
            emphasis=sin(pi*t)**2
            move.z=-.037*emphasis
            body["head"]=(0,.21*sin(pi*t),0)
            body["chest"]=(0,.13*sin(pi*t),.018*sin(a))
            for s,side in [(1,"L"),(-1,"R")]:
                lead=s*sin(a)
                solve_leg(rig,side,(.015-.10*lead*emphasis,.106+.085*max(0,lead)*emphasis),move,0,limbs)
        elif name=="talk":
            emphasis=sin(pi*t)**2
            body["head"]=(.08*sin(2*a),.07*sin(a),.045*sin(a))
            body["chest"]=(.024*sin(a),.044*sin(a),0)
            limbs["upper_arm.R"]=sagittal_rotation(rig,"upper_arm.R",-.42*emphasis)
            limbs["forearm.R"]=sagittal_rotation(rig,"forearm.R",-.76*emphasis)
            limbs["hand.R"]=sagittal_rotation(rig,"hand.R",.15*sin(3*a)*emphasis)
        for bone in rig.pose.bones:
            bone.rotation_mode='QUATERNION'
            bone.rotation_quaternion=limbs.get(bone.name) or Euler(body.get(bone.name,(0,0,0)), 'XYZ').to_quaternion()
            bone.keyframe_insert("rotation_quaternion",frame=f,group=bone.name)
            if bone.name=="pelvis":
                bone.location=bone.bone.matrix_local.to_quaternion().inverted() @ move
                bone.keyframe_insert("location",frame=f,group=bone.name)
    rig.animation_data.action=None
    track=rig.animation_data.nla_tracks.new()
    track.name=name
    strip=track.strips.new(name,0,action)
    strip.name=name


for lod in range(3):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps=30
    bpy.context.scene.frame_start=0
    ob,triangles=Geometry(lod).build()
    rig=make_rig(ob)
    for name in DURATIONS:
        motion(rig,name)
    bpy.context.scene.frame_set(0)
    out=OUT/f"citizen_lod{lod}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(out), export_format="GLB",
        export_animations=True, export_animation_mode="NLA_TRACKS",
        export_apply=False, export_image_format="AUTO", export_extras=False,
    )
    print(f"PILOT {out.name}: {triangles} triangles, {len(BONES)} bones, {out.stat().st_size} bytes")
