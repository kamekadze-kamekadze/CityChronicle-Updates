"""Cluster original far foliage, retaining its four opaque source colors. No stand-in cones."""
from pathlib import Path
import json,math,struct
root=Path(__file__).resolve().parents[2]/'src'
raw=(root/'assets/city_original_049/pine_far_049.glb').read_bytes()
jl,=struct.unpack_from('<I',raw,12);s=json.loads(raw[20:jl+20]);data=raw[jl+28:]
acc=[];views=[];blob=bytearray();meshes=[]
def unpack(ref):
 a=s['accessors'][ref];v=s['bufferViews'][a['bufferView']];fmt={5126:'f',5123:'H',5125:'I'}[a['componentType']]*{'SCALAR':1,'VEC3':3}[a['type']]
 return list(struct.iter_unpack('<'+fmt, data[v['byteOffset']:v['byteOffset']+v['byteLength']]))
def pack(values,kind,index=False):
 blob.extend(bytes(-len(blob)%4));off=len(blob);tpl='<H' if index else '<fff'
 for v in values:blob.extend(struct.pack(tpl,*v))
 views.append({'buffer':0,'byteOffset':off,'byteLength':len(blob)-off,'target':34963 if index else 34962})
 a={'bufferView':len(views)-1,'componentType':5123 if index else 5126,'count':len(values),'type':'SCALAR' if index else 'VEC3'}
 if kind=='POSITION':a.update(min=list(map(min,zip(*values))),max=list(map(max,zip(*values))))
 acc.append(a);return len(acc)-1
for m in s['meshes']:
 p=m['primitives'][0];verts=unpack(p['attributes']['POSITION']);norms=unpack(p['attributes']['NORMAL']);indices=unpack(p['indices'])
 clusters={};vs=[];ns=[];cnt=[];remap=[]
 for v,n in zip(verts,norms):
  cell=tuple(math.floor(c/.48) for c in v);i=clusters.setdefault(cell,len(clusters));remap.append(i)
  if i==len(vs):vs.append([0.,0.,0.]);ns.append([0.,0.,0.]);cnt.append(0)
  for k in range(3):vs[i][k]+=v[k];ns[i][k]+=n[k]
  cnt[i]+=1
 for v,n,c in zip(vs,ns,cnt):
  norm=math.sqrt(sum(f*f for f in n)) or 1.
  for k in range(3):v[k]/=c;n[k]/=norm
 out=[];seen=set()
 for j in range(0,len(indices),3):
  tri=tuple(remap[idx[0]] for idx in indices[j:j+3]);key=tuple(sorted(tri))
  if len(set(tri))==3 and key not in seen:out.extend((idx,) for idx in tri);seen.add(key)
 meshes.append({'name':m['name'],'primitives':[{'attributes':{'POSITION':pack(vs,'POSITION'),'NORMAL':pack(ns,'NORMAL')},'indices':pack(out,'idx',True),'material':p['material']}]})
s.update(meshes=meshes,buffers=[{'byteLength':len(blob)}],accessors=acc,bufferViews=views)
js=json.dumps(s,separators=(',',':')).encode();js+=b' '*(-len(js)%4);blob.extend(bytes(-len(blob)%4));out=struct.pack('<4sIIII',b'glTF',2,28+len(js)+len(blob),len(js),0x4e4f534a)+js+struct.pack('<II',len(blob),0x004e4942)+blob
(root/'new_city_050/assets/valley_pine.glb').write_bytes(out)
print(sum(acc[m['primitives'][0]['indices']]['count']//3 for m in meshes),'triangles per horizon pine')
