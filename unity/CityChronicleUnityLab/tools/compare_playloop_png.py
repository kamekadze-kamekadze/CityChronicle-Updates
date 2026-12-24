"""Normal PlayMode A/B/A: matched camera, physical HDR+MSAA4 and original instances. Not a frame-rate benchmark."""
import argparse,hashlib,json
from pathlib import Path
from compare_cafe_lamps import rgb
from compare_preview_png import compare,need,TICKS
HDR={'R16G16B16A16_SFloat','B10G11R11_UFloatPack32'}
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_text(encoding='utf8'))
def eq_matrix(a,b):return len(a)==len(b)==16 and all(abs(x-y)<.0001 for x,y in zip(a,b))
def run(source,root,out):
    out.mkdir(exist_ok=False)
    src=read(source/'godot-reference.json');need(src['renderMethod']=='mobile' and src['driver']=='vulkan' and src['scaling']==1,'invalid native source control')
    refs={int(k['tick']):k for k in src['frames']};rows=[]
    for segment,tick in TICKS.items():
        folder=root/('normal-playmode-'+segment+'-hdr-v2')
        j=read(folder/'playloop-report.json');q=j['captures'];rr=refs[tick]
        need(j['segment']==segment and j['tick']==tick and j['traceSha256']==src['traceSha256'] and j['completed'] and j['cameraVerified'] and j['geometryVerified'] and j['allArmsStable'] and j['expandedRestorationExact'] and j['api']=='Vulkan','wrong or incomplete replay')
        need(len(q)==6 and [e['arm'] for e in q]==[v for k in ('A1-expanded','B-source-groups','A2-expanded') for v in (k,k)],'incomplete ABA')
        a,b,c=[q[i] for i in (1,3,5)]
        for i,v in enumerate(q):
            need(digest(folder/v['png'])==v['sha256'] and v['geometrySha']==a['geometrySha'] and v['groups']==a['groups'] and v['matrices']==a['matrices'],'hash/geometry drift')
            need(v['physicalW']==2712 and v['physicalH']==1220 and v['physicalSamples']==4 and v['sourceHDRFormat']==v['geometryHDRFormat'] and v['sourceHDRFormat'] in HDR,'incorrect native tile/format')
            need(eq_matrix(v['view'],a['view']) and eq_matrix(v['projection'],a['projection']) and eq_matrix(v['world'],a['world']),'camera drift')
            need(v['lateUpdateDraws']>0 if i in (2,3) else v['lateUpdateDraws']==0,'missing/double source submission')
            if i%2:need(q[i-1]['sha256']==v['sha256'] and q[i-1]['frame']<v['frame'],'unsettled or repeated frame ID')
        need(a['sha256']==c['sha256'] and rr['target']['cameraActiveVerified'] and rr['target']['cameraTransformVerified'] and rr['target']['msaaEnum']==2,'invalid restoration/source pose')
        srcpng=source/rr['png'];need(digest(srcpng)==rr['sha256'],'source hash mismatch')
        aa=rgb(folder/a['png']);bb=rgb(folder/b['png']);gg=rgb(srcpng)
        r=compare(aa,bb,out/(segment+'-actual-groups-difference.png'))
        rows.append(dict(segment=segment,tick=tick,groups=b['groups'],matrices=b['matrices'],submissions=b['lateUpdateDraws'],actualHDR=b['sourceHDRFormat'],geometrySamples=b['physicalSamples'],fixedA1A2=True,againstGodotRGB_MAE=sum(abs(x-y) for x,y in zip(bb,gg))/len(gg),**r))
    (out/'playloop-comparison.json').write_text(json.dumps(dict(scope='desktop Vulkan actual normal-loop original instance groups vs expanded; color/shader/LOD/Android performance not accepted',rows=rows),indent=2),encoding='utf8')
if __name__=='__main__':
    p=argparse.ArgumentParser()
    for s in ('godot','capture','out'):p.add_argument(s,type=Path)
    a=p.parse_args();run(a.godot,a.capture,a.out)
