from pathlib import Path,PurePosixPath
import sys,re,hashlib,posixpath,json
P=Path(sys.argv[1]).resolve(); OUT='Assets/LabImportProbe/AttenVariant'; F=P/OUT
pkg={x.name.split('@')[0]:x for x in (P/'Library/PackageCache').iterdir() if x.is_dir()}
RX=re.compile(r'(?m)^([ \t]*#[ \t]*include(?:_with_pragmas)?[ \t]+")([^"\r\n]+)(")')
top=':main'; target='Packages/com.unity.render-pipelines.universal/ShaderLibrary/RealtimeLights.hlsl'
def real(k):
    if k==top:return F/'graph.generated.txt'
    parts=k.split('/')
    if parts[0]=='Packages' and len(parts)>2 and parts[1] in pkg:return pkg[parts[1]].joinpath(*parts[2:])
    if parts[0]=='Assets':return P/k
    return None
def ref(k,t):
    if t.startswith(('Assets/','Packages/')):a=t
    else:a=posixpath.normpath(posixpath.join(posixpath.dirname(k),t))
    path=real(a)
    return a if path and path.is_file() else None
data={}; deps={}; todo=[top]
while todo:
    k=todo.pop()
    if k in data:continue
    data[k]=real(k).read_text(encoding='utf-8-sig'); deps[k]=set(filter(None,(ref(k,m[1]) for m in RX.findall(data[k]))))
    todo.extend(deps[k]-data.keys())
need={target}
while True:
    more={k for k,v in deps.items() if v & need}
    if more<=need:break
    need|=more
assert top in need and target in data, (len(data),target in data)
dest={k:(OUT+'/d_'+hashlib.sha256(k.encode()).hexdigest()[:12]+'_'+posixpath.basename(k)) for k in need if k!=top}
dest[top]=OUT+'/SourceLampVariant.shader'
for k,expected in [(top,'6ea11213e1ece3ab834d678a00c44fbdd4b6eabfaba5dfa603f67301497f1194'),(target,'59d1d75a99532078be787c6f4d76d5aa5a29b5bc33d97c190b5b6797b39bffcb')]:
    if hashlib.sha256(data[k].encode()).hexdigest()!=expected:raise RuntimeError('Unreviewed package or graph; stop: '+k)
for k in sorted(need):
    s=data[k]
    if k==top:
        s,n=re.subn(r'(?m)^\s*Shader\s+"[^"]+"','Shader "Hidden/City050/PrivateSourceLampPBR"',s,count=1)
        assert n==1
    if k==target:
        sig='Light GetAdditionalPerObjectLight(int perObjectLightIndex, float3 positionWS)'
        line='float attenuation = DistanceAttenuation(distanceSqr, distanceAndSpotAttenuation.xy) * AngleAttenuation(spotDirection.xyz, lightDirection, distanceAndSpotAttenuation.zw);'
        assert s.count(sig)==s.count(line)==1
        s=s.replace(sig,'float _CC050LampTest;\nfloat4 _CC050LampPosRange[5];\nfloat4 _CC050LampDecay[5];\n'+sig)
        s=s.replace(line,line+'''
    // Diagnostic only: match actual source point lights; keep stock BRDF, color, shadows and exposure.
    if (_CC050LampTest > 0.5 && lightPositionWS.w == 1.0) {
      [unroll] for(int cc=0; cc<5; ++cc){
        float3 v = lightPositionWS.xyz-_CC050LampPosRange[cc].xyz;
        if (dot(v,v)<1e-8 && _CC050LampPosRange[cc].w>0.0) {
          float d=length(lightVector); float n=d/_CC050LampPosRange[cc].w;
          float edge=max(1.0-n*n*n*n,0.0);
          attenuation=half(edge*edge*pow(max(d,0.0001),-_CC050LampDecay[cc].x));
        }
      }
    }
''')
    def patch(m):
        t=ref(k,m.group(2))
        if t is None:return m.group(0)
        return m.group(1)+dest.get(t,t)+m.group(3)
    s=RX.sub(patch,s)
    (P/dest[k]).write_text(s,encoding='utf-8',newline='\n')
print(json.dumps({'reachable':len(data),'generated':len(need),'sourceShader':hashlib.sha256(data[top].encode()).hexdigest(),'sourceLights':hashlib.sha256(data[target].encode()).hexdigest(),'modifiedPackages':0,'generatedRoot':OUT}))
