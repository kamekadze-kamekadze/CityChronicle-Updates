"""Generate bounded, mesh-only main-world derivatives of the original lab assets.
Run: blender -b -t 2 --python tools/city_assets_049.py
All source geometry and procedural utilities are project-owned (ASSET_LICENSES.md).
"""
import bpy,bmesh,importlib.util,json,math
from pathlib import Path
HERE=Path(__file__).resolve().parent
OUT=HERE.parent/"src/assets/city_049"; OUT.mkdir(exist_ok=True)
spec=importlib.util.spec_from_file_location("cc_lab",HERE/"make_benchmark_architecture_483.py")
lab=importlib.util.module_from_spec(spec); spec.loader.exec_module(lab)
lab.m.OUT=OUT
stats={}
def tree():
    # Source lab's branching and leaf profile, with a city-scale leaf budget.
    lab.m.lathe("bark",0,.0,0,[(0,.14),(.66,.116),(1.75,.085),(2.43,.048),(3.15,.018)],8)
    import random
    rng=random.Random(49)
    for b in range(6):
        az=b*2.399; yy=1.4+.17*b
        dx,dz=math.cos(az),math.sin(az)
        p=(.65*dx,yy+.55,.65*dz);end=(1.18*dx,yy+1.02,1.18*dz)
        lab.tube("bark",(0,yy,0),p,.034,5);lab.tube("bark",p,end,.022,5)
        for j in range(4):
            a=az+(j%2-.5)*1.8;u=.35+.18*j
            st=tuple(p[k]+(end[k]-p[k])*u for k in range(3))
            tip=(st[0]+math.cos(a)*.38,st[1]+.30,st[2]+math.sin(a)*.38)
            lab.tube("bark",st,tip,.008,4)
            for k in range(5):
                t=.35+k*.12; pt=tuple(st[v]+(tip[v]-st[v])*t for v in range(3))
                lab.foliage(*pt,.51+.12*rng.random(),.20+.045*rng.random(),a+k*2.399,rng.uniform(-.5,.6),("foliage_fresh","foliage_olive","foliage_dark")[(b+j+k)%3],"TreeLeaves")
def sofa():
    # Same visual anchors as the existing three-seat sofa; not the larger lab chaise.
    lab.box("oak_dark",0,.28,0,3.16,.41,1.30,.10)
    for x in (-.91,0,.91):
        lab.soft("boucle",x,.67,.09,.89,.25,1.05,.38)
        lab.soft("boucle",x,.99,-.52,.9,.96,.30,.46)
    for s in (-1,1):
        lab.soft("boucle",s*1.48,.70,0,.30,.68,1.36,.40)
        lab.soft("olivecloth",s*1.08,.99,-.14,.50,.49,.26,.65,s*.10)
def bed():
    lab.box("oak_dark",0,.33,0,2.91,.46,2.68,.075)
    lab.soft("boucle",0,.72,0,2.84,.40,2.63,.43)
    lab.soft("olivecloth",0,.81,-1.28,2.96,1.54,.17,.42)
    for x in (-.68,.68): lab.soft("satin",x,.87,-.82,1.23,.29,.71,.65)
    lab.draped_cloth("sateen",0,.40,2.96,1.75,.982,2.84,1.30,.15,"BedDuvet")
def bench():
    lab.m.seat(0,0,0,0,"oak",True)
def espresso():
    # Original lab's rounded commercial espresso workstation, isolated from the
    # café shell. Counter geometry and attachment remain in the main world.
    lab.plate([(-.58,-.29),(.54,-.29),(.58,-.22),(.58,.12),(.52,.22),(-.53,.22),(-.58,.16)],.18,.58,"steel",0,0,bevel=.053)
    lab.plate(lab.round_rect(1.15,.66,.13,8),0,.07,"graphite",0,.094,bevel=.024)
    lab.plate(lab.round_rect(1.02,.33,.095,7),.075,.103,"steel",0,.239,bevel=.009)
    lab.box("graphite",0,.44,.224,1.04,.166,.041,.028)
    for x in (-.32,0,.32):
        lab.m.lathe("steel",x,.25,.206,[(0,.077),(.026,.083),(.088,.073)],12)
        lab.tube("graphite",(x,.265,.33),(x-.055,.265,.47),.021,8)
        for j in range(3): lab.box("warm" if j==1 else "graphite",x-.057+j*.057,.44,.253,.036,.027,.012,.011)
    for x in (-.425,.49):lab.tube("steel",(x,.402,.27),(x,.18,.33),.014,7)
def generate(name,cb):
    stats[name]=lab.m.export(name,cb)
for name,cb in (("tree",tree),("sofa",sofa),("bed",bed),("bench",bench),("espresso",espresso)):
    generate(name,cb)
# Standalone house: crop the original imported upper shell above the playable
# ground-floor door/cutaway. Remove landscaping and sub-meshes below crop.
def clean():
    bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
clean()
bpy.ops.import_scene.gltf(filepath=str(HERE.parent/"src/benchmark/architecture483_assets/house.glb"))
for o in list(bpy.context.scene.objects):
    if o.type!="MESH": continue
    # glTF Y up is Blender Z up. Work in world space.
    bpy.context.view_layer.objects.active=o
    o.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True);o.select_set(False)
    bm=bmesh.new();bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                           dist=.0001,plane_co=(0,0,3.04),plane_no=(0,0,1),clear_inner=True,clear_outer=False)
    for v in bm.verts: v.co.z-=3.04
    bm.to_mesh(o.data);bm.free()
    if not len(o.data.polygons): bpy.data.objects.remove(o,do_unlink=True)
    else:
        # Preserve topology and original material boundaries while cutting cost.
        mod=o.modifiers.new("City LOD","DECIMATE");mod.ratio=.16
        bpy.context.view_layer.objects.active=o
        bpy.ops.object.modifier_apply(modifier=mod.name)
def export_imported(name):
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",export_animations=False)
    meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    stats[name]={"vertices":sum(len(o.data.vertices) for o in meshes),"triangles":sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes),"batches":len(meshes),"bytes":(OUT/(name+".glb")).stat().st_size}
export_imported("house_upper")
# Keep bark separate for visual culling; merge the three foliage tones using
# vertex colors so each cluster only adds two draws rather than four.
clean()
bpy.ops.import_scene.gltf(filepath=str(OUT/"tree.glb"))
leaves=[o for o in bpy.context.scene.objects if o.type=="MESH" and o.name.startswith("TreeLeaves")]
leaf_mat=bpy.data.materials.new("City tree leaf palette");leaf_mat.use_nodes=True
leaf_sh=leaf_mat.node_tree.nodes.get("Principled BSDF");leaf_sh.inputs["Roughness"].default_value=.91
leaf_vc=leaf_mat.node_tree.nodes.new("ShaderNodeVertexColor");leaf_vc.layer_name="Color"
leaf_mat.node_tree.links.new(leaf_vc.outputs["Color"],leaf_sh.inputs["Base Color"])
for o in leaves:
    old=o.data.materials[0]
    base=next((n for n in old.node_tree.nodes if n.type=="BSDF_PRINCIPLED"),None)
    c=tuple(base.inputs["Base Color"].default_value)
    vc=o.data.color_attributes.new(name="Color",type="FLOAT_COLOR",domain="CORNER")
    for loop in vc.data:loop.color=(c[0],c[1],c[2],1)
    o.data.materials.clear();o.data.materials.append(leaf_mat)
bpy.ops.object.select_all(action="DESELECT")
for o in leaves:o.select_set(True);bpy.context.view_layer.objects.active=o
bpy.ops.object.join();bpy.context.object.name="TreeLeavesPalette"
export_imported("tree")
# Reduced static exterior meshes with one opaque trim material, the
# original body paint, and correctly opaque glazed panels. Keep source archived.
for name in ("taxi","bus"):
    clean()
    bpy.ops.import_scene.gltf(filepath=str(HERE.parent/("src/benchmark/vehicle483_assets/"+name+"_483.glb")))
    meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    transforms={o:o.matrix_world.copy() for o in meshes}
    for o in meshes:
        o.parent=None;o.matrix_world=transforms[o]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True);bpy.context.view_layer.objects.active=o
    bpy.ops.object.join()
    o=bpy.context.object
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    colors=o.data.color_attributes.new(name="Color",type="FLOAT_COLOR",domain="CORNER")
    originals=list(o.data.materials)
    paint=next(m for m in originals if m.name.startswith(("Taxi yellow","Transit sea green")))
    gl=next(m for m in originals if "glazing" in m.name.lower() or "Neutral UV laminate" in m.name)
    gl.name="Neutral UV laminate" if name=="taxi" else "Low tint transit glazing"
    trim=bpy.data.materials.new("City trim vertex palette");trim.use_nodes=True
    bsdf=trim.node_tree.nodes.get("Principled BSDF");bsdf.inputs["Roughness"].default_value=.78
    bsdf.inputs["Base Color"].default_value=(1,1,1,1)
    vert=trim.node_tree.nodes.new("ShaderNodeVertexColor");vert.layer_name="Color"
    trim.node_tree.links.new(vert.outputs["Color"],bsdf.inputs["Base Color"])
    indices=[]
    for p in o.data.polygons:
        mat=originals[p.material_index];cat=0 if mat==paint else (1 if mat==gl else 2)
        nodes=mat.node_tree.nodes if mat.use_nodes else None
        shader=next((node for node in nodes if node.type=="BSDF_PRINCIPLED"),None) if nodes else None
        c=tuple(shader.inputs["Base Color"].default_value) if shader else tuple(mat.diffuse_color)
        for li in p.loop_indices: colors.data[li].color=(1,1,1,1) if cat!=2 else (c[0],c[1],c[2],1)
        indices.append(cat)
    o.data.materials.clear()
    for mat in (paint,gl,trim):o.data.materials.append(mat)
    for p,i in zip(o.data.polygons,indices):p.material_index=i
    mod=o.modifiers.new("City exterior LOD","DECIMATE");mod.ratio=.22
    bpy.ops.object.modifier_apply(modifier=mod.name)
    # Join source-coordinate tires and hubs into the same opaque trim
    # surface, preserving wheel apertures and reducing per-vehicle draw calls.
    shell=o
    r=.49 if name=="bus" else .345
    wx=1.046 if name=="bus" else .84
    zs=(-3.56,3.5) if name=="bus" else (-1.49,1.455)
    width=.27 if name=="bus" else .211
    wheels=[]
    for xx in (-wx,wx):
        for zz in zs:
            for rr,ww,c in [(r,width,(.028,.033,.037,1)),(r*.62,width+.01,(.40,.43,.45,1))]:
                bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=rr,depth=ww,location=(xx,-zz,r),rotation=(0,math.pi/2,0))
                wheel=bpy.context.object
                wheel.data.materials.append(trim)
                col=wheel.data.color_attributes.new(name="Color",type="FLOAT_COLOR",domain="CORNER")
                for loop in col.data:loop.color=c
                wheels.append(wheel)
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True);bpy.context.view_layer.objects.active=shell
    for wheel in wheels:wheel.select_set(True)
    bpy.ops.object.join()
    export_imported(name)
(OUT/"geometry.json").write_text(json.dumps(stats,indent=2)+"\n")
