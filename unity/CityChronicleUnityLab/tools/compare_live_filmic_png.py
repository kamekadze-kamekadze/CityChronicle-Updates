"""Compare the live full-screen source tone pass against equivalent off-screen HDR readback.
A recorded API submission count does not prove a GPU draw or equivalence; divergent pixels remain a blocker.
"""
import argparse, hashlib, json
from pathlib import Path
from compare_preview_png import read_png,compare,need,TICKS

def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def compare_sets(exp,inst,out):
    out.mkdir(exist_ok=False)
    report={'scope':'Editor Vulkan; native live Filmic vs same expanded geometry/readback Filmic; not Android timings','rows':[]}
    for seg,tick in TICKS.items():
        metas=[]; images=[]
        for folder in (exp,inst):
            stem=folder/f'{seg}-{tick}';m=json.loads(stem.with_suffix('.json').read_text(encoding='utf8'))
            need(m['repeatedPixelsStable'] and m['activeCameraVerified'] and m['cameraTransformVerified'] and m['nativeGraphAllocationVerified'],'invalid paired camera/render target/settling')
            need(m['allocatedSamples']==4 and m['graphSamples']==4 and m['graphW']==2712 and m['graphH']==1220,'native target differs')
            pic=Path(str(stem)+'-source-filmic-candidate.png');need(digest(pic)==m['sourceFilmicPngSha256'],'filmic image modified')
            metas.append(m);images.append(read_png(pic)[0])
        a,b=metas
        for k in ('traceSha256','tick','phase','renderedCameraWorld','renderedProjection','labelsReceiptSha256','exactSourceLabels','glyphLayers'):need(a[k]==b[k],'control differs: '+k)
        need(b['nativeFilmicPass'] and b['nativeFilmicRequests']==3 and b['nativeFilmicSourceSamples']==4 and b['nativeFilmicHDRFormat']==b['geometryHDRFormat'] and b['nativeFilmicHDRFormat'] in ('R16G16B16A16_SFloat','B10G11R11_UFloatPack32'),'missing native pass on one of the three requests')
        measured=compare(*images,out/(seg+'-live-tone-error.png'))
        report['rows'].append(dict(segment=seg,tick=tick,passInputs=b['nativeFilmicSourceSamples'],actualHDRFormat=b['nativeFilmicHDRFormat'],requests=b['nativeFilmicRequests'],**measured))
    (out/'live-filmic-comparison.json').write_text(json.dumps(report,indent=2),encoding='utf8')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('expanded',type=Path);p.add_argument('instanced',type=Path);p.add_argument('out',type=Path);a=p.parse_args();compare_sets(a.expanded,a.instanced,a.out)
