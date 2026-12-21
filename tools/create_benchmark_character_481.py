"""Original procedural sculpt/rig for the graphics benchmark; Blender 4.3+.
Run blender -b -t 2 -P tools/create_benchmark_character_481.py.
Coordinates in the authoring functions are Godot world axes (face +Z).
"""
from pathlib import Path
from math import *
from array import array
import bpy
from mathutils import Vector

dst=Path(__file__).resolve().parent.parent/'src/benchmark/character_assets'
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
hair=alb('Hair • deep espresso',(.021,.013,.01),.60)
hairmid=alb('Hair • warmer strands',(.037,.021,.014),.63)
brow=alb('Eyebrows • espresso',(.040,.021,.013),.61)
eye=alb('Eye • ivory',(.69,.62,.55),.30)
iris=alb('Iris • amber green',(.117,.13,.061),.32)
pupil=alb('Pupil • black brown',(.010,.006,.004),.36)
pin=alb('Brass • small details',(.39,.19,.078),.31,.66)
coat=alb('Coat • auburn cord',(.31,.091,.051),.75)
coat_dark=alb('Coat • seams',(.145,.032,.02),.8)
cotton=alb('Knit top • flax',(.48,.39,.285),.84)
trouser=alb('Trouser • smoked teal',(.035,.09,.097),.76)
seam=alb('Trouser • topstitch',(.073,.125,.127),.8)
shoes=alb('Footwear • walnut leather',(.086,.047,.033),.47)
rubber=alb('Footwear • rubber',(.057,.054,.047),.83)
laces=alb('Footwear • woven lace',(.27,.187,.126),.87)
def detail_normal(mat, mode):
 # Original analytically seamless tangent-space PBR microdetails, packed into GLB.
 n=256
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
 im=bpy.data.images.new('Benchmark481 '+mode, width=n,height=n, alpha=False)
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
adata=bpy.data.armatures.new('Elena articulated rig')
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
# Scaled head rings, with a localized sculpt layer for brow/orbit, cheek, philtrum and nose.
def sculpt(r,a):
 y,_,zc,rw,rd=r
 x=max(rw,.001)*sin(a); z=zc+max(rd,.002)*cos(a)
 if cos(a)>0:
  front=cos(a)**.6
  cheek=.010*G(abs(x),.046,.024)*G(y,1.603,.025)
  orbital=-.009*G(abs(x),.033,.026)*G(y,1.647,.013)
  bridge=(.015*G(y,1.642,.029)*G(x,0,.014)+.024*G(y,1.610,.011)*G(x,0,.018))
  wings=.007*G(abs(x),.013,.010)*G(y,1.603,.006)
  lips=.007*G(x,0,.035)*G(y,1.580,.010)
  z+=front*(cheek+orbital+bridge+wings+lips)
 return x,y,z
head_ctrl=[
 (1.535,0,.027,.015,.021),(1.544,0,.016,.042,.044),(1.560,0,.007,.057,.060),
 (1.585,0,.0,.067,.069),(1.614,0,-.005,.076,.080),(1.645,0,-.009,.080,.085),
 (1.677,0,-.010,.079,.086),(1.707,0,-.014,.073,.079),(1.731,0,-.019,.052,.057),(1.746,0,-.019,.003,.006)]
loft('Sculpt • face and head',head_ctrl,skin,'Head',68,64,sculpt)
loft('Neck',[(1.364,0,-.016,.070,.045),(1.422,0,-.01,.052,.043),(1.474,0,-.009,.044,.043),(1.562,0,-.016,.044,.044)],skin,'Neck',32)
# Curved nostrils, lids with brow and visual thickness. Forward is positive Z.
for s,tag in [(1,'L'),(-1,'R')]:
 ball('Ear shell '+tag,(s*.079,1.621,-.004),(.013,.026,.014),skin,'Head')
 tube('Ear helix '+tag,[(s*.081,1.599,.006),(s*.088,1.611,.009),(s*.090,1.630,.009),(s*.083,1.643,.007)],[(.003,.003),(.003,.004),(.003,.004),(.002,.002)],skin,'Head')
 ball('Ear concha '+tag,(s*.088,1.619,.009),(.004,.010,.003),nostril,'Head')
 ball('Stud '+tag,(s*.083,1.602,.008),(.0035,.0035,.0035),pin,'Head')
 ball('Nostril '+tag,(s*.008,1.602,.097),(.004,.0018,.002),nostril,'Head')
 # Eye sockets are shallow curved caps rather than exposed spheres.
 x=s*.032; y=1.647; front=.067
 ball('Sclera '+tag,(x,y,front),(.0178,.0068,.0058),eye,'Eye_'+tag,28,16)
 ball('Iris '+tag,(x,y,front+.0046),(.0058,.0059,.0021),iris,'Eye_'+tag,24,14)
 ball('Pupil '+tag,(x,y,front+.0063),(.0025,.0025,.0010),pupil,'Eye_'+tag,20,12)
 ball('Eye glint '+tag,(x-.0016,y+.0022,front+.0073),(.0011,.0011,.0004),eye,'Eye_'+tag,10,8)
 for u in (-1,1):
  pts=[(x+dx,y+u*dy,front+dz) for dx,dy,dz in [(-.018,0,0),(-.013,.005,.0034),(-.004,.0066,.0055),(.006,.0067,.0050),(.014,.005,.003),(.018,0,-.001)]]
  tube(('Lower' if u<0 else 'Upper')+' eyelid '+tag,pts,[.0006,.0015,.0017,.0017,.0014,.0006],skin if u<0 else brow,'Head',8)
 tube('Eyebrow '+tag,[(s*.014,1.665,.077),(s*.025,1.669,.075),(s*.037,1.670,.072),(s*.049,1.667,.064),(s*.058,1.663,.056)],[.0009,.0028,.0031,.0021,.0007],brow,'Head',8)
tube('Upper lip',[(-.024,1.580,.066),(-.015,1.582,.074),(-.006,1.585,.079),(0,1.583,.081),(.006,1.585,.079),(.015,1.582,.074),(.024,1.580,.066)],[.001,.0028,.003,.0023,.003,.0028,.001],lip,'Head',10)
tube('Lower lip',[(-.024,1.579,.066),(-.012,1.577,.075),(0,1.576,.080),(.012,1.577,.075),(.024,1.579,.066)],[.0006,.0030,.0035,.0030,.0006],lip,'Head',10)
tube('Mouth opening',[(-.024,1.5795,.067),(-.011,1.580,.078),(0,1.581,.083),(.011,1.580,.078),(.024,1.5795,.067)],[.00035,.00065,.00075,.00065,.00035],nostril,'Head',8)
# Parametric skull cap: hairline varies around the scalp, sweeping back to nape.
def hairpt(t,a):
 length=1.32+.77*(1-cos(a))/2+.11*sin(2*a)
 angle=.012+t*length
 spread=1+.027*sin(18*a+8*t)+.014*sin(31*a-5*t)
 return .089*spread*sin(angle)*sin(a),1.650+.119*cos(angle),-.010+.101*spread*sin(angle)*cos(a)
around('Hair silhouette and scalp', [i/31 for i in range(32)],64,hairpt,hair,'Head')
for i in range(56):
 a=2*pi*i/56
 pts=[hairpt(t/19,a+.21*sin(t/19*2.25)) for t in range(2,20)]
 pts=[(x*1.008,y+.00045,z*1.008) for x,y,z in pts]
 tube('Hair ribbon %02d'%i,pts,[.00047+.00052*sin(pi*j/17) for j in range(18)],hairmid if i%3==0 else hair,'Head',5)
ball('Low tied hair',(.008,1.552,-.100),(.040,.057,.038),hair,'Head',28,16)
for i in range(14):
 a=2*pi*i/14
 tube('Tied strand %02d'%i,[(.009+.031*sin(a+.2*t),1.576-.012*t,-.106+.022*cos(a+.1*t)) for t in range(6)],[.003,.005,.004,.003,.002,.001],hairmid if i%4==0 else hair,'Head',6)
# Tailored jacket with ripple variation, knit front and sewn edges.
def upperw(p):
 t=smooth(max(0,min(1,(p[1]-1.03)/.19)))
 return {'Pelvis':1-t,'Spine':t}
body=[(.929,0,.0,.135,.075),(.96,0,.002,.148,.086),(1.041,0,.013,.128,.076),(1.145,0,.008,.112,.070),(1.25,0,.005,.132,.080),(1.332,0,.008,.15,.086),(1.398,0,.002,.161,.066),(1.433,0,-.006,.109,.051),(1.449,0,-.006,.067,.041)]
def drape(r,a):
 y,x,z,rx,rz=r
 d=.0023*sin(a*11+y*38)+.0013*sin(a*17-y*62)
 return x+(rx+d)*sin(a),y,z+(rz+d)*cos(a)
loft('Cord jacket • sculpted drape',body,coat,upperw,48,44,drape)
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
 ball('Palm and knuckle pad '+tag,(s*.29,.907,.042),(.022,.044,.014),skin,hand,24,18)
 # Slight asymmetric curl and shorter outer digit.
 for i in range(4):
  x=s*(.273+i*.010); end=.820+abs(i-1.4)*.008
  points=[(x,.890,.044),(x+s*.001,.867,.047),(x+s*.002,.847,.051),(x+s*.002,end,.054),(x+s*.001,end-.002,.055)]
  tube('Finger %s %d'%(tag,i),points,[.0063,.0057,.005,.004,.0006],skin,hand,12)
  ball('Nail %s %d'%(tag,i),(x+s*.001,end+.006,.057),(.0035,.006,.0016),lip,hand,12,8)
 tube('Opposed thumb '+tag,[(s*.274,.919,.040),(s*.259,.900,.050),(s*.257,.883,.060),(s*.258,.871,.064)],[.011,.008,.007,.003],skin,hand,14)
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
for m in [skin,lip,nostril,hair,hairmid,brow,eye,iris,pupil,pin,coat,coat_dark,cotton,trouser,seam,shoes,rubber,laces]:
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
bpy.ops.export_scene.gltf(filepath=str(dst/'elena_481.glb'),export_format='GLB',export_skins=True,export_animations=False)
print('BENCHMARK CHARACTER EXPORTED',sum(len(o.data.vertices) for o in objlist),sum(len(o.data.polygons) for o in objlist),len(objlist))
# The comparison LOD is a derivative of exactly the same authored skin and pose
# pivots, not a substitute character. Keep full source mesh as the benchmark.
for o in objlist:
 if len(o.data.polygons) < 32:continue
 bpy.context.view_layer.objects.active=o
 # Decimate before the armature so the exported group weights remain useful.
 modifier=o.modifiers.new('Benchmark comparison topology','DECIMATE')
 modifier.ratio=.30
 bpy.ops.object.modifier_move_up(modifier=modifier.name)
 bpy.ops.object.modifier_apply(modifier=modifier.name)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(dst/'elena_481_lod.glb'),export_format='GLB',export_skins=True,export_animations=False)
print('BENCHMARK CHARACTER LOD EXPORTED',sum(len(o.data.vertices) for o in objlist),sum(len(o.data.polygons) for o in objlist),len(objlist))
# Both variants reference the same two external normal maps. Strip their
# GLB buffer views so head and LOD do not each carry an embedded duplicate.
import json, struct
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
  name='normal_weave.png' if 'weave' in info['name'] else 'normal_skin.png'
  start=view.get('byteOffset',0)
  payload=binary[start:start+view['byteLength']]
  shared=dst/name
  if shared.exists() and shared.read_bytes()!=payload: raise ValueError('Inconsistent original texture between variants '+name)
  shared.write_bytes(payload)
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
for export in ('elena_481.glb','elena_481_lod.glb'):share_normal_maps(dst/export)
