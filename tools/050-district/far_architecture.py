"""Extract original facade components into small independent, deterministic GLBs.
One GLB per landmark; real topology and material factors retained, source untouched.
"""
from pathlib import Path
import json,struct
repo=Path(__file__).resolve().parents[2];root=repo/'src'
def extract(path,name,keep):
    b=path.read_bytes(); jl,=struct.unpack_from('<I',b,12);d=json.loads(b[20:20+jl]);offset=28+jl
    blob=bytearray(); acc=[]; views=[]; meshes=[]; nodes=[]; mats=[]; mk={}
    for orig in d['meshes']:
        if orig['name'] not in keep:continue
        m={'name':orig['name'],'primitives':[]}
        for origp in orig['primitives']:
            p={'attributes':{}}
            def copy(i):
                a=d['accessors'][i].copy();v=d['bufferViews'][a['bufferView']].copy()
                addr=offset+v.get('byteOffset',0); length=v['byteLength']
                blob.extend(bytes(-len(blob)%4));v['byteOffset']=len(blob);blob.extend(b[addr:addr+length]);a['bufferView']=len(views);views.append(v);acc.append(a);return len(acc)-1
            for k,v in origp['attributes'].items():p['attributes'][k]=copy(v)
            p['indices']=copy(origp['indices']); i=origp['material']
            if i not in mk:mk[i]=len(mats);mats.append(d['materials'][i])
            p['material']=mk[i];m['primitives'].append(p)
        nodes.append({'mesh':len(meshes),'name':m['name']});meshes.append(m)
    assert set(keep)==set(m['name'] for m in meshes)
    doc=dict(asset=d['asset'],extensionsUsed=d.get('extensionsUsed',[]),scene=0,scenes=[{'nodes':list(range(len(nodes)))}],nodes=nodes,materials=mats,meshes=meshes,accessors=acc,bufferViews=views,buffers=[{'byteLength':len(blob)}])
    js=json.dumps(doc,separators=(',',':')).encode();js+=b' '*(-len(js)%4);blob.extend(bytes(-len(blob)%4))
    out=struct.pack('<4sIIII',b'glTF',2,28+len(js)+len(blob),len(js),0x4e4f534a)+js+struct.pack('<II',len(blob),0x004e4942)+blob
    (root/'new_city_050/assets'/name).write_bytes(out)
extract(root/'assets/city_original_049/residential_4.glb','apartment_far.glb',{'Geometry_concrete','Geometry_brick','Geometry_cream','Geometry_glass','Geometry_lightglass','Geometry_copper'})
extract(root/'benchmark/architecture483_assets/cafe.glb','cafe_far.glb',{'Geometry_concrete','Geometry_brick','Geometry_plaster','Geometry_wood','Roof_copper','Roof_graphite','FrontGlazing_clear','FrontGlazing_graphite','Canopy_copper','Canopy_graphite'})
