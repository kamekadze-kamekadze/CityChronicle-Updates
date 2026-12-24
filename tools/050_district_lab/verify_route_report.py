"""Verify the actual on-disk universal HTML from the signed game project."""
import base64, gzip, json, re, sys
from pathlib import Path
def verify(root,sha):
    files=list(Path(root).rglob("CityChronicle-District050-*.html"))
    assert len(files)==1, ("expected exactly one private report",len(files))
    raw=files[0].read_text()
    m=re.search(r"<script id='district050-data'[^>]*data-raw-bytes='(\d+)'>([^<]*)</script>",raw)
    assert m,"missing embedded district payload"
    data=gzip.decompress(base64.b64decode(m[2],validate=True))
    assert len(data)==int(m[1])
    p=json.loads(data); f=p['final_state']; ident=p['identity']
    assert p['mode']=='auto_functional_ci' and p['reason']=='ci_two_circuits' and ident['build']['source_commit']==sha
    assert ident['os']=='Linux' and not ident['hardware'] and ident['scale']==1 and ident['msaa']==2
    assert ident['variant'] in ('stock','stream','park','combined') and ident['variant']==f['variant']
    assert all(v['start_us']<=v['end_us'] for v in p['long_intervals'])
    assert len(p['long_intervals'])+p['long_intervals_omitted']==sum(v>33.3 for seq in p['raw_frames'].values() for v in seq)
    assert p['operation_events'] and p['operation_events_dropped']>=0
    assert f['asset_valid'] and not p['numeric_gate']['minimum_numeric_conditions_met'] and 'Не физический Android' in p['numeric_gate']['failures']
    assert f['route_valid'] and f['route_coverage'] and f['population']['logical']==100
    assert f['play']['payments']==4 and f['play']['fare_total']==110 and f['play']['cafe_entries']>=2
    expected={n+'_'+t for n in ['street','park','waterfront','cafe','taxi','bus'] for t in ['day','night']}
    assert expected.issubset(p['raw_frames'])
    assert sum(len(v) for v in p['raw_frames'].values())==p['raw_count']==sum(v['frames'] for k,v in p['phase_stats'].items() if k!='ALL')==p['phase_stats']['ALL']['frames']
    print('PASS HTML retained all',p['raw_count'],'raw intervals across',len(p['raw_frames']),'real phases; software functional test only.')
if __name__=='__main__':verify(*sys.argv[1:])
