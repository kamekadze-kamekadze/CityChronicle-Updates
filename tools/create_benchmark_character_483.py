"""Anatomical CC0 source geometry and original garment/hair assembly for benchmark 0.4.8.3; Blender 4.3+.
Run blender -b -t 2 -P tools/create_benchmark_character_483.py.
Coordinates in the authoring functions are Godot world axes (face +Z).
"""
from pathlib import Path
import os
from math import *
from array import array
import bpy
from mathutils import Vector

project=Path(__file__).resolve().parent.parent
variant=os.environ.get('CC049_VARIANT','')
hair_style=int(os.environ.get('CC049_HAIR','0'))
assert hair_style in (0,1,2)
if variant:
    variant_sex,variant_age=variant.split('_')
    assert variant_sex in ('male','female') and variant_age in ('young','old','child')
    dst=project/'src/assets/city_original_049/characters'/variant
    if hair_style:dst=dst/('hair_'+str(hair_style))
else:
    variant_sex,variant_age='female','young'
    assert not hair_style, 'Hair modules need an explicit city anatomy variant'
    dst=project/'src/benchmark/character483_assets'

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
hair=alb('Hair • continuous swept scalp',(.043,.023,.011),.67)
hairmid=alb('Hair • alpha clip swept cards',(.058,.030,.013),.53)
brow=alb('Eyebrows • espresso',(.040,.021,.013),.61)
eye=alb('Eye • projected limbal iris',(.69,.62,.55),.34)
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
mh_base,mh_uv,mh_f=obj_parser(sources/'base.obj')
def macro_shape(sex,age):
    result=[v.copy() for v in mh_base]
    for ancestry,weight in [('caucasian',.27),('asian',.20),('african',.53)]:
        for line in (sources/(ancestry+'-'+sex+'-'+age+'.target')).read_text().splitlines():
            if not line or line.startswith('#'): continue
            idx,x,y,z=line.split()
            result[int(idx)]+=weight*Vector((float(x),float(y),float(z)))
    return result
mh_reference=macro_shape('female','young')
mh_v=macro_shape(variant_sex,variant_age) if variant else mh_reference
# Select the original anatomical seam by vertex identity, not arbitrary
# coordinates on the changed male/child source. All 50 neck-boundary vertices
# survive the change, with the exact native UV topology.
head_ids=set(i for group,face in mh_f if group=='body' for i,_ in face if mh_reference[i].y>6.4)
head_selection={i for group,face in mh_f if group=='body' for i,_ in face if mh_reference[i].y>5.76 and abs(mh_reference[i].x)<1.02}
head_floor=min(p.y for p in mh_v)
head_top=max(mh_v[i].y for i in head_ids)
scale=.1008*(1.24 if variant_age=='child' and variant else 1.)
head_origin=(1.735 if variant_age=='child' and variant else (1.715 if variant_sex=='male' else 1.703))-head_top*scale
def center(p,positions=None):
    idx=set(i for g,f in mh_f if g==p for i,_ in f)
    pos=mh_v if positions is None else positions
    return sum((pos[i] for i in idx),Vector((0,0,0)))/len(idx)
# Align the eye axis to the calibrated original depth while retaining the
# native facial protrusions, eye separation and male/age morphology.
head_depth=.069 if not variant else center('joint-l-eye').z*scale-.0411
def head_map(v):
    x,y,z=v
    return (x*scale,head_origin+y*scale,z*scale-head_depth)
def body_map(p):
    x,y,z=p
    if not variant:return tuple(p)
    # Widen the masculine shoulder and waist, narrow pelvis and scale the
    # child's shoulders relative to the larger head, while staying on the
    # authored arm and leg pivots. Skin and garment get the same transform.
    if variant_sex=='male':
        wide=1.+.19*exp(-((y-1.356)/.16)**2)+.075*exp(-((y-1.05)/.15)**2)-.045*exp(-((y-.88)/.12)**2)
    else: wide=1.
    if variant_age=='child':wide*=.89+.09*min(1,max(0,(y-1.35)/.09))
    if y>1.43:wide=1+(wide-1)*max(0,(1.53-y)/.10)
    return (x*wide,y,z)
if variant:
    bones=[(name,par,body_map(a),body_map(b)) if not name.startswith('Eye_') and name not in ('Head','Neck') else (name,par,a,b) for name,par,a,b in bones]
eye_center={k:head_map(center('joint-'+('l' if k=='L' else 'r')+'-eye')) for k in ['L','R']}
bones=[(name,par,eye_center[name[-1]],tuple(Vector(eye_center[name[-1]])+Vector((0,.023,0)))) if name.startswith('Eye_') else (name,par,a,b) for name,par,a,b in bones]
# Rebase finger geometry at native wrist and reconstruct the digit articulation
# from the MakeHuman landmark joints rather than distorting a guessed axis.
def hand_frame(s,key,positions=None):
 token=key.lower()
 wrist=center('joint-'+token+'-hand',positions)
 mcp=[center(f'joint-{token}-finger-{i}-1',positions) for i in range(2,6)]
 tips=[center(f'joint-{token}-finger-{i}-4',positions) for i in range(2,6)]
 down=(sum(tips,Vector())/4-wrist).normalized()
 width=(mcp[0]-mcp[-1]); width=(width-down*width.dot(down)).normalized()
 palm=down.cross(width).normalized()*s
 def fit(p):
  q=p-wrist
  a,b,c=q.dot(width), q.dot(down), q.dot(palm)
  # 20° tilt about the palm's long axis preserves volume in frontal and side views.
  return body_map((s*(.286+a*.094*.94-c*.101*.342),.949-b*.076,.036+a*.094*.342+c*.101*.94))
 fingers=[[center(f'joint-{token}-finger-{f}-{j}',positions) for j in range(1,5)] for f in range(1,6)]
 return wrist,down,width,palm,fit,fingers
hands={key:hand_frame(s,key) for s,key in [(1,'L'),(-1,'R')]}
hand_selection={}
if variant:
    for side,key in [(1,'L'),(-1,'R')]:
        wr,down,*_=hand_frame(side,key,mh_reference)
        hand_selection[key]={i for g,f in mh_f if g=='body' for i,_ in f if side*mh_reference[i].x>3.7 and (mh_reference[i]-wr).dot(down)>-.14}

for key,(_,_,_,_,fit,fingers) in hands.items():
 for f,chain in enumerate(fingers,1):
  parent='Hand_'+key
  for j in range(3):
   name=f'Digit_{key}{f}_{j}'
   bones.append((name,parent,fit(chain[j]),fit(chain[j+1])))
   parent=name
print('483 eye joints',eye_center,'head mapping',head_origin,head_top)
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
 if close == 'start':
  faces.append(tuple(reversed(range(sides))))
 elif close:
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
def native_surface(name,source,uv,vs,predicate,convert,weight,material=skin,winding=True,selection=None):
    fs=[f for g,f in source if (g in ('body',) or source is not mh_f) and all((i in selection) if selection is not None else predicate(vs[i]) for i,_ in f)]
    # Remap positions independently of loop UVs: vertices are welded, islands are not.
    ids=sorted(set(i for f in fs for i,_ in f)); idx={j:i for i,j in enumerate(ids)}
    points=[convert(vs[i]) for i in ids]
    polys=[tuple(idx[i] for i,_ in f) for f in fs]
    per_face_uv=[tuple(uv[j] if j>=0 else (0.,0.) for _,j in f) for f in fs]
    if name.startswith('Arianna anatomical head'):
        # The cropped base has exactly one 50-vertex boundary, at its neck.
        # Extend that boundary on the same mesh/skinned topology, not with
        # an interpenetrating second tube that separates in side/rear shots.
        from collections import defaultdict
        edges=defaultdict(list)
        for face, tex in zip(polys,per_face_uv):
            for k,a in enumerate(face):
                b=face[(k+1)%len(face)]
                edges[tuple(sorted((a,b)))].append((a,b,tex[k],tex[(k+1)%len(face)]))
        boundary=[v[0] for v in edges.values() if len(v)==1]
        ring=sorted({i for a,b,_,_ in boundary for i in (a,b)})
        assert len(ring)==50 and max(points[i][1] for i in ring)<(1.56 if variant else 1.51), 'Unexpected anatomical cut boundary'
        old={i:i for i in ring}
        for t,factor in [(.46,.98),(1.,1.34)]:
            new={}
            for i in ring:
                x,y,z=points[i]
                new[i]=len(points)
                points.append((x*factor,y+(1.386-y)*t,z+.013*t))
            for a,b,u,v in boundary:
                polys.append((old[b],old[a],new[a],new[b]))
                per_face_uv.append(((v[0],v[1]-(.045 if t==1. else 0.)),
                    (u[0],u[1]-(.045 if t==1. else 0.)),(u[0],u[1]-.10*t),(v[0],v[1]-.10*t)))
            old=new
    ob=mesh(name,points,polys,material,weight)
    ob.data.validate(clean_customdata=False)
    lay=ob.data.uv_layers.new(name='Source UV')
    made={frozenset(f):dict(zip(f,uvs)) for f,uvs in zip(polys,per_face_uv)}
    for poly in ob.data.polygons:
        m=made[frozenset(poly.vertices)]
        for li in poly.loop_indices:
            lay.data[li].uv=m[ob.data.loops[li].vertex_index]
    return ob,ids
def headweight(p):
    a=smooth(max(0,min(1,(p[1]-1.411)/.104)))
    return {'Head':a,'Neck':1-a}
head,indices=native_surface('Arianna anatomical head • CC0 derivative',mh_f,mh_uv,mh_v,lambda p:p.y>5.76 and abs(p.x)<1.02,head_map,headweight,selection=head_selection if variant else None)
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
# Stable glTF base color; Godot is not required to read the optional vertex
# color overlay in order to get a natural skin tone on either renderer.
skin.diffuse_color=(.326,.157,.098,1)
skin.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.326,.157,.098,1)
skin.node_tree.nodes.get('Principled BSDF').inputs['Specular IOR Level'].default_value=.26
skin.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.65
# Solid-color hand skin shares the pore map but does not need the facial color field.
hand_skin=skin.copy();hand_skin.name='Skin • hands';hand_skin.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.334,.162,.100,1)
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
def make_color_map(name,n,shader,alpha=False):
 pixels=array('f')
 for v in range(n):
  for u in range(n):
   pixels.extend(shader((u+.5)/n,(v+.5)/n))
 tex=bpy.data.images.new(name,width=n,height=n,alpha=alpha)
 tex.pixels.foreach_set(pixels);tex.update();tex.pack()
 return tex
def paint(mat,image,alpha=False):
 tree=mat.node_tree
 tex=tree.nodes.new('ShaderNodeTexImage');tex.image=image
 p=tree.nodes.get('Principled BSDF')
 tree.links.new(tex.outputs['Color'],p.inputs['Base Color'])
 if alpha:tree.links.new(tex.outputs['Alpha'],p.inputs['Alpha'])
 return p

# The old UV sampled the CC0 atlas's unpainted blue patch at the visible opening.
# Use the native fitted eyeball, but paint the iris in an explicit anterior projector
# measured against the center of the rig's rest-pose lid opening.
def iris_map(u,v):
 x=(u-.5)*2; y=(v-.5)*2; r=hypot(x,y); theta=atan2(y,x)
 fiber=.5+.27*sin(theta*95+4*sin(r*13))+.12*sin(theta*141+r*23)+.11*sin(theta*49-r*19)
 if r<.130:return (.026,.019,.015,1)
 if r<.323:
  rim=smooth(max(0,min(1,(r-.260)/.063)))
  warm=exp(-((r-.211)/.065)**2)
  return (*tuple((a+b*fiber+c*warm)*(1-.49*rim) for a,b,c in ((.28,.22,.15),(.153,.165,.070),(.069,.105,.025))),1)
 vessel=exp(-(sin(theta*10+r*17)*34)**2)*max(0.,(r-.66))*.12
 fade=min(1,max(0,(r-.318)/.043))
 gray=(.86-.14*r,.79-.13*r-vessel,.71-.11*r-vessel)
 return (*(vlerp((.236,.17,.096),gray,fade)),1)
eye_tex=make_color_map('Arianna483 iris front',384,iris_map)
bsdf=paint(eye,eye_tex)
bsdf.inputs['Specular IOR Level'].default_value=.40
for s,key in [(1,'L'),(-1,'R')]:
 ob,_=native_surface('Fitted iris and sclera '+key,ofs,ouv,ev,lambda p:s*p.x>0,head_map,'Eye_'+key,eye)
 # +Z is the character's anterior. Preserve the rigid eye skeleton for animated gaze.
 for li,loop in enumerate(ob.data.loops):
  x,y,z=ob.data.vertices[loop.vertex_index].co
  if variant:
   ratio=scale/.1008
   eye_x,eye_y,eye_z=eye_center[key]
   ob.data.uv_layers.active.data[li].uv=(.5+(s*x-abs(eye_x)-.0005*ratio)/(.037*ratio),.5+(z-eye_y+.0006*ratio)/(.037*ratio))
  else: ob.data.uv_layers.active.data[li].uv=(.5+(s*x-.0293)/.037,.5+(z-1.5968)/.037)

# Sculpted cut follows the actual head instead of leaving an ellipsoid under oversized tubes.
# A closed contiguous silhouette stops the cards revealing scalp when viewed from top or rear.
from mathutils.bvhtree import BVHTree
head_index={k:i for i,k in enumerate(indices)}
bvh=BVHTree.FromPolygons([Vector(head_map(mh_v[k])) for k in indices],
 [tuple(head_index[i] for i,_ in f) for group,f in mh_f if group=='body' and all(i in head_index for i,_ in f)])
scalp_center=Vector((0,eye_center['L'][1]+.0036,eye_center['L'][2]-.0731)) if variant else Vector((0,1.601,-.032))
def clamp(x):return min(1,max(0,x))
def hairline(phi):
 rear=.5*(1-cos(phi))
 return .93+(.48 if variant_sex=='male' else .78)*rear+.21*max(0,sin(phi-.23))+.074*max(0,-sin(phi*2))
def scalp(phi,theta,lift):
 ray=Vector((sin(theta)*sin(phi),cos(theta),sin(theta)*cos(phi)))
 pos,normal,ix,dist=bvh.ray_cast(scalp_center,ray,.24)
 if pos is None:pos=scalp_center+ray*.085
 # Dampen thin anatomical features at the pattern-edge and align the swept contour.
 return pos+ray*lift
def scalp_shader(u,v):
 grain=.021*sin(u*2*pi*140+4*v)+.012*sin(u*2*pi*87-v*4)+.008*sin(u*2*pi*223)
 taper=.89+.12*sin(v*pi*.9)
 return (.071*taper+grain,.036*taper+grain*.59,.021*taper+grain*.32,1)
def card_shader(u,v):
 density=0.; tint=.0
 sweep=(u+.12*sin(v*pi*.5))*38
 for w in (sweep,sweep+.327):
  r=w-floor(w)
  strand=exp(-((r-.5)/.15)**2)
  density=max(density,strand)
  tint=max(tint,strand*(.64+.22*sin(floor(w)*47)))
 edge=smooth(clamp(min(u,1-u)*9))*smooth(clamp((1-v)*12))
 a=edge*min(1,.34+density*.8)
 return (.081+tint*.045,.040+tint*.022,.021+tint*.013,a)
paint(hair,make_color_map('Arianna483 scalp grain',512,scalp_shader))
paint(hairmid,make_color_map('Arianna483 swept strands',512,card_shader,True))
around('Scalp conforming sweep', [i/32 for i in range(33)],72,
 lambda t,a: tuple(scalp(a+.14*(1-t),.018+(hairline(a)-.018)*t,
                         .003+.012*(1-smooth(t))+.009*max(0,sin(a))*sin(pi*t))),hair,'Head','start')
for layer in range(2):
 for strand in range(32):
  phi=2*pi*(strand+layer*.51)/32
  start=.22+.13*sin(phi*3+layer)
  finish=hairline(phi)-.055+.08*layer
  verts=[];uv=[]
  steps=24;cols=5
  for at in range(steps):
   t=at/(steps-1)
   wave=phi+.37*(1-t)+.13*sin(t*pi)
   theta=start+(finish-start)*t
   for ix in range(cols):
    u=ix/(cols-1)
    taper=.32+.68*max(0,sin(pi*t))**.27
    slice_phi=wave+(.215+layer*.018)*(u-.5)*taper
    lift=.005+(.012+layer*.002)*(1-smooth(t))+.009*max(0,sin(slice_phi))*sin(pi*t)
    lift+=.003*sin(pi*u)*sin(pi*t)
    vtx=scalp(slice_phi,theta+.018*sin(pi*u)*sin(pi*t),lift)
    verts.append(tuple(vtx));uv.append((u,t))
  faces=[(y*cols+x,y*cols+x+1,(y+1)*cols+x+1,(y+1)*cols+x) for y in range(steps-1) for x in range(cols-1)]
  mesh(f'Swept alpha hair card {layer}-{strand:02d}',verts,faces,hairmid,'Head',uv)
# Source-derived alternative hair styles: fully textured continuous sculpted
# volume, with actual strand cards following the anatomical scalp. Export as
# independent head-rigid modules, not six duplicated clothed characters.
if hair_style==1:
 # Shoulder-length back curtain. Front facial opening remains untouched.
 def long_point(phi,t):
  start=scalp(phi,1.07+.10*max(0,-cos(phi)),.007)
  radius=.084+.012*sin(phi*3)
  yy=1.405+.080*max(0,cos(phi))+.014*sin(phi*5)
  end=Vector((radius*sin(phi),yy,scalp_center.z+radius*cos(phi)))
  bend=Vector((.012*sin(phi),-.028,.014*cos(phi)))*sin(t*pi)
  return start.lerp(end,smooth(t))+bend
 columns=54;rows=16
 vs=[];uv=[];fs=[]
 for j in range(rows):
  t=j/(rows-1)
  for k in range(columns):
   u=k/(columns-1);phi=.86+(2*pi-1.72)*u
   p=long_point(phi,t)
   vs.append(tuple(p));uv.append((u,t))
 for j in range(rows-1):
  for k in range(columns-1):
   a=j*columns+k;fs.append((a,a+1,a+columns+1,a+columns))
 mesh("Long sculpted hair curtain",vs,fs,hair,"Head",uv)
 for layer in range(2):
  for i in range(34):
   phi=.90+(2*pi-1.8)*(i+.37*layer)/34
   vv=[];uu=[];ff=[]
   for j in range(18):
    t=j/17
    for k in range(4):
     u=k/3
     a=phi+(u-.5)*(.18+.045*layer)*max(.32,sin(pi*t)**.3)
     p=long_point(a+.07*sin(pi*t),t)
     p+=Vector((sin(a),0,cos(a)))*(.004+layer*.003+.003*sin(pi*u)*sin(pi*t))
     vv.append(tuple(p));uu.append((u,t))
   for j in range(17):
    for k in range(3):
     a=j*4+k;ff.append((a,a+1,a+5,a+4))
   mesh("Long layered strand %d-%d"%(layer,i),vv,ff,hairmid,"Head",uu)
elif hair_style==2:
 # A small tied occipital volume with shallow directional grooves and
 # overlapping alpha strands. Its anchor is measured on the original scalp.
 anchor=scalp(pi,1.09,.011)
 bun=anchor+Vector((0,.014,-.030))
 def knot(theta,phi,offset=0.):
  groove=1+.055*sin(phi*9+2.6*theta)+.025*sin(theta*17+phi*7)
  return tuple(bun+Vector(((.049+offset)*sin(theta)*sin(phi)*groove,
                           (.043+offset)*cos(theta)*groove,
                           (.043+offset)*sin(theta)*cos(phi)*groove)))
 around("Sculpted tied hair volume",[pi*(i+.001)/(26+.002) for i in range(27)],48,knot,hair,"Head")
 for k in range(24):
  phi=2*pi*k/24
  vv=[];uu=[];ff=[]
  for j in range(16):
   t=j/15
   for i in range(4):
    u=i/3
    a=phi+(.24*(u-.5))*max(.25,sin(pi*t)**.4)+.5*t
    vv.append(knot(.12+2.89*t,a,.002));uu.append((u,t))
  for j in range(15):
   for i in range(3):
    a=j*4+i;ff.append((a,a+1,a+5,a+4))
  mesh("Tied directional strand "+str(k),vv,ff,hairmid,"Head",uu)
def face_depth(x,y):
 p,n,ix,dist=bvh.ray_cast(Vector((x,y,.3)),Vector((0,0,-1)),.52)
 return p.z if p is not None else .057
for side,key in [(1,'L'),(-1,'R')]:
 x,y,z=eye_center[key]
 for i in range(28):
  t=i/27
  xx=side*(.014+.035*t)
  yy=1.612+.006*sin(pi*t)+.002*t
  if variant:
   ratio=scale/.1008
   xx=side*(abs(eye_center[key][0])+(abs(xx)-.0288)*ratio)
   yy=eye_center[key][1]+(yy-1.5974)*ratio
  zz=face_depth(xx,yy)+.00045
  endx=xx+side*.0038;endy=yy+.0018*(1-.28*t)
  endz=face_depth(endx,endy)+.00055
  tube('Skin fitted eyebrow filament '+key+str(i),[(xx,yy,zz),((endx+xx)*.5,(endy+yy)*.5,face_depth((endx+xx)*.5,(endy+yy)*.5)+.00064),(endx,endy,endz)],[.00032,.00036,.00008],brow,'Head',5)
lash=alb('Eye • lashes',(.055,.031,.022),.64)
lashverts=[]; lashfaces=[]
for side,key in [(1,'L'),(-1,'R')]:
 for i in range(12):
  t=.1+.82*i/11
  xx=side*(.018+.024*t)
  yy=1.5960+.0062*sin(pi*t)
  if variant:
   ratio=scale/.1008
   xx=side*(abs(eye_center[key][0])+(abs(xx)-.0288)*ratio)
   yy=eye_center[key][1]+(yy-1.5974)*ratio
  zz=face_depth(xx,yy+.0014)+.0008
  st=len(lashverts)
  lashverts.extend([(xx-.00023,yy,zz),(xx+.00023,yy,zz),
    (xx+side*.0009,yy+.0015,zz+.0013),(xx+side*.0019,yy+.0034,zz+.0018)])
  lashfaces.extend([(st,st+1,st+2),(st,st+2,st+3)])
lashes=mesh('Upper lash clumps',lashverts,lashfaces,lash,'Head',[(.10,.10),(.48,.10),(.45,.50),(.33,.88)]*(len(lashverts)//4))
lashes.shape_key_add(name='Basis')
lash_blink=lashes.shape_key_add(name='LashBlink')
for v in lash_blink.data:
 v.co.z-=.0044
 v.co.y-=.0006
# Tonal breakup is baked into an explicit sRGB front facial map. Preserve the
# existing native normal map on its calibrated native UV rather than repacking it.
# Use a second UV set for the color projection, made active only for its texture.
def facial_color(u,v):
 x=(u-.5)*.167;y=1.48+v*.23
 pink=.041*G(abs(x),.049,.023)*G(y,1.577,.024)
 shadow=.028*G(abs(x),.03,.023)*G(y,1.600,.013)
 noise=.005*sin(u*168+v*128)*sin(v*311-u*234)
 vtx=(.326+pink-shadow+noise,.157-.12*pink-.56*shadow+.44*noise,.098+.15*pink-.35*shadow+.2*noise)
 def srgb(a):return 12.92*a if a<=.0031308 else 1.055*(a**(1/2.4))-.055
 return (*(srgb(a) for a in vtx),1)
# This color map is used only by the head; neck and hands keep original consistent palettes.
headskin=skin.copy();headskin.name='Skin • calibrated facial tones'
head.data.materials[0]=headskin
coluv=head.data.uv_layers.new(name='FaceColor')
for li,l in enumerate(head.data.loops):
 px,py,pz=head.data.vertices[l.vertex_index].co
 coluv.data[li].uv=(clamp(.5+px/.167),clamp((pz-1.48)/.23))
head.data.uv_layers.active_index=0
col_node=headskin.node_tree.nodes.new('ShaderNodeTexImage')
col_node.image=make_color_map('Arianna483 facial tones',384,facial_color)
col_uv=headskin.node_tree.nodes.new('ShaderNodeUVMap');col_uv.uv_map='FaceColor'
headskin.node_tree.links.new(col_uv.outputs['UV'],col_node.inputs['Vector'])
headskin.node_tree.links.new(col_node.outputs['Color'],headskin.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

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
 wrist,down,width,palm,fit,fingers=hands[tag]
 segment_bones=[]
 for digit,fp in enumerate(fingers,1):
  points=[Vector(fit(p)) for p in fp]
  for bone_idx in range(3):
   p0,p1=points[bone_idx:bone_idx+2]
   segment_bones.append((f'Digit_{tag}{digit}_{bone_idx}',digit,bone_idx,p0,p1,p1-p0))
 def hand_skinning(p):
  q=Vector(p)
  scores=[]
  for bone,digit,bone_idx,p0,p1,vec in segment_bones:
   z=(q-p0).dot(vec)/vec.length_squared
   score=(q-p0-vec*min(1,max(0,z))).length_squared
   scores.append((score,bone,digit,bone_idx,z))
  best=min(scores)
  other=[x for x in scores if x[2]==best[2] and abs(x[3]-best[3])==1]
  g=min(other) if other else best
  w2=.44*exp(-abs(g[0]-best[0])/.000044) if other else 0.
  w0=.8*clamp(-best[4]*1.3+.24) if best[3]==0 else 0.
  return {best[1]:1-w2-w0,g[1]:w2,hand:w0} if other else {best[1]:1-w0,hand:w0}
 native_surface('Anatomical palm and articulated fingers '+tag,mh_f,mh_uv,mh_v,
  lambda p:s*p.x>3.7 and (p-wrist).dot(down)>-.14,fit,hand_skinning,hand_skin,selection=hand_selection.get(tag) if variant else None)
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
if variant:
 for ob in objlist:
  names={g.name for g in ob.vertex_groups}
  if any(n.startswith(('Head','Eye_','Digit_','Neck')) for n in names) or ob.name.startswith('Anatomical palm'):continue
  for vertex in ob.data.vertices:
   x,y,z=vertex.co
   vertex.co=co(body_map((x,z,-y)))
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
if hair_style:
 for ob in list(objlist):
  if ob.data.materials[0] not in (hair,hairmid):
   objlist.remove(ob);bpy.data.objects.remove(ob,do_unlink=True)
bpy.ops.object.select_all(action='SELECT')
dst.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(export_morph=True, export_try_sparse_sk=False, export_try_omit_sparse_sk=False, export_vertex_color='ACTIVE', filepath=str(dst/'arianna_483.glb'),export_format='GLB',export_skins=True,export_animations=False)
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
bpy.ops.export_scene.gltf(export_morph=True, export_try_sparse_sk=False, export_try_omit_sparse_sk=False, export_vertex_color='ACTIVE', filepath=str(dst/'arianna_483_lod.glb'),export_format='GLB',export_skins=True,export_animations=False)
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
 for material in doc['materials']:
  if 'alpha clip swept' in material.get('name',''):
   material['alphaMode']='MASK';material['alphaCutoff']=.46
 old_views=doc['bufferViews']
 removed=set()
 for info in doc['images']:
  idx=info.pop('bufferView')
  view=old_views[idx]
  label=info['name'].lower()
  name='normal_weave.png' if 'weave' in label else 'iris_front.png' if 'iris front' in label else 'scalp_grain.png' if 'scalp grain' in label else 'hair_strands.png' if 'swept strands' in label else 'facial_tones.png' if 'facial tones' in label else 'normal_skin.png'
  start=view.get('byteOffset',0)
  payload=binary[start:start+view['byteLength']]
  shared=(project/'src/benchmark/character482_assets'/name if name.startswith('normal_') else project/'src/benchmark/character483_assets'/name) if variant else (dst.parent/'character482_assets'/name if name.startswith('normal_') else dst/name)
  if variant and shared.is_file() and shared.read_bytes()!=payload:shared=dst/name
  if variant and not shared.is_file():shared=dst/name
  if name in written_textures and shared.read_bytes()!=payload: raise ValueError('Inconsistent original texture between variants '+name)
  if variant and shared.is_file() and shared.read_bytes()==payload and shared.parent!=dst:
   name=Path(os.path.relpath(shared,dst)).as_posix()
  elif (not variant) and name.startswith('normal_') and shared.read_bytes()==payload:
   name='../character482_assets/'+name
  else:
   (dst/name).write_bytes(payload)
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
for export in ('arianna_483.glb','arianna_483_lod.glb'):share_normal_maps(dst/export)
