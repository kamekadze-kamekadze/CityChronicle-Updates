"""Recompute reported frame statistics and check embedded gallery from the actual exported smoke HTML."""
import argparse,base64,gzip,io,json,math,re
from html.parser import HTMLParser
from pathlib import Path

class Gallery(HTMLParser):
    def __init__(self):
        super().__init__();self.images=[];self.clips=[]
    def handle_starttag(self,tag,attrs):
        if tag=="a":
            href=dict(attrs).get("href","")
            if href.startswith("data:video/x-msvideo;base64,"):self.clips.append(href.split(",",1)[1])
        if tag=="img":
            src=dict(attrs).get("src","")
            assert src.startswith("data:image/jpeg;base64,")
            self.images.append(src.split(",",1)[1])

def check(root,commit,rendered):
    files=list(root.rglob("CityChronicle-LiveStutter-*.html"))
    assert len(files)==1,"one fresh HTML expected"
    path=files[0];assert 0<path.stat().st_size<=32*1024*1024
    html=path.read_text()
    m=re.search(r"<script id='live-stutter-data'[^>]*data-codec='gzip\+base64' data-raw-bytes='(\d+)'>([^<]+)</script>",html)
    assert m,"missing raw evidence"
    raw=gzip.decompress(base64.b64decode(m[2],validate=True));assert len(raw)==int(m[1])
    data=json.loads(raw)
    assert data['completed'] and not data['error'] and data['build']['source_commit']==commit
    assert re.fullmatch('[0-9a-f]{64}',data['control_sha256'])
    assert {r['config']['name'] for r in data['runs']}=={'stock','npc','cafe','both'}
    total=0
    for run in data['runs']:
        assert run['ok'] and run['save_verified'] and run['roster']==176
        assert run['fixture_sha256']==data['control_sha256']
        if rendered:
            assert run['internal_px']==[640,360] and run['internal_px_after']==[640,360]
            assert run['renderer']=='mobile' and str(run['driver']).lower()=='vulkan'
        else:assert run['internal_px'] is None
        assert set(run['phases']) >= {'warmup','steady','camera_input','walk','enter_cafe','inside_cafe','exit','save'}
        for phase,p in run['phases'].items():
            v=sorted(p['frame_ms']);n=len(v);total+=n
            assert n==p['frames'] and n and all(math.isfinite(t) and t>=0 for t in v)
            def similar(x,y):return math.isclose(x,y,abs_tol=.0001,rel_tol=.00001)
            assert similar(sum(v),p['wall_ms']) and similar(v[-1],p['max_ms']) and similar(1000*n/sum(v),p['fps'])
            for key,q in [('p95_ms',.95),('p99_ms',.99)]:
                assert similar(v[math.ceil(n*q)-1],p[key]),(phase,key)
            assert sum(x>50 for x in v)==p['frames_gt50'] and sum(x>100 for x in v)==p['frames_gt100']
    gallery=Gallery();gallery.feed(html)
    views=[v for v in data['visuals'] if v.get('available')]
    assert len(views)==len(gallery.images)
    if rendered:
        from PIL import Image
        assert len(views)==21 and len({v['pose'] for v in views})==7
        for pose in {v['pose'] for v in views}:assert {v['role'] for v in views if v['pose']==pose}=={'stock_A','candidate_B','stock_A2'}
        for v,blob in zip(views,gallery.images):
            assert re.fullmatch('[0-9a-f]{64}',v['rgb8_sha256'])
            with Image.open(io.BytesIO(base64.b64decode(blob,validate=True))) as im:
                im.load();assert im.format=='JPEG' and list(im.size)==v['gallery_size'] and 0<im.width<=v['size'][0] and 0<im.height<=v['size'][1]
        assert len(gallery.clips)==len(data['clips'])==2
        assert {c['role'] for c in data['clips']}=={'stock','cafe_candidate'}
        def chunks(raw):
            pos=0
            while pos<len(raw):
                assert len(raw)-pos>=8
                tag=raw[pos:pos+4];n=int.from_bytes(raw[pos+4:pos+8],'little')
                assert pos+8+n<=len(raw)
                yield tag,raw[pos+8:pos+8+n]
                pos+=8+n+(n%2)
            assert pos==len(raw)
        for c,b in zip(data['clips'],gallery.clips):
            raw=base64.b64decode(b,validate=True)
            assert raw[:4]==b'RIFF' and raw[8:12]==b'AVI ' and len(raw)==int.from_bytes(raw[4:8],'little')+8
            movies=[x[4:] for t,x in chunks(raw[12:]) if t==b'LIST' and x[:4]==b'movi']
            assert len(movies)==1
            frames=list(chunks(movies[0]));assert len(frames)==c['frame_count']==len(c['capture'])==6
            for tag,data_jpg in frames:
                assert tag==b'00dc'
                with Image.open(io.BytesIO(data_jpg)) as im:
                    im.load();assert im.size==(c['width'],c['height'])==(640,360) and im.format=='JPEG'
    else:assert not gallery.images and not gallery.clips and not data['clips']
    print('PASS packed HTML:',len(data['runs']),'routes,',total,'actual measured frames,',len(views),'embedded views; not hardware acceptance')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--root',type=Path,required=True);p.add_argument('--commit',required=True);p.add_argument('--rendered',action='store_true')
    args=p.parse_args();check(args.root,args.commit,args.rendered)
