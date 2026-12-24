"""Source-derived, opt-in shadow proxies. Projected masks are offline evidence,
not rendered Godot or mobile timings. Full color GLBs are never altered."""
from pathlib import Path
import struct, json, numpy as np
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[2]/'src'
AS=ROOT/'assets/city_original_049';OUT=Path(__file__).resolve().parent/'experimental'
def source(key,detail):
 raw=(AS/(key+'.glb')).read_bytes(); jl,=struct.unpack_from('<I',raw,12); d=json.loads(raw[20:jl+20]); buf=raw[jl+28:]
 def data(i):
  a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]
  assert not v.get('byteStride',0)
  return np.frombuffer(buf,dtype=dtype,count=a['count']*(3 if a['type']=='VEC3' else 1),offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 groups=[]
 for n in d['nodes']:
  assert all(k not in n for k in ('matrix','translation','rotation','scale','children'))
  m=d['meshes'][n['mesh']]
  if detail and m['name'].startswith('Detail'):continue
  for p in m['primitives']:
   mat=d['materials'][p['material']];assert mat.get('alphaMode','OPAQUE')=='OPAQUE' and mat['doubleSided']
   groups.append((data(p['attributes']['POSITION']),data(p['indices']).reshape(-1,3)))
 # Shadows-only preserve original trunk/bark and soil; cluster only leaves.
 return groups
def combine(groups,h):
 vs=[];ts=[];offset=0
 for i,(v,t) in enumerate(groups):
  if h and i!=0 and len(t)>200:
   _, inv=np.unique(np.floor(v/h).astype(int),axis=0,return_inverse=True)
   cv=np.zeros((inv.max()+1,3));np.add.at(cv,inv,v);cv/=np.bincount(inv)[:,None]
   t=inv[t];t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,2]!=t[:,0])]
   _,pick=np.unique(np.sort(t,axis=1),axis=0,return_index=True)
   t=t[pick];v=cv
  vs.append(v);ts.append(t+offset);offset+=len(v)
 return np.concatenate(vs).astype('f4'),np.concatenate(ts).astype('i4')
def mask(v,t,angle,elevation,bounds,ppu=34):
 a=np.radians(angle); e=np.radians(elevation);xy=np.array([[np.cos(a),0,-np.sin(a)],[-np.sin(a)*np.sin(e),np.cos(e),-np.cos(a)*np.sin(e)]])
 p=v@xy.T
 lo,hi=bounds
 q=np.rint((p-lo)*ppu).astype('i4')
 img=Image.new('1',tuple(np.ceil((hi-lo)*ppu).astype(int)+3));dr=ImageDraw.Draw(img)
 for tri in q[t]:dr.polygon([tuple(x) for x in tri.tolist()],fill=1)
 return np.array(img)
def metrics(a,b):
 v,t=a;w,u=b
 # directional sun rotates relative to trees; cover full azimuth & 24°,55° elevation.
 out=[]
 for az in range(0,360,30):
  for el in [24,40,55]:
   aa,ee=np.radians([az,el]);xy=np.array([[np.cos(aa),0,-np.sin(aa)],[-np.sin(aa)*np.sin(ee),np.cos(ee),-np.cos(aa)*np.sin(ee)]])
   q=v@xy.T; bounds=[q.min(0)-.15,q.max(0)+.15]
   A=mask(v,t,az,el,bounds); B=mask(w,u,az,el,bounds)
   uni=np.count_nonzero(A|B); inter=np.count_nonzero(A&B)
   out.append((inter/uni,np.count_nonzero(A&~B)/np.count_nonzero(A),np.count_nonzero(B&~A)/np.count_nonzero(A)))
 return [min(r[0] for r in out),max(r[1] for r in out),max(r[2] for r in out)]
def export(v,t,path):
 # glTF indices and source positions, no extra attributes required for opaque shadow-only geometry.
 v=v.astype('<f4');t=t.astype('<u4');b=v.tobytes()+t.tobytes()
 d=dict(asset={'version':'2.0','generator':'CityChronicle isolated park shadow tool'},scene=0,scenes=[{'nodes':[0]}],nodes=[{'name':'OpaqueShadow','mesh':0}],materials=[{'doubleSided':True,'name':'shadow_opaque','pbrMetallicRoughness':{'metallicFactor':0.}}],meshes=[{'name':'OpaqueShadow','primitives':[{'attributes':{'POSITION':0},'indices':1,'material':0}]}],accessors=[{'bufferView':0,'componentType':5126,'type':'VEC3','count':len(v),'min':v.min(0).tolist(),'max':v.max(0).tolist()},{'bufferView':1,'componentType':5125,'type':'SCALAR','count':t.size}],bufferViews=[{'buffer':0,'byteOffset':0,'byteLength':v.nbytes,'target':34962},{'buffer':0,'byteOffset':v.nbytes,'byteLength':t.nbytes,'target':34963}],buffers=[{'byteLength':len(b)}])
 j=json.dumps(d,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
 path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(b),len(j),0x4e4f534a)+j+struct.pack('<II',len(b),0x004e4942)+b)
def run():
 estimates=[]
 for key in ['tree_0','tree_1','garden_shrub']:
  for detail in (0,1):
   g=source(key,detail);a=combine(g,0)
   chosen=None
   for h in [.14,.10,.075,.05,.035]:
    b=combine(g,h);m=metrics(a,b)
    rec=dict(key=key,detail=detail,grid=h,source=len(a[1]),proxy=len(b[1]),min_iou=m[0],max_missing=m[1],max_extra=m[2])
    estimates.append(rec);print(rec,flush=True)
    # Shadow outlines >=97% overlap, <=2% missing and excess per tested angle.
    if m[0]>=.97 and m[1]<=.02 and m[2]<=.02 and len(b[1])<=.80*len(a[1]):
     export(*b,OUT/f'park_shadow_{key}_{detail}.glb');rec['candidate']=True;chosen=rec;break
   if chosen is None: print('Rejected approximate proxy:',key,detail)
 evidence=ROOT.parent/'docs/evidence/050-district/park-shadow-projections.json'
 evidence.write_text(json.dumps(dict(method='orthographic shadow silhouette, 34 px/m; 36 sun angle combinations/model; headless offline',estimates=estimates),indent=2)+'\n')
if __name__=='__main__':run()
