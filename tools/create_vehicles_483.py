"""CityChronicle original coachworks; Blender 4.3+ authoring/GLB exporter.
Run: blender -b -t 2 --python tools/create_vehicles_483.py
Z forward, Y up in design coordinates. Meshes share station points, not stacked primitives.
"""
from collections import defaultdict
from math import pi, sin, cos, sqrt
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / 'src/benchmark/vehicle483_assets'
OUT.mkdir(parents=True, exist_ok=True)

def ramp(rows, x):
    for (a,u),(b,v) in zip(rows, rows[1:]):
        if x<=b+1e-8:
            t=max(0,min(1,(x-a)/(b-a)))
            return u+(v-u)*t
    return rows[-1][1]

def stations(knots, step):
    out=[]
    for lo,hi in zip(knots,knots[1:]):
        n=max(1,int((hi-lo)/step+0.5))
        out.extend(lo+(hi-lo)*i/n for i in range(n))
    return out+[knots[-1]]

def bf(p):
    return (p[0],-p[2],p[1])

def color(hex):
    def srgb(s):
        return s/12.92 if s<=0.04045 else ((s+0.055)/1.055)**2.4
    return tuple(srgb(int(hex[i:i+2],16)/255) for i in (0,2,4))

def mat(name,h,r=.57,m=0,alpha=1,coat=0,emit=0):
    p=bpy.data.materials.new(name);p.use_nodes=True
    n=p.node_tree.nodes.get('Principled BSDF')
    n.inputs['Base Color'].default_value=(*color(h),1)
    n.inputs['Roughness'].default_value=r
    n.inputs['Metallic'].default_value=m
    n.inputs['Alpha'].default_value=alpha
    n.inputs['Coat Weight'].default_value=coat
    n.inputs['Coat Roughness'].default_value=.29
    if emit:
        n.inputs['Emission Color'].default_value=(*color(h),1)
        n.inputs['Emission Strength'].default_value=emit
    if alpha<1:p.use_backface_culling=False
    else:p.use_backface_culling=True
    return p

class Mesh:
    def __init__(self,name,origin=(0,0,0)):
        self.name,self.origin=name,origin
        self.v,self.f,self.fm,self.indices,self.materials=[],[],[],{},[]
    def vtx(self,p):
        key=tuple(round(x,6) for x in p)
        if key not in self.indices:
            self.indices[key]=len(self.v)
            self.v.append(bf(tuple(x-y for x,y in zip(p,self.origin))))
        return self.indices[key]
    def face(self, p, material, toward):
        no=(Vector(p[1])-Vector(p[0])).cross(Vector(p[2])-Vector(p[0]))
        ids=list(dict.fromkeys(self.vtx(v) for v in p))
        if len(ids)<3 or no.length_squared<1e-17:return
        if no.dot(Vector(toward))<0:ids.reverse()
        if material not in self.materials:self.materials.append(material)
        self.f.append(ids);self.fm.append(self.materials.index(material))
    def patch(self,a,b,fn,material,toward):
        p=[[fn(x,y) for y in b] for x in a]
        for i in range(len(a)-1):
            for j in range(len(b)-1):
                self.face((p[i][j],p[i+1][j],p[i+1][j+1],p[i][j+1]),material,toward)
    def finish(self, thickness=0):
        me=bpy.data.meshes.new(self.name)
        me.from_pydata(self.v,[],self.f)
        ob=bpy.data.objects.new(self.name,me);bpy.context.collection.objects.link(ob)
        ob.location=bf(self.origin)
        for m in self.materials:me.materials.append(m)
        uv=me.uv_layers.new(name='Surface metre UV')
        for p,mi in zip(me.polygons,self.fm):
            p.material_index=mi;p.use_smooth=True
            # Stable metre planar projection chosen by dominant face normal.
            k=max(range(3),key=lambda i:abs(p.normal[i]))
            ij=[i for i in range(3) if i!=k]
            for i in p.loop_indices:
                co=me.vertices[me.loops[i].vertex_index].co
                uv.data[i].uv=(co[ij[0]]*.6,co[ij[1]]*.6)
        if thickness:
            s=ob.modifiers.new('Pressed steel return','SOLIDIFY')
            s.thickness=thickness;s.offset=-1;s.use_rim=True
        return ob

Y=[0,.15,.33,.57,.82,1]
Q=[-1,-.90,-.77,-.57,-.35,-.14,0,.14,.35,.57,.77,.90,1]
W=[0,.16,.33,.55,.76,1]
def arch(z,centers,base,cy,r):
    # Raised lower mesh boundary follows both complete wheel openings. The
    # equation intersections are explicitly listed as sampling stations.
    value=base
    for c in centers:
        dz=abs(z-c)
        if dz<r:value=max(value,cy+sqrt(max(0,r*r-dz*dz)))
    return value

def well_knots(centers,base,cy,r):
    assert base>cy
    d=sqrt(r*r-(base-cy)**2)
    return sorted([c+x for c in centers for x in [-d,-.78*d,-.39*d,0,.39*d,.78*d,d]])

def clear_scene():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)

def save(name):
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_materials='EXPORT',export_animations=False,export_apply=True,export_yup=True)

def taxi():
    clear_scene()
    paint=mat('Taxi yellow | pigmented non-metallic clearcoat','BB9B31',.47,.012,coat=.29)
    rubber=mat('Door gaskets | charcoal EPDM','27292C',.82)
    grille=mat('Grille satin | textured polyamide','30373A',.58,.12)
    liner=mat('Wheel liner | moulded thermoplastic','282C2E',.79)
    chrome=mat('Satin nickel trim','A0AEB4',.36,.72)
    glass=mat('Neutral UV laminate','8CA2B1',.18,0,.18)
    lampfront=mat('Headlamp optics','DBE9EE',.26,.29,emit=.14)
    lamprear=mat('Tail optics red','BA2631',.35,.08,emit=.10)
    rocker=.395; cy=.345;r=.388
    axles=[-1.49,1.455]; zlo,zhi=-2.38,2.36
    doors=[(-1.065,-.115),(-.096,1.014)]
    knots=sorted(set([zlo,-2.30,-2.18,-2.0,-1.69,-1.57,-1.20,-1.065,-.115,-.096,1.014,1.06,1.20,1.69,2.0,2.18,2.29,zhi]+well_knots(axles,rocker,cy,r)))
    zbase=stations(knots,.048)
    belt=[(zlo,.730),(-2.27,.795),(-1.95,.865),(-1.58,.91),(-.70,.915),(.09,.932),(1.04,.956),(1.63,.919),(2.12,.829),(zhi,.730)]
    width=[(zlo,.64),(-2.28,.836),(-2.11,.898),(-1.75,.931),(-1.37,.948),(-.6,.928),(.21,.926),(1.43,.953),(1.73,.937),(2.08,.887),(2.24,.824),(zhi,.662)]
    def low(z, v,s):
        lo=arch(z,axles,rocker,cy,r)
        y=lo+(ramp(belt,z)-lo)*v
        x=ramp(width,z)*( .935+.060*sin(pi*v*.78)+.017*sin(pi*v*2))
        return (x*s,y,z)
    zs=[-1.58,-1.17,-1.065,-.115,-.096,.48,1.014,1.06]
    roof_z=[(zs[i],z) for i,z in enumerate([-.882,-.823,-.771,-.186,-.168,.216,.467,.529])]
    def cabin(z,t,s):
        x0,y0,z0=low(z,1,s)
        zend=ramp(roof_z,z)
        xend=s*(.625+.047*sin(pi*(zend+.882)/1.411))
        yend=1.392+.013*sin(pi*(zend+.882)/1.411)
        return (x0+(xend-x0)*(t-.075*sin(pi*t)),
                y0+(yend-y0)*t,z0+(zend-z0)*t)
    body=Mesh('TaxiShell')
    inboard=.698
    for si,s in enumerate([-1,1]):
        side=(s,0,0)
        for a,b in zip(zbase,zbase[1:]):
            z=(a+b)/2
            v_start=.16
            door=next((d for d in doors if d[0]<z<d[1]),None)
            body.patch([a,b],Y if not door else [0,v_start],lambda q,v: low(q,v,s),paint,side)
            edge=lambda q,t: ((1-t)*low(q,0,s)[0]+t*s*inboard,low(q,0,s)[1]-.012*t,q)
            body.patch([a,b],[0,.48,1],edge,liner,(0,-1,0))
            # Continuous inboard wheel liner closes the arch towards floor.
            body.patch([a,b],[0,.5,1],lambda q,v:(s*inboard,.344+(edge(q,1)[1]-.344)*v,q),liner,side)
        for a,b in [(-1.58,-1.065),(-.115,-.096),(1.014,1.06)]:
            body.patch(stations([a,b],.045),[0,.16,.33,.55,.76,.953],lambda z,t:cabin(z,t,s),paint,side)
        # Roof rail uses the exact upper aperture edge and a narrow painted band.
        body.patch(stations(zs,.052),[.953,.978,1],lambda z,t:cabin(z,t,s),paint,side)
    # Cross-car crown, joined to both side skins using their exact outer edges.
    for a,b in [(zlo,zs[0]),(zs[-1],zhi)]:
        stations_ab=sorted(set([a,b]+[z for z in zbase if a<z<b]))
        body.patch(stations_ab,Q,lambda z,q:(low(z,1,1)[0]*q,low(z,1,1)[1]+(.035 if z>0 else .027)*(1-q*q),z),paint,(0,1,0))
    body.patch(stations(zs,.052),Q,lambda z,q:(cabin(z,1,1)[0]*q,cabin(z,1,1)[1]+.083*(1-q*q),cabin(z,1,1)[2]),paint,(0,1,0))
    body.patch(zbase,[-1,-.5,0,.5,1],lambda z,q:(inboard*q,.344,z),liner,(0,-1,0))
    front_y=[0,.13,.22,.36,.53,.72,.84,1]
    for z,sgn in [(zlo,-1),(zhi,1)]:
        end=lambda q,v:(low(z,v,1)[0]*q,low(z,v,1)[1]+v**8*.026*(1-q*q),z+sgn*.015*sin(pi*v)*(1-q*q))
        qs=stations([-1,-.97,-.865,-.54,-.43,0,.43,.54,.865,.97,1],.07)
        for a,b in zip(qs,qs[1:]):
            for c,d in zip(front_y,front_y[1:]):
                mid=(a+b)*.5;v=(c+d)*.5
                material=paint
                if sgn>0 and abs(mid)<.54 and .22<=v<=.53:material=grille
                if .54<=abs(mid)<=.97 and .72<=v<=.84:material=lampfront if sgn>0 else lamprear
                body.face([end(a,c),end(b,c),end(b,d),end(a,d)],material,(0,0,sgn))
    body.finish(.018)
    lining=Mesh('TaxiHeadliner')
    headcloth=mat('Cabin headliner fabric','999793',.93)
    lining.patch(stations(zs,.052),Q,
        lambda z,q:(cabin(z,1,1)[0]*q*.979,cabin(z,1,1)[1]+.081*(1-q*q)-.036,cabin(z,1,1)[2]),headcloth,(0,-1,0))
    lining.finish()
    wind=Mesh('TaxiGlazing')
    for z,sign in [(zs[0],-1),(zs[-1],1)]:
        def pt(q,t):
            x,y,z0=cabin(z,t,1)
            return (x*q,y+((.035 if sign>0 else .027)*(1-t)+.083*t)*(1-q*q),z0+sign*.046*sin(pi*t)*(1-q*q))
        wind.patch(Q,W,pt,glass,(0,.6,sign))
    wind.finish()
    for s,sidecode in [(-1,'L'),(1,'R')]:
        for i,(lo,hi) in enumerate(doors):
            suffix=sidecode+str(i)
            pivot=(low(hi,.48,s)[0],.62,hi)
            mesh=Mesh('Door'+suffix,pivot)
            # Door panel and regular panel use the same y/z contour. Only an
            # automotive-sized painted seam separates the pressed skin parts.
            d0=lo+.008;d1=hi-.008
            rows=stations([d0,d1],.048)
            side=(s,0,0)
            mesh.patch(rows,[.179,.27,.4,.58,.79,.94,1.0],lambda z,v:low(z,v,s),paint,side)
            mesh.patch(rows,[0,.043,.067],lambda z,t:cabin(z,t,s),rubber,side)
            window=Mesh('Window'+suffix,pivot)
            window.patch(stations([d0+.033,d1-.033],.048),[.067,.27,.50,.72,.953],lambda z,t:cabin(z,t,s),glass,side)
            mesh.patch([d0,d0+.033],[.067,.27,.50,.72,.953],lambda z,t:cabin(z,t,s),rubber,side)
            mesh.patch([d1-.033,d1],[.067,.27,.50,.72,.953],lambda z,t:cabin(z,t,s),rubber,side)
            parent=mesh.finish(.019)
            child=window.finish()
            child.parent=parent;child.location=(0,0,0)
    save('taxi_483')

def bus():
    clear_scene()
    p=mat('Transit sea green | fleet finish','407B77',.42,.09,coat=.26)
    pearl=mat('Warm light transit cap','B5C6BF',.54,.05,coat=.21)
    dark=mat('Transit graphite lower valance','2B3235',.67)
    liner=mat('Wheelhouse EPDM','282C2E',.87)
    glass=mat('Low tint transit glazing','93B0B7',.19,0,.23)
    front=mat('Integrated bus headlamp','D8E9EF',.26,.15,emit=.18)
    tail=mat('Integrated bus brake optic','AC3340',.31,.13,emit=.17)
    axles=[-3.56,3.5]; base=.54; cy=.49; r=.55
    L,H=-5.90,5.96
    entry=[(-1.48,.19),(3.49,4.94)]
    all_z=[L,-5.78,-5.50,-4.27,-2.84,-1.48,.19,1.91,3.49,4.94,5.48,5.80,H]
    zbase=stations(sorted(set(all_z+well_knots(axles,base,cy,r))),.12)
    def body(z,q,s):
        belt=1.4+.007*sin(z*.8)
        lo=arch(z,axles,base,cy,r)
        yw=lo+(belt-lo)*q
        width=ramp([(L,1.045),(-5.7,1.237),(-5.43,1.269),(5.35,1.269),(5.63,1.233),(H,1.032)],z)
        return (s*width*(.956+.044*sin(pi*q*.58)),yw,z)
    def top(z,t,s):
        #   x0 is an unsigned section half-width. Mirroring only once keeps
        #   the complete port-side wall on the port side of the centre plane.
        x0,y0,_=body(z,1,1)
        w=ramp([(L,1.01),(-5.65,1.169),(-5.35,1.246),(5.34,1.246),(5.67,1.169),(H,1.02)],z)
        y=y0+(2.86-y0)*t
        return (s*(x0+(w-x0)*t+.026*sin(pi*t)),y,z)
    shell=Mesh('CoachContinuousShell')
    glazing=Mesh('CoachGlazing')
    for s in [-1,1]:
        toward=(s,0,0)
        for a,b in zip(zbase,zbase[1:]):
            z=(a+b)*.5
            door=s==1 and any(l<z<h for l,h in entry)
            if not door:
                shell.patch([a,b],[.147,.37,.63,1],lambda u,v:body(u,v,s),p,toward)
            shell.patch([a,b],[0,.147],lambda u,v:body(u,v,s),dark,toward)
            shell.patch([a,b],[0,1],lambda u,v:(body(u,0,s)[0]*(1-v)+1.007*s*v,body(u,0,s)[1],u),liner,(0,-1,0))
            if not door:
                col=any(abs(z-v)<.072 for v in [-5.38,-4.27,-2.84,-1.48,.19,1.91,3.49,4.94,5.46])
                (shell if col else glazing).patch([a,b],[0,.09,.42,.75,.903],lambda u,t:top(u,t,s),p if col else glass,toward)
            shell.patch([a,b],[.903,.96,1],lambda u,t:top(u,t,s),pearl,toward)
    shell.patch(zbase,Q,lambda z,q:(top(z,1,1)[0]*q,2.86+.269*(1-q*q),z),pearl,(0,1,0))
    for z,sign in [(L,-1),(H,1)]:
        functions=[(lambda q,v:(body(z,v,1)[0]*q,body(z,v,1)[1],z+sign*.10*(1-q*q)),[0,.13,.40,.60,.74,1],False),
                   (lambda q,v:(top(z,v,1)[0]*q,top(z,v,1)[1],z+sign*.10*(1-q*q)*(1-v)),[0,.08,.23,.56,.75,.9,1],True)]
        qs=[-1,-.91,-.73,-.52,0,.52,.73,.91,1]
        for fn,ys,upper in functions:
            for qa,qb in zip(qs,qs[1:]):
                for a,b in zip(ys,ys[1:]):
                    q=(qa+qb)*.5;v=(a+b)*.5
                    if upper:
                        ma=glass if abs(q)<.91 and .08<v<.90 else pearl if v>.9 else p
                    else:
                        ma=(front if sign>0 else tail) if .52<abs(q)<.91 and .40<v<.60 else dark if v<.40 else p
                    (glazing if ma==glass else shell).face([fn(qa,a),fn(qb,a),fn(qb,b),fn(qa,b)],ma,(0,0,sign))
        shell.patch(Q,[0,.5,1],lambda q,t:(top(z,1,1)[0]*q,2.86+.269*t*(1-q*q),z),pearl,(0,0,sign))
    shell.finish(.015)
    glazing.finish()
    for n,(lo,hi) in enumerate(entry):
        mid=(lo+hi)/2
        for k,(a,b) in enumerate([(lo+.022,mid-.014),(mid+.014,hi-.022)]):
            hinge=(1.267,0,(a+b)*.5)
            d=Mesh('CoachDoor%d%d'%(n,k),hinge)
            w=Mesh('CoachDoorGlazing%d%d'%(n,k),hinge)
            zs=stations([a,a+.055,b-.055,b],.10)
            d.patch(zs,[.147,.39,.63,1],lambda z,q:body(z,q,1),p,(1,0,0))
            for x,y in zip(zs,zs[1:]):
                m=dark if x<a+.055-1e-5 or y>b-.055+1e-5 else glass
                (w if m==glass else d).patch([x,y],[0,.09,.46,.74,.903],lambda z,v:top(z,v,1),m,(1,0,0))
            parent=d.finish(.018)
            child=w.finish()
            child.parent=parent;child.location=(0,0,0)
    save('bus_483')

taxi()
bus()
