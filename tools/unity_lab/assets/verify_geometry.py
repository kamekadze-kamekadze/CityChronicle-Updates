#!/usr/bin/env python3
"""Validate actual rendered geometry receipts, binary GLB and content-addressed source images.
Structural validation only: renderer-specific material/light/font adapters and GPU parity remain open.
"""
import argparse, collections, hashlib, json, math, pathlib, struct, sys

def sha(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for c in iter(lambda:f.read(1<<20),b''): h.update(c)
    return h.hexdigest()

def gltf_local(node):
    if 'matrix'in node:
        m=node['matrix']; return [[m[i*4+j] for j in range(3)] for i in range(4)]
    x,y,z,w=node.get('rotation',(0,0,0,1));sx,sy,sz=node.get('scale',(1,1,1))
    return [[(1-2*(y*y+z*z))*sx,2*(x*y+w*z)*sx,2*(x*z-w*y)*sx],
        [2*(x*y-w*z)*sy,(1-2*(x*x+z*z))*sy,2*(y*z+w*x)*sy],
        [2*(x*z+w*y)*sz,2*(y*z-w*x)*sz,(1-2*(x*x+y*y))*sz],
        node.get('translation',[0,0,0])]
def check(root, p, known):
    r=json.loads(p.read_text()); failures=[]
    def require(v, reason):
        if not v: failures.append(reason)
    require(r.get('control')=='stream','wrong control')
    require(r.get('sourceCommit')=='3b5d9c4846e669707ceda636c38cb2a28fdb6f9e','source mismatch')
    target=root/r['glb']
    require(target.resolve().is_relative_to(root.resolve()),'unsafe geometry path')
    if failures: return [],failures
    require(r['sha256']==sha(target),'sha mismatch')
    with target.open('rb') as f:
        magic,version,length=struct.unpack('<4sII',f.read(12))
        require((magic,version,length)==(b'glTF',2,target.stat().st_size),'invalid GLB header')
        clen,typ=struct.unpack('<I4s',f.read(8));require(typ==b'JSON','first chunk not JSON')
        g=json.loads(f.read(clen)); binlength,kind=struct.unpack('<I4s',f.read(8)) if length>clen+20 else (0,b'BIN\0')
        require(kind==b'BIN\0' and f.tell()+binlength==length,'invalid GLB binary chunk')
    n=g.get('nodes',[]); meshes=g.get('meshes',[]); access=g.get('accessors',[])
    par={ch:i for i,node in enumerate(n) for ch in node.get('children',[])}
    live=[x for x in n if 'mesh'in x]
    tris=0
    for node in live:
        for prim in meshes[node['mesh']]['primitives']:
            if prim.get('mode',4)!=4: failures.append('non-triangle');continue
            ix=prim.get('indices',prim['attributes']['POSITION'])
            tris+=access[ix]['count']//3
    require(tris==r['sourceTriangleInstances'],f"triangle instances {tris} != source {r['sourceTriangleInstances']}")
    require(len(live)==r['sourceMeshInstances'],f"instanced meshes {len(live)} != source {r['sourceMeshInstances']}")
    paths={x['path']:x for x in r['nodes']}
    require(len(paths)==len(r['nodes']),'duplicate node paths')
    skinnodes=[x for x in n if 'skin'in x]; skeletons=[x for x in r['nodes'] if 'bones' in x]
    alljoints=set()
    for j in g.get('skins',[]):
        require('inverseBindMatrices'in j,'missing inverse binds')
        if 'inverseBindMatrices'in j: require(access[j['inverseBindMatrices']]['count']==len(j['joints']),'inverse bind count')
        alljoints.update(n[i].get('name','') for i in j['joints'])
    for s in skeletons:
        original={b['name'] for b in s['bones']}
        require(original<=alljoints,'missing skeleton names: '+repr(sorted(original-alljoints)[:4]))
    for src in r['nodes']:
        data=src.get('instances',[])+[src]
        for m in data:
            if not m.get('surfaceMaterials'): continue
            ids=m.get('gltfIndices',[])
            require(len(ids)==1 and 'mesh'in n[ids[0]],'unresolved mesh '+m['gltfNode'])
            if len(ids)==1 and 'mesh'in n[ids[0]]:
                x=n[ids[0]]
                if 'instance'in m:
                    require(src.get('instanceSource') in ('flora_transforms_050','cottage_shell_setter'),'unverified district flora readback')
                    far=max(abs(v-w) for c,d in zip(gltf_local(x),m['local']) for v,w in zip(c,d))
                    require(far<1e-4,'instance GLB != setter matrix')
                require('meshStream'in m and m['meshStream']<len(r.get('meshStreams',[])),'source geometry stream not captured')
                require(x.get('name')==m['gltfNode'],'swapped GLB index'); require(len(meshes[x['mesh']]['primitives'])==len(m['surfaceMaterials']),'surface count mismatch')
                if src.get('skeletonNode') and 'skin'in x:
                    for prim in meshes[x['mesh']]['primitives']:
                        require('JOINTS_0'in prim['attributes'] and 'WEIGHTS_0'in prim['attributes'],'skin attributes absent')
        if src.get('class')=='BoneAttachment3D':
            b=src.get('attachBone')
            require(bool(b),'attachment lost bone '+src['path'])
            if not b: continue
            for child in r['nodes']:
                if child['path'].rpartition('.')[0]!=src['path']:continue
                for i in child['gltfIndices']:
                    names=set()
                    while i in par: i=par[i];names.add(n[i].get('name',''))
                    require(b in names,'detached child '+child['path'])
    for tex in r['textures']:
        rel=tex.get('path','')
        require(bool(rel),'missing material image bytes')
        if rel and rel not in known:
            f=root/rel;require(f.resolve().is_relative_to(root.resolve()),'unsafe image path')
            if failures: continue
            if not f.is_file():failures.append('absent texture '+rel)
            else:
                require(sha(f)==f.stem,'bad image hash '+rel)
                known.add(rel)
    def walk_stream(item):
        for su in item['surfaces']:
            require(su.get('inspected') is True,'uninspected original surface')
            for key in ['originalPositions','originalIndices','vertex_data','attribute_data','skin_data','index_data']:
                rel=su.get(key,'')
                if rel and rel not in known:
                    q=root/rel
                    require(q.resolve().is_relative_to(root.resolve()) and q.is_file() and sha(q)==q.stem,'invalid original stream '+key)
                    known.add(rel)
            for lod in su['lods']:
                q=root/lod['indices']
                require(q.resolve().is_relative_to(root.resolve()) and q.is_file() and q.stat().st_size==lod['count']*lod['indexBytes'],'lod index bytes')
                require(lod['indexBytes'] in (2,4) and lod['edgeLength']>=0 and lod['count']%3==0,'bad authored LOD')
                if q not in known:
                    d=q.read_bytes()
                    require(sha(q)==q.stem and all(i[0]<su['vertices'] for i in struct.iter_unpack('<H' if lod['indexBytes']==2 else '<I',d)),'invalid lod payload')
                    known.add(q)
        if 'shadow'in item:walk_stream(item['shadow'])
    for st in r.get('meshStreams',[]):walk_stream(st)
    warnings=r.get('adapterRequirements',{})
    for fatal in ['missing_linked_rig','unresolved_bone_attachment','texture_pixels_unavailable','mesh_node_name_not_resolved','non_triangle_source','shadow_vertex_payload_unavailable','godot_mesh_driver_stream_unavailable','mesh_stream_write_error','unverified_headless_instance_transforms']:
        require(not warnings.get(fatal),fatal)
    box=r.get('boundsLocal')
    if tris:require(bool(box) and all(math.isfinite(x) for x in box['min']+box['max']) and all(a<=b for a,b in zip(box['min'],box['max'])),'invalid source bounds')
    return [r['rootId'],len(live),tris,len(skeletons),sum(len(x.get('bones',[])) for x in skeletons),sum(len(x.get('instances',[])) for x in r['nodes']),warnings],failures

def main():
    ap=argparse.ArgumentParser();ap.add_argument('root',type=pathlib.Path);ap.add_argument('--out',type=pathlib.Path)
    a=ap.parse_args();items=[];errors={};known=set()
    for f in sorted((a.root/'geometry').glob('*.json')):
        try:
            row,issues=check(a.root,f,known);items.append(row)
            if issues:errors[f.name]=issues[:15]
        except Exception as e: errors[f.name]=[str(e)]
    if not items:errors['bundle']=['no geometry']
    report={'structuralPass':not errors,'rendererParity':None,'objects':items,'errors':errors,'uniqueImagePayloads':sum(isinstance(x,str) and x.startswith('textures/') for x in known)}
    if a.out:a.out.write_text(json.dumps(report,ensure_ascii=False,indent=2))
    print(json.dumps({'objects':len(items),'uniqueImages':sum(isinstance(x,str) and x.startswith('textures/') for x in known),'errorCount':len(errors),'errors':dict(list(errors.items())[:8])},ensure_ascii=False))
    return bool(errors)
if __name__=='__main__':sys.exit(main())

