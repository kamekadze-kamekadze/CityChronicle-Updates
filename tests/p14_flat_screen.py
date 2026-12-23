#!/usr/bin/env python3
"""Shared-baseline screening gate of two flat-book alternatives (A/B/F then F/B/A)."""
import argparse,gzip,json,os,shutil,statistics as st,subprocess,tempfile
from pathlib import Path
from p14_capacity_bench import BASE,ROOT,h,dump,stats,pct,archived_variant
def main():
    p=argparse.ArgumentParser();p.add_argument('godot',type=Path);p.add_argument('out',type=Path);p.add_argument('--cache',required=True,type=Path)
    p.add_argument('--B',type=Path);p.add_argument('--F',type=Path);a=p.parse_args()
    exe=str(a.godot.resolve());out=a.out.resolve();out.mkdir(parents=True,exist_ok=True);assert not any(out.iterdir())
    names='ABF';matrix=[(176,288),(200,288),(10000,16)];dims=','.join(f'{n}:{k}'for n,k in matrix)
    variants={'A':subprocess.check_output(['git','show',BASE+':src/npc_capacity_0471.gd'],cwd=ROOT),'B':a.B.read_bytes() if a.B else archived_variant('B')['npc_capacity_0471.gd'],'F':a.F.read_bytes() if a.F else archived_variant('F')['npc_capacity_0471.gd']}
    meta=dict(base=BASE,engine=subprocess.check_output([exe,'--version'],text=True).strip(),sha256={k:h(v)for k,v in variants.items()},order=[],matrix=matrix,seeds=[510,511])
    assert meta['engine'].startswith('4.7.2.');rows={}
    with tempfile.TemporaryDirectory(prefix='cc-p14-flat-') as t:
        tmp=Path(t);src=tmp/'src'
        with subprocess.Popen(['git','archive',BASE,'src'],cwd=ROOT,stdout=subprocess.PIPE) as arc:
            subprocess.run(['tar','-xf','-','-C',t],stdin=arc.stdout,check=True);arc.stdout.close();assert arc.wait()==0
        shutil.copytree(a.cache.resolve(),src/'.godot',dirs_exist_ok=True)
        for f in ('p12_probe.gd','p14_census.gd'):shutil.copyfile(ROOT/'tests'/f,src/f)
        shutil.copyfile(src/'npc_capacity_0471.gd',src/'p14_reference_capacity.gd')
        for i,order in enumerate((names,names[::-1])):
            for v in order:
                label=f'{i}-{v}';print('START',label,flush=True);(src/'npc_capacity_0471.gd').write_bytes(variants[v])
                env=dict(os.environ,XDG_DATA_HOME=str(tmp/label/'data'),XDG_CACHE_HOME=str(tmp/label/'cache'),XDG_CONFIG_HOME=str(tmp/label/'config'),
                    P14_FIXTURE=str(tmp/'fixture.bin'),P14_SEED=str(510+i),P14_SIZES=dims)
                cmd=[exe,'--headless','--audio-driver','Dummy','--path',str(src),'--script',str(ROOT/'tests/p14_capacity_bench.gd'),'--','--city-graphics-candidate-049']
                r=subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=1800)
                rr=[json.loads(line[8:])for line in r.stdout.splitlines()if line.startswith('P14_ROW ')]
                if r.returncode or 'P14_OK'not in r.stdout or 'SCRIPT ERROR'in r.stdout or [(d['n'],len(d['rows']))for d in rr]!=matrix:raise ValueError(r.stdout[-1500:])
                rows[label]=rr
                with gzip.open(out/(label+'.json.gz'),'wt')as f:json.dump(rr,f,separators=(',',':'))
                meta['order'].append(label);meta['fixture']=h((tmp/'fixture.bin').read_bytes());dump(out/'run.json',meta)
    summary={}
    for j,(n,_) in enumerate(matrix):
        summary[n]={}
        for i in range(2):
            a=rows[f'{i}-A'][j]
            for v in names:
                candidate=rows[f'{i}-{v}'][j]
                assert a['checkpoints']==candidate['checkpoints'] and a['views']==candidate['views']
        for v in names:
            samples=[rows[f'{i}-{v}'][j]['rows']for i in range(2)]
            g=stats([r[1]for rr in samples for r in rr]);g['per_pair_medians']=[st.median(r[1]for r in rr)/1000 for rr in samples]
            summary[n][v]=g
            if v!='A':g['vs_A_pct']={k:pct(summary[n]['A'][k],g[k])for k in ('median_ms','mean_ms','p95_ms','p99_ms','max_ms')}
    dump(out/'summary.json',summary);print('PASS shared fixture, full state/claims/projections',flush=True)
if __name__=='__main__':main()
