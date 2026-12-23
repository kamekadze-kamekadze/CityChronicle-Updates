#!/usr/bin/env python3
"""Supplementary paired-within-the-minute A/A null and A/B (isolated-process controls remain primary)."""
import argparse,gzip,hashlib,json,os,shutil,statistics as st,subprocess,tempfile
from pathlib import Path
from p14_capacity_bench import BASE,ROOT,h,dump,stats,pct,archived_variant
NAMES=['host','npc_life_047','npc_capacity_0471','npc_routes_047','npc_social_047']
def main():
    p=argparse.ArgumentParser();p.add_argument('godot',type=Path);p.add_argument('out',type=Path);p.add_argument('--cache',required=True,type=Path)
    p.add_argument('--variant',choices=['B','D','E','E2','F'])
    p.add_argument('--pairs',type=int,default=4);p.add_argument('--matrix',default='176:288,200:288')
    a=p.parse_args();exe=str(a.godot.resolve());out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
    if any(out.iterdir()) or not 2<=a.pairs<=12:raise ValueError('empty output, 2–12 pairs required')
    matrix=[tuple(map(int,i.split(':'))) for i in a.matrix.split(',')];assert all(n in (176,200) and 1<=k<=864 for n,k in matrix)
    candidate={name:(ROOT/'src'/(name+'.gd')).read_bytes() for name in NAMES}
    if a.variant:
        for fn,blob in archived_variant(a.variant).items():candidate[fn[:-3]]=blob
    meta=dict(base=BASE,engine=subprocess.check_output([exe,'--version'],text=True).strip(),candidate_sha256={k:h(v) for k,v in candidate.items()},matrix=matrix,pairs=a.pairs,order=[])
    if not meta['engine'].startswith('4.7.2.'):raise ValueError(meta['engine'])
    allrows={}
    with tempfile.TemporaryDirectory(prefix='cc-p14-i-') as t:
        tmp=Path(t);src=tmp/'src'
        with subprocess.Popen(['git','archive',BASE,'src'],cwd=ROOT,stdout=subprocess.PIPE) as arc:
            subprocess.run(['tar','-xf','-','-C',t],stdin=arc.stdout,check=True);arc.stdout.close();assert arc.wait()==0
        shutil.copytree(a.cache.resolve(),src/'.godot',dirs_exist_ok=True)
        for rep in range(a.pairs):
            for mode in (('AA','AB') if rep%2==0 else ('AB','AA')):
                label=f'{mode}-{rep}';print('START',label,flush=True)
                for name in NAMES:
                    s=(candidate[name].decode() if mode=='AB' else (src/(name+'.gd')).read_text())
                    for k in NAMES:s=s.replace(f'"res://{k}.gd"',f'"res://p14_alt_{k}.gd"')
                    (src/f'p14_alt_{name}.gd').write_text(s)
                env=dict(os.environ,XDG_DATA_HOME=str(tmp/label/'data'),XDG_CACHE_HOME=str(tmp/label/'cache'),XDG_CONFIG_HOME=str(tmp/label/'config'),
                         P14_FIXTURE=str(tmp/'fixture.bin'),P14_PAIR=str(rep),P14_MATRIX=a.matrix)
                cmd=[exe,'--headless','--audio-driver','Dummy','--path',str(src),'--script',str(ROOT/'tests/p14_interleaved.gd'),'--','--city-graphics-candidate-049']
                r=subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=1800)
                rows=[json.loads(line.split(' ',1)[1]) for line in r.stdout.splitlines() if line.startswith('P14_I ')]
                if r.returncode or 'P14_I_OK' not in r.stdout or 'SCRIPT ERROR' in r.stdout or [(d['n'],len(d['rows']))for d in rows]!=matrix:raise ValueError(r.stdout[-1500:])
                with gzip.open(out/(label+'.json.gz'),'wt')as f:json.dump(rows,f,separators=(',',':'))
                allrows[label]=rows;meta['order'].append(label);meta['fixture']=h((tmp/'fixture.bin').read_bytes());dump(out/'run.json',meta)
    result={}
    for j,(n,_) in enumerate(matrix):
        result[n]={}
        for rep in range(a.pairs):
            x,y=[allrows[f'{mode}-{rep}'][j] for mode in ('AA','AB')]
            if x['states']!=y['states'] or x['views']!=y['views']:raise ValueError('parity across modes')
        for mode in ('AA','AB'):
            entries=[v[j]for k,v in allrows.items() if k.startswith(mode)]
            flat=[row for e in entries for row in e['rows']]
            va,vb=[stats([r[i]for r in flat]) for i in (1,2)]
            per=[pct(st.median(q[1]for q in r['rows']),st.median(q[2]for q in r['rows']))for r in entries]
            result[n][mode]=dict(A=va,B=vb,B_vs_A_pct={m:pct(va[m],vb[m])for m in ('median_ms','mean_ms','p95_ms','p99_ms','max_ms')},repetition_median_change_pct=per,
                                   median_paired_delta_ms=st.median(r[2]-r[1]for r in flat)/1000)
    dump(out/'summary.json',result)
if __name__=='__main__':main()
