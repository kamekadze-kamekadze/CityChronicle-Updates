"""Validate/assemble portable JSON one frame at a time; no NumPy, no GPU timings."""
import argparse, collections, gzip, hashlib, json, math, os, statistics, tempfile
from pathlib import Path

SHA = '3b5d9c4846e669707ceda636c38cb2a28fdb6f9e'
class Invalid(ValueError): pass
def check(ok, msg):
    if not ok: raise Invalid(msg)
def mat(a, msg):
    check(isinstance(a,list) and len(a)==16 and all(isinstance(x,(float,int)) and math.isfinite(x) for x in a) and a[12:]==[0,0,0,1],msg)
def vec(v): return all(isinstance(x,(int,float)) and math.isfinite(x) for x in v)
def project(cam, hdr):
    m=cam['world']; p=cam['probe']['unityWorld']; pixel=cam['probe']['godotPixelTopLeft']
    d=[p[i]-m[4*i+3] for i in range(3)]
    local=[sum(d[i]*m[4*i+j] for i in range(3)) for j in range(3)]
    w,h=hdr['width'],hdr['height']; f=h/(2*math.tan(math.radians(cam['fov']/2)))
    check(local[2]>0,'landmark behind camera')
    return math.dist([w/2+f*local[0]/local[2],h/2-f*local[1]/local[2]],pixel)

def package(base:Path, dest:Path):
    hdr=json.loads((base/'header.json').read_text()); rigs=json.loads((base/'rigs.json').read_text())
    check(hdr.get('sourceCommit')==SHA and hdr.get('variant')=='stream' and hdr['schema']=='district050-render-replay-v1','incorrect provenance')
    check((hdr['width'],hdr['height'],hdr['fixedHz'],hdr['logicalResidents'],hdr['performanceMeasurement'])==(2712,1220,60,100,False),'invalid capture preconditions')
    by_id={r['id']:r for r in rigs};check(len(by_id)==len(rigs)>0,'empty or duplicate rig')
    for r in rigs:
        n=len(r['names'])
        check(n>0 and n==len(set(r['names'])) and len(r['parents'])==n and len(r['rest'])==16*n,'bad rig')
        check(all(-1<=p<i for i,p in enumerate(r['parents'])),'broken rig hierarchy')
    stats=collections.defaultdict(list); bones=0; maxerr=0.; last=-1; prevsegment=None; bindings=set(); clip_inactive=0;source_lag=0
    dest.parent.mkdir(parents=True,exist_ok=True)
    fd,tmp=tempfile.mkstemp(dir=dest.parent); os.close(fd)
    try:
        with open(tmp,'wb') as raw, gzip.GzipFile(fileobj=raw,filename='',mode='wb',mtime=0,compresslevel=5) as out:
            enc=lambda obj:json.dumps(obj,separators=(',',':'),ensure_ascii=False,allow_nan=False).encode()
            out.write(b'{"header":'+enc(hdr)+b',"rigs":'+enc(rigs)+b',"frames":[')
            for line in (base/'frames.jsonl').open('rb'):
                f=json.loads(line); t=f['tick'];seg=f['segment'];phase=f['phase']; a=f['actors']
                check(t>last and math.isclose(f['t'],t/60,abs_tol=1e-6),'tick order')
                check((seg!=prevsegment or t==last+1) and not(seg!=prevsegment and seg in stats),'cut inside a clip')
                check(phase in ('street_day','bus_day','park_day','cafe_day') and f['cafeVisible']==(phase=='cafe_day'),'phase/room mismatch')
                mat(f['camera']['world'],'camera');mat(f['sun']['world'],'sun');check(f['sun']['shadows'] and f['sun']['shadowMaxDistance']==100,'shadow contract')
                check(f['camera']['fov']==66 and abs(f['camera']['near']-.07)<1e-5 and f['camera']['far']==240,'camera optics')
                check(len(f['camera']['projectionGodot'])==16 and vec(f['camera']['projectionGodot']),'projection missing')
                maxerr=max(maxerr,project(f['camera'],hdr));check(maxerr<.025,'Unity-convention projection disagrees with native source')
                check(len({x['id'] for x in a})==len(a),'duplicate resident')
                check(f['visibleNPC']==sum(x['id']!='player' and x['inFrustum'] for x in a),'frustum count')
                source_lag+= f['sourceVisibleNPC']!=f['visibleNPC']
                for x in a:
                    check(x['id']=='player' or (x['id'].startswith('npc:') and len(x['id'])==7 and int(x['id'][4:]) in range(100)),'unknown NPC')
                    mat(x['world'],'actor matrix');mat(x['skeletonWorld'],'skeleton matrix')
                    n=len(by_id[x['rig']]['names'])
                    check(len(x['bones'])==16*n and vec(x['bones']) and x['source'].startswith('res://') and x['lod'] in (0,1,2),'missing pose or real resource')
                    bones+=n;bindings.add(x['binding']);clip_inactive+=not bool(x['clip'])
                check({v['id'] for v in f['vehicles']}=={'bus','taxi'},'vehicle missing')
                for v in f['vehicles']:
                    mat(v['world'],'vehicle matrix');check({k:sum(x['kind']==k for x in v['parts']) for k in ('wheels','doors','front_axles')}=={'wheels':4,'doors':4,'front_axles':2 if v['id']=='taxi' else 0},'incomplete moving parts')
                    for x in v['parts']:mat(x['local'],'vehicle part matrix');check(bool(x['indexPath']),'vehicle path')
                    bindings.add(v['binding'])
                check(len({c['id'] for c in f['cells']})==30,'incomplete district')
                for c in f['cells']:
                    check(c['level'] in (0,1,2) and (c['level']!=2 or not c['visible']),'bad cell')
                    if c['level']!=2:mat(c['world'],'cell matrix');bindings.add(c['binding'])
                check(not f['cafeVisible'] or (len(f['lights'])>=5 and f['cafeEntries']==1),'not first lit cafe')
                if f['cafeVisible']:bindings.add('cafe')
                bindings.add('horizon')
                stats[seg].append((t,phase,f['visibleNPC'],f['vehicles'][0]['world'][3]))
                if last!=-1:out.write(b',')
                out.write(line.strip()); last=t;prevsegment=seg
            out.write(b']}')
        expect={'first_cafe','bus_approach','bus_arrival','day_park'}
        check(set(stats)==expect and {k:len(v) for k,v in stats.items()}==hdr['counts'],'missing or truncated sample window')
        check({v[1] for v in stats['first_cafe']}=={'street_day','cafe_day'} and {v[1] for v in stats['bus_approach']}=={'street_day','bus_day'},'missing threshold crossing')
        check(abs(stats['bus_arrival'][-1][3]-stats['bus_arrival'][0][3])>3,'no actual vehicle movement')
        check(25<=statistics.median(v[2] for v in stats['day_park'])<=37,'park density mismatch')
        os.replace(tmp,dest)
    finally:
        if os.path.exists(tmp):os.unlink(tmp)
    def hash_file(p):
        with p.open('rb') as fh: return hashlib.file_digest(fh,'sha256').hexdigest()
    return dict(traceSHA256=hash_file(dest),compressedBytes=dest.stat().st_size,frames=sum(map(len,stats.values())),bonePoseSamples=bones,maxProjectionErrorPx=maxerr,uniqueBindings=len(bindings),inactiveClipSamples=clip_inactive,previousTickCullingCounterDifferences=source_lag,renderedFramesMeasured=False,segments={k:dict(frames=len(v),firstTick=v[0][0],lastTick=v[-1][0],visibleNPCMin=min(x[2] for x in v),visibleNPCMedian=statistics.median(x[2] for x in v),visibleNPCMax=max(x[2] for x in v)) for k,v in stats.items()})
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('base',type=Path);ap.add_argument('dest',type=Path);args=ap.parse_args()
    print(json.dumps(package(args.base,args.dest),indent=2))
