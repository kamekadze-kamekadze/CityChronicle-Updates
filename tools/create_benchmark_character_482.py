"""Anatomical CC0 source geometry and original garment/hair assembly for benchmark 0.4.8.2; Blender 4.3+.
Run blender -b -t 2 -P tools/create_benchmark_character_482.py.
Coordinates in the authoring functions are Godot world axes (face +Z).
"""
from pathlib import Path
from math import *
from array import array
import bpy
from mathutils import Vector

dst=Path(__file__).resolve().parent.parent/'src/benchmark/character482_assets'
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def alb(n, rgb, rough=.55, metal=0):
 m=bpy.data.materials.new(n); m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF')
 p.inputs['Base Color'].default_value=(*rgb,1); p.inputs['Roughness'].default_value=rough
 p.inputs['Metallic'].default_value=metal
 m.diffuse_color=(*rgb,1)
 return m
skin=alb('Skin • warm ochre',(0.36,0.145,0.084),.49)
lip=alb('Lips • muted clay',(0.26,.067,.064),.45)
nostril=alb('Occlusion • facial detail',(.044,.014,.012),.69)
hair=alb('Hair • deep espresso',(.036,.017,.008),.49)
hairmid=alb('Hair • warmer strands',(.065,.029,.012),.51)
brow=alb('Eyebrows • espresso',(.040,.021,.013),.61)
eye=alb('Eye • ivory',(.69,.62,.55),.30)
iris=alb('Iris • amber green',(.117,.13,.061),.32)
pupil=alb('Pupil • black brown',(.010,.006,.004),.36)
pin=alb('Brass • small details',(.39,.19,.078),.31,.66)
coat=alb('Coat • auburn cord',(.032,.125,.126),.72)
coat_dark=alb('Coat • seams',(.012,.056,.058),.79)
cotton=alb('Knit top • flax',(.51,.43,.325),.88)
trouser=alb('Trouser • smoked teal',(.092,.071,.057),.78)
seam=alb('Trouser • topstitch',(.18,.129,.084),.82)
shoes=alb('Footwear • walnut leather',(.086,.047,.033),.47)
rubber=alb('Footwear • rubber',(.057,.054,.047),.83)
laces=alb('Footwear • woven lace',(.27,.187,.126),.87)
def detail_normal(mat, mode):
 # Original analytically seamless tangent-space PBR microdetails, packed into GLB.
 n=1024 if mode == "pores" else 512
 pix=array("f")
 for j in range(n):
  for i in range(n):
   a=2*pi*i/n; b=2*pi*j/n
   if mode == 'weave':
    fx=.12*cos(36*a)*sin(44*b)+.045*sin(84*a+4*b)
    fy=.12*sin(36*a)*cos(44*b)+.04*cos(77*b-3*a)
   else:
    fx=.068*sin(24*a+16*b)*cos(32*a-10*b)
    fy=.068*cos(22*b-19*a)*sin(33*b+15*a)
   pix.extend((.5+fx,.5+fy,sqrt(max(0,1-4*(fx*fx+fy*fy)))*.5+.5,1.0))
 im=bpy.data.images.new('Arianna482 '+mode, width=n,height=n, alpha=False)
 im.colorspace_settings.name='Non-Color'
 im.pixels.foreach_set(pix)
 im.update()
 im.pack()
 return im
weave=detail_normal(coat,'weave')
pores=detail_normal(skin,'pores')
for material,im,strength in [(coat,weave,.39),(trouser,weave,.23),(cotton,weave,.20),(skin,pores,.19)]:
 tree=material.node_tree
 tex=tree.nodes.new('ShaderNodeTexImage'); tex.image=im
 nor=tree.nodes.new('ShaderNodeNormalMap'); nor.inputs['Strength'].default_value=strength
 tree.links.new(tex.outputs['Color'],nor.inputs['Color'])
 tree.links.new(nor.outputs['Normal'],tree.nodes.get('Principled BSDF').inputs['Normal'])
def co(p): return (p[0],-p[2],p[1])
def vlerp(a,b,t): return tuple(u+(v-u)*t for u,v in zip(a,b))
def smooth(t): return t*t*(3-2*t)
def loft_profile(ctrl,count, fn):
 y0, y1=ctrl[0][0],ctrl[-1][0]
 out=[]
 for i in range(count):
  y=y0+(y1-y0)*i/(count-1)
  j=next((j for j in range(len(ctrl)-1) if ctrl[j+1][0]>=y),len(ctrl)-2)
  q=(y-ctrl[j][0])/(ctrl[j+1][0]-ctrl[j][0])
  l=ctrl[j];r=ctrl[j+1];p=ctrl[max(0,j-1)];n=ctrl[min(len(ctrl)-1,j+2)]
  f=[]
  for ai in range(1,len(l)):
   s0=(r[ai]-p[ai])/(r[0]-p[0])*(r[0]-l[0])
   s1=(n[ai]-l[ai])/(n[0]-l[0])*(r[0]-l[0])
   f.append((2*q**3-3*q**2+1)*l[ai]+(q**3-2*q**2+q)*s0+(-2*q**3+3*q*q)*r[ai]+(q**3-q*q)*s1)
  out.append((y,*f))
 return fn(out)
# Godot axes authoring; deformation skeleton uses the same physical pivots.
bones=[
('Pelvis',None,(0,.91,0),(0,1.08,0)),
('Spine','Pelvis',(0,1.08,0),(0,1.38,0)),
('Neck','Spine',(0,1.38,0),(0,1.53,0)),
('Head','Neck',(0,1.53,0),(0,1.74,0))]
for s,tag in [(1,'L'),(-1,'R')]:
 bones += [
 ('Eye_'+tag,'Head',(s*.032,1.647,.067),(s*.032,1.667,.067)),
 ('UpperArm_'+tag,'Spine',(s*.162,1.397,0),(s*.261,1.155,.013)),
 ('Forearm_'+tag,'UpperArm_'+tag,(s*.261,1.155,.013),(s*.286,.945,.038)),
 ('Hand_'+tag,'Forearm_'+tag,(s*.286,.945,.038),(s*.288,.846,.044)),
 ('Thigh_'+tag,'Pelvis',(s*.087,.931,0),(s*.091,.548,.025)),
 ('Shin_'+tag,'Thigh_'+tag,(s*.091,.548,.025),(s*.102,.106,.007)),
 ('Foot_'+tag,'Shin_'+tag,(s*.102,.106,.007),(s*.102,.067,.135))]
# Fit facial axes to this shape rather than retaining the old eye joint positions.
from mathutils import Vector
import os
sources=Path(os.environ.get('CC482_MAKEHUMAN', '/tmp/mh482'))
def obj_parser(path):
    vs=[]; uv=[]; fs=[]; group=''
    for line in path.read_text().splitlines():
        t=line.split()
        if not t: continue
        if t[0]=='v': vs.append(Vector(tuple(map(float,t[1:4]))))
        if t[0]=='vt': uv.append(tuple(map(float,t[1:3])))
        if t[0]=='g': group=t[1]
        if t[0]=='f': fs.append((group,[tuple(int(q)-1 for q in f.split('/')[:2]) for f in t[1:]]))
    return vs,uv,fs
mh_v,mh_uv,mh_f=obj_parser(sources/'base.obj')
for ancestry,weight in [('caucasian',.27),('asian',.20),('african',.53)]:
    for line in (sources/(ancestry+'-female-young.target')).read_text().splitlines():
        if not line or line.startswith('#'): continue
        idx,x,y,z=line.split()
        mh_v[int(idx)]+=weight*Vector((float(x),float(y),float(z)))
head_ids=set(i for group,face in mh_f if group=='body' for i,_ in face if mh_v[i].y>6.4)
head_floor=min(p.y for p in mh_v)
head_top=max(mh_v[i].y for i in head_ids)
scale=.1008
head_origin=1.703-head_top*scale
def head_map(v):
    x,y,z=v
    return (x*scale,head_origin+y*scale,z*scale-.069)
def center(p):
    idx=set(i for g,f in mh_f if g==p for i,_ in f)
    return sum((mh_v[i] for i in idx),Vector((0,0,0)))/len(idx)
eye_center={k:head_map(center('joint-'+('l' if k=='L' else 'r')+'-eye')) for k in ['L','R']}
bones=[(name,par,eye_center[name[-1]],tuple(Vector(eye_center[name[-1]])+Vector((0,.023,0)))) if name.startswith('Eye_') else (name,par,a,b) for name,par,a,b in bones]
print('482 eye joints',eye_center,'head mapping',head_origin,head_top)
adata=bpy.data.armatures.new('Arianna articulated rig')
arm=bpy.data.objects.new('BenchmarkRig',adata);bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active=arm; arm.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for name,parent,start,end in bones:
 b=adata.edit_bones.new(name); b.head=co(start); b.tail=co(end)
 if parent:b.parent=adata.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
objlist=[]
def mesh(n,verts,faces,mat,w, uv=None):
 data=bpy.data.meshes.new(n);data.from_pydata([co(p) for p in verts],[],faces);data.update()
 ob=bpy.data.objects.new(n,data);bpy.context.collection.objects.link(ob);ob.parent=arm
 ob.data.materials.append(mat)
 for poly in data.polygons: poly.use_smooth=True
 # Geometry constructors emit reversed faces if their anatomical axis differs; normal
 # recalculation supplies a consistent orientation before export for each closed piece.
 bpy.context.view_layer.objects.active=ob
 # bmesh avoids repeated global mode switches when generating the small strands etc.
 import bmesh
 bm=bmesh.new();bm.from_mesh(data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(data);bm.free()
 group={}
 for i,p in enumerate(verts):
  weights={w:1.0} if isinstance(w,str) else w(p)
  for bn,x in weights.items():
   if x<=.0001: continue
   if bn not in group:group[bn]=ob.vertex_groups.new(name=bn)
   group[bn].add([i],x,'REPLACE')
 md=ob.modifiers.new('Skeletal deformation','ARMATURE');md.object=arm
 if uv:
  layer=data.uv_layers.new()
  for poly in data.polygons:
   ul=[uv[data.loops[li].vertex_index][0] for li in poly.loop_indices]
   for li in poly.loop_indices:
    u,v=uv[data.loops[li].vertex_index]
    layer.data[li].uv=(u+(1 if max(ul)-min(ul)>.5 and u<.5 else 0),v)
 objlist.append(ob);return ob
def around(n, rings, sides, point, mat,w,close=True):
 verts=[point(r,2*pi*j/sides) for r in rings for j in range(sides)]
 faces=[]
 for h in range(len(rings)-1):
  for j in range(sides):
   k=(j+1)%sides;faces.append((h*sides+j,h*sides+k,(h+1)*sides+k,(h+1)*sides+j))
 if close:
  faces += [tuple(reversed(range(sides))),tuple((len(rings)-1)*sides+j for j in range(sides))]
 return mesh(n,verts,faces,mat,w,[(j/sides,i/(len(rings)-1)) for i in range(len(rings)) for j in range(sides)])
def loft(n,rings,mat,w,sides=24,dense=22,warp=None):
 # (height, center x, center z, radius x, radius z)
 def point(r,a):
  y,x,z,rx,rz=r;rx=max(rx,.0007);rz=max(rz,.0007)
  return (x+rx*sin(a),y,z+rz*cos(a)) if warp is None else warp(r,a)
 return loft_profile(rings,dense,lambda rs:around(n,rs,sides,point,mat,w))
def ball(n,p,r,m,w,sides=18,rings=12):
 return around(n,[pi*(i+.001)/(rings-1+.002) for i in range(rings)],sides,lambda a,b:(p[0]+r[0]*sin(a)*sin(b),p[1]-r[1]*cos(a),p[2]+r[2]*sin(a)*cos(b)),m,w)
def tube(n,pts,rads,m,w,sides=8):
 out=[]
 for i,p in enumerate(pts):
  center=Vector(p);t=(Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(0,i-1)])).normalized()
  base=Vector((0,0,1)) if abs(t.z)<.9 else Vector((0,1,0))
  u=t.cross(base).normalized();v=t.cross(u).normalized()
  ra=rads[i] if isinstance(rads,list) else rads; ra=(ra,ra) if isinstance(ra,(float,int)) else ra
  out.append((center,u,v,*ra))
 return around(n,out,sides,lambda r,a:tuple(r[0]+r[1]*r[3]*cos(a)+r[2]*r[4]*sin(a)),m,w)
def G(v,x,width):return exp(-((v-x)/width)**2)
def native_surface(name,source,uv,vs,predicate,convert,weight,material=skin,winding=True):
    fs=[f for g,f in source if (g in ('body','helper-l-eyelashes-1','helper-r-eyelashes-1','HighPolyEyes','') or source is not mh_f) and all(predicate(vs[i]) for i,_ in f)]
    # Remap positions independently of loop UVs: vertices are welded, islands are not.
    ids=sorted(set(i for f in fs for i,_ in f)); idx={j:i for i,j in enumerate(ids)}
    ob=mesh(name,[convert(vs[i]) for i in ids],[tuple(idx[i] for i,_ in f) for f in fs],material,weight)
    ob.data.validate(clean_customdata=False)
    lay=ob.data.uv_layers.new(name='Source UV')
    made={frozenset(idx[i] for i,_ in f): {idx[i]:j for i,j in f} for f in fs}
    for p in ob.data.polygons:
        m=made[frozenset(p.vertices)]
        for li in p.loop_indices:
            k=m[ob.data.loops[li].vertex_index]
            if k>=0: lay.data[li].uv=uv[k]
    return ob,ids
def headweight(p):
    a=smooth(max(0,min(1,(p[1]-1.411)/.104)))
    return {'Head':a,'Neck':1-a}
head,indices=native_surface('Arianna anatomical head • CC0 derivative',mh_f,mh_uv,mh_v,lambda p:p.y>5.76 and abs(p.x)<1.02,head_map,headweight)
# Localized skeletal gaze and an independent eyelid morph preserve the volume of the iris.
head.name='Arianna_Head'
head.shape_key_add(name='Basis')
lid=head.shape_key_add(name='Blink')
for j,idx in enumerate(indices):
    x,y,z=head_map(mh_v[idx])
    k='L' if x>0 else 'R'; ex,ey,ez=eye_center[k]
    d=abs(x-ex)
    falloff=(1-smooth(max(0,min(1,(d-.008)/.009))))*G(y,ey+.004,.010)
    falloff*=smooth(max(0,min(1,(z-ez-.006)/.004)))
    lid.data[j].co.z-=(.0078 if y>ey-.001 else -.0016)*falloff
# Original face pigmentation exported as vertex colors; a separate detail-normal provides pores.
colors=head.data.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='POINT')
for j,idx in enumerate(indices):
    x,y,z=head_map(mh_v[idx])
    face=smooth(max(0,min(1,(z-.024)/.031)))
    flush=face*G(abs(x),.044,.023)*G(y,1.54,.028)
    lipcolor=face*G(x,0,.025)*G(y,1.503,.004)*G(z,.076,.013)
    nostril=face*G(abs(x),.010,.006)*G(y,1.525,.005)*G(z,.079,.011)
    grain=.008*sin(900*x+250*y)*cos(320*z-940*y)
    colors.data[j].color=(max(.046,.40+.12*flush+.09*lipcolor-.13*nostril+grain),max(.025,.202-.033*flush-.06*lipcolor-.08*nostril+grain),max(.02,.124-.03*flush-.017*lipcolor-.053*nostril+grain),1)
skin.diffuse_color=(1,1,1,1)
skin.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(1,1,1,1)
# Solid-color hand skin shares the pore map but does not need the facial color field.
hand_skin=skin.copy();hand_skin.name='Skin • hands';hand_skin.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.4,.202,.124,1)
# Fit professional eye shells with the canonical MakeHuman weighted mappings.
ovs,ouv,ofs=obj_parser(sources/'high-poly.obj')
def eye_vertices():
 out=[]; reading=False
 for raw in (sources/'high-poly.mhclo').read_text().splitlines():
    t=raw.split()
    if not t or t[0].startswith('#'):continue
    if t[0]=='verts':reading=True;continue
    if not reading:continue
    if len(t)==1:
        if not t[0].isdigit():break
        out.append(mh_v[int(t[0])]);continue
    if len(t)!=9:break
    a,b,c=map(int,t[:3]); u,v,w,x,y,z=map(float,t[3:])
    out.append(mh_v[a]*u+mh_v[b]*v+mh_v[c]*w+Vector((x,y,z)))
 return out
ev=eye_vertices(); assert len(ev)==len(ovs),(len(ev),len(ovs))
eye_tex=bpy.data.images.load(str(sources/'brown_eye.png'));eye_tex.pack()
eye.node_tree.links.new((tex:=eye.node_tree.nodes.new('ShaderNodeTexImage')).outputs['Color'],eye.node_tree.nodes.get('Principled BSDF').inputs['Base Color']);tex.image=eye_tex
for s,key in [(1,'L'),(-1,'R')]:
 native_surface('Fitted iris and sclera '+key,ofs,ouv,ev,lambda p:s*p.x>0,head_map,'Eye_'+key,eye)
# Swept, asymmetric curls. Layered ribbon cross sections are sculpted from anatomical scalp dimensions.
cx=0; cy=1.582; cz=.003; rx=.085; ry=.128; rz=.103
def curlpoint(ang,start,end,t,offset):
 theta=start+(end-start)*t
 a=ang+.30*(1-t)+.20*sin(t*pi)+.04*sin(t*12+ang*3)
 d=offset*(.24+.76*sin(pi*t)**.43)
 return (cx+(rx+d)*sin(theta)*sin(a)-.008*sin(theta)**2,cy+(ry+d)*cos(theta),cz+(rz+d)*sin(theta)*cos(a))
for j in range(76):
 a=2*pi*j/76; rear=(1-cos(a))*.5
 start=.06+.07*sin(a*2.7)**2
 end=.86+.94*rear+.13*sin(a)**2+.085*sin(a*7)
 points=[curlpoint(a,start,end,k/18,.005 if j%4 else .010) for k in range(19)]
 radii=[(.0008+.0038*sin(pi*k/18)**.62,.0005+.0016*sin(pi*k/18)**.38) for k in range(19)]
 tube('Directional swept lock %02d'%j,points,radii,hairmid if j%8==2 else hair,'Head',7)
for j in range(16):
 a=2*pi*j/16+1.41
 if cos(a)>.38:continue
 points=[curlpoint(a,.85,1.91+sin(j*2)*.11,k/22,.017) for k in range(23)]
 tube('Secondary layered curl %02d'%j,points,[(.0006+.0040*sin(pi*k/22),.0004+.0017*sin(pi*k/22)) for k in range(23)],hairmid if j%5==0 else hair,'Head',8)
# Scalp coverage behind the curls uses an open partial cap, following the same voluminous sweep.
around('Asymmetric opaque crown',list(range(22)),56,lambda i,a:curlpoint(a,.004,.92+.97*(1-cos(a))*.5,i/21,-.002),hair,'Head',False)
for side,key in [(1,'L'),(-1,'R')]:
 x,y,z=eye_center[key]
 for i in range(17):
    t=i/16
    pos=(x+side*(-.015+.034*t),y+.028+.004*sin(pi*t)-.002*t,z+.013-.006*t)
    tube('Individual eyebrow hair '+key+str(i),[pos,(pos[0]+side*.003,pos[1]+.003*(1-.6*t),pos[2]+.0002),(pos[0]+side*.006,pos[1]+.003,pos[2]-.0002)],[.00049,.00036,.0001],brow,'Head',5)
 ball('Brass stud '+key,(side*.071,1.507,-.006),(.003,.003,.003),pin,'Head',12,8)
# Tailored jacket with ripple variation, knit front and sewn edges.
def upperw(p):
 t=smooth(max(0,min(1,(p[1]-1.03)/.19)))
 return {'Pelvis':1-t,'Spine':t}
body=[(.943,0,.0,.154,.080),(.965,0,.002,.156,.091),(1.041,0,.013,.128,.076),(1.145,0,.008,.112,.070),(1.25,0,.005,.132,.080),(1.332,0,.008,.15,.086),(1.398,0,.002,.161,.066),(1.433,0,-.006,.109,.051),(1.449,0,-.006,.067,.041)]
def drape(r,a):
 y,x,z,rx,rz=r
 d=.0023*sin(a*11+y*38)+.0013*sin(a*17-y*62)
 return x+(rx+d)*sin(a),y,z+(rz+d)*cos(a)
loft('Selvedge utility jacket',body,coat,upperw,48,44,drape)
tube('Knit top inset',[(0,1.015,.097),(0,1.13,.089),(0,1.22,.092),(0,1.33,.103),(0,1.405,.078),(0,1.443,.05)],[ (.035,.002),(.040,.004),(.045,.004),(.049,.006),(.046,.004),(.031,.004)],cotton,upperw,22)
for s,tag in [(1,'L'),(-1,'R')]:
 path=[(s*.040,1.005,.093),(s*.043,1.13,.087),(s*.048,1.234,.092),(s*.056,1.333,.105),(s*.068,1.373,.086),(s*.055,1.434,.049),(s*.047,1.452,.029)]
 tube('Jacket placket '+tag,path,[.004,.004,.004,.007,.010,.009,.004],coat_dark,upperw,10)
 tube('Jacket topstitch '+tag,[(x+s*.007,y,z+.002) for x,y,z in path],.0012,cotton,upperw,7)
 tube('Pocket welt '+tag,[(s*.071,1.108,.072),(s*.091,1.120,.061),(s*.112,1.131,.053)],.004,coat_dark,upperw)
 for i in range(3):
  ball('Jacket closure '+tag+str(i),(s*.052,1.025+i*.048,.088),(.004,.004,.0016),pin,upperw,12,8)
 tube('Shoulder yoke '+tag,[(s*.057,1.438,.031),(s*.091,1.434,.039),(s*.124,1.424,.047),(s*.166,1.393,.043)],.0013,coat_dark,upperw)
 def aw(p,tag=tag):
  a=smooth(max(0,min(1,(p[1]-1.103)/.105)));return {'UpperArm_'+tag:a,'Forearm_'+tag:1-a}
 segment=[(.954,s*.283,.036,.024,.026),(.983,s*.280,.033,.027,.029),(1.055,s*.272,.026,.032,.032),(1.148,s*.258,.015,.035,.039),(1.215,s*.235,.005,.039,.041),(1.322,s*.202,-.002,.043,.044),(1.386,s*.173,.0,.042,.046),(1.414,s*.159,.0,.025,.033)]
 loft('Tailored sleeve '+tag,segment,coat,aw,34,35,drape)
 loft('Cuff '+tag,[(.948,s*.288,.036,.025,.025),(.981,s*.283,.035,.028,.028)],coat_dark,aw,28,8)
 tube('Sleeve seam '+tag,[(x+s*.95*rx,y,z+rz*.18) for y,x,z,rx,rz in segment],.0015,coat_dark,aw)
 hand='Hand_'+tag
 # Real MakeHuman finger/palm topology is oriented about the wrist onto this rig.
 grip=Vector((3.62,2.35,.83))
 down=Vector((1.04,-1.30,1.65)).normalized()
 span=(Vector((1,0,0))-down*down.x).normalized()
 palm=span.cross(down).normalized()
 def vector_from_grip(v,s=s):return Vector((s*v.x,v.y,v.z))-grip
 def hand_map(v,s=s):
  q=vector_from_grip(v,s)
  return (s*(.286+q.dot(span)*.092),.968-q.dot(down)*.093,.034+q.dot(palm)*.085)
 native_surface('Anatomical palm and fingers '+tag,mh_f,mh_uv,mh_v,
    lambda p:s*p.x>3.42 and vector_from_grip(p).dot(down)>-.17,hand_map,hand,hand_skin)
 def lw(p,tag=tag):
  a=smooth(max(0,min(1,(p[1]-.479)/.145)));return {'Thigh_'+tag:a,'Shin_'+tag:1-a}
 leg=[(.081,s*.102,.010,.039,.036),(.147,s*.100,.008,.041,.038),(.278,s*.093,.001,.044,.045),(.395,s*.091,.01,.048,.047),(.548,s*.091,.025,.054,.054),(.655,s*.091,.010,.059,.061),(.773,s*.083,.0,.073,.072),(.901,s*.079,.0,.076,.079),(.960,s*.074,0,.062,.07)]
 loft('Trouser leg '+tag,leg,trouser,lw,36,44,drape)
 tube('Trouser seam '+tag,[(x+s*rx*.97,y,z+rz*.16) for y,x,z,rx,rz in leg],.0013,seam,lw,8)
 # Thin genuine welt and punched eyelets are geometry.
 x=s*.102; ft='Foot_'+tag
 loft('Leather upper '+tag,[(.019,x,.035,.055,.105),(.038,x,.044,.059,.114),(.058,x,.039,.057,.110),(.077,x,.009,.052,.079),(.101,x,.0,.044,.057),(.112,x,-.007,.036,.046)],shoes,ft,36,27)
 loft('Rubber welt and sole '+tag,[(.003,x,.044,.052,.107),(.012,x,.044,.059,.117),(.024,x,.045,.060,.117),(.031,x,.043,.055,.112)],rubber,ft,40,12)
 for i in range(5):
  z=.026+i*.015
  tube('Lacing '+tag+str(i),[(x-.029,.099-i*.005,z),(x,.104-i*.006,z+.002),(x+.028,.099-i*.005,z+.004)],.0024,laces,ft,8)
loft('Trouser waistband',[(.910,0,.0,.153,.080),(.940,0,.0,.153,.081),(.969,0,.0,.147,.079)],trouser,'Pelvis',44,10)
# Join material/skin batches, retaining vertex groups and all assignments.
bpy.ops.object.select_all(action='DESELECT')
# Keep separate eyelid/eye meshes for possible morph/animation refinement later.
for m in [lip,hair,hairmid,brow,pin,coat,coat_dark,cotton,trouser,seam,shoes,rubber,laces]:
 obs=[o for o in objlist if o and o.data and len(o.data.materials) and o.data.materials[0]==m]
 if not obs:continue
 bpy.ops.object.select_all(action='DESELECT')
 for o in obs:o.select_set(True)
 bpy.context.view_layer.objects.active=obs[0]
 if len(obs)>1:
  # Keep object lookup list valid after join.
  for o in obs[1:]: objlist.remove(o)
  bpy.ops.object.join()
 obs[0].name=m.name
bpy.ops.object.select_all(action='SELECT')
dst.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(export_morph=True, export_try_sparse_sk=False, export_try_omit_sparse_sk=False, export_vertex_color='ACTIVE', filepath=str(dst/'arianna_482.glb'),export_format='GLB',export_skins=True,export_animations=False)
print('BENCHMARK CHARACTER EXPORTED',sum(len(o.data.vertices) for o in objlist),sum(len(o.data.polygons) for o in objlist),len(objlist))
# The comparison LOD is a derivative of exactly the same authored skin and pose
# pivots, not a substitute character. Keep full source mesh as the benchmark.
for o in objlist:
 if len(o.data.polygons) < 32:continue
 if o.data.shape_keys is not None: o.shape_key_clear()
 bpy.context.view_layer.objects.active=o
 # Decimate before the armature so the exported group weights remain useful.
 modifier=o.modifiers.new('Benchmark comparison topology','DECIMATE')
 modifier.ratio=.30
 bpy.ops.object.modifier_move_up(modifier=modifier.name)
 bpy.ops.object.modifier_apply(modifier=modifier.name)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(export_morph=True, export_try_sparse_sk=False, export_try_omit_sparse_sk=False, export_vertex_color='ACTIVE', filepath=str(dst/'arianna_482_lod.glb'),export_format='GLB',export_skins=True,export_animations=False)
print('BENCHMARK CHARACTER LOD EXPORTED',sum(len(o.data.vertices) for o in objlist),sum(len(o.data.polygons) for o in objlist),len(objlist))
# Both variants reference the same two external normal maps. Strip their
# GLB buffer views so head and LOD do not each carry an embedded duplicate.
import json, struct
written_textures=set()
def share_normal_maps(path):
 data=path.read_bytes()
 json_len, = struct.unpack_from('<I',data,12)
 doc=json.loads(data[20:20+json_len])
 binary=data[28+json_len:]
 old_views=doc['bufferViews']
 removed=set()
 for info in doc['images']:
  idx=info.pop('bufferView')
  view=old_views[idx]
  name='normal_weave.png' if 'weave' in info['name'] else 'iris_brown.png' if 'brown_eye' in info['name'] else 'normal_skin.png'
  start=view.get('byteOffset',0)
  payload=binary[start:start+view['byteLength']]
  shared=dst/name
  if name in written_textures and shared.read_bytes()!=payload: raise ValueError('Inconsistent original texture between variants '+name)
  shared.write_bytes(payload)
  written_textures.add(name)
  info['uri']=name
  info.pop('mimeType',None)
  removed.add(idx)
 chunks=[]; taken=0; ids={}; compact=[]
 for i,view in enumerate(old_views):
  if i in removed:continue
  ids[i]=len(compact)
  start=view.get('byteOffset',0)
  chunk=binary[start:start+view['byteLength']]
  view['byteOffset']=taken
  compact.append(view)
  chunk+=b'\0'*((-len(chunk))%4)
  taken+=len(chunk);chunks.append(chunk)
 for accessor in doc['accessors']:
  if 'bufferView' in accessor:accessor['bufferView']=ids[accessor['bufferView']]
 doc['bufferViews']=compact
 doc['buffers'][0]['byteLength']=taken
 d=json.dumps(doc,separators=(',',':')).encode()
 d+=b' '*((-len(d))%4)
 b=b''.join(chunks)
 path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(d)+len(b),len(d),0x4E4F534A)+d+struct.pack('<II',len(b),0x004E4942)+b)
print('FACTORED original normal maps across character LODs')
for export in ('arianna_482.glb','arianna_482_lod.glb'):share_normal_maps(dst/export)
