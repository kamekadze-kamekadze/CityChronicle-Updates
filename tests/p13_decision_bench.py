#!/usr/bin/env python3
"""Paired source-parity, uninstrumented latency, then separate matching deep profiles.
Run from the P1.3 working tree; only scratch copies are instrumented. Never runs an APK.
"""
import argparse, gzip, hashlib, json, math, os, platform, re, shutil, statistics as st, subprocess, tempfile
from pathlib import Path
import p12_npc
ROOT=Path(__file__).resolve().parents[1]
BASE='f57fbb58783b7ff2faaa7986e31150ba8498873f'
FILES=['npc_life_047.gd','npc_capacity_0471.gd']
def h(b):return hashlib.sha256(b).hexdigest()
def dump(p,x):p.write_text(json.dumps(x,indent=2,ensure_ascii=False)+'\n')
def pct(a,b):return 100*(b/a-1) if a else None
def stats(a):
    a=sorted(a);nr=lambda q:a[math.ceil(q*len(a))-1]
    return dict(n=len(a),mean_ms=st.mean(a)/1000,median_ms=st.median(a)/1000,p95_ms=nr(.95)/1000,p99_ms=nr(.99)/1000,max_ms=max(a)/1000)
def run():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('godot',type=Path);ap.add_argument('out',type=Path)
    ap.add_argument('--cache',type=Path,required=True,help='matching 4.7.2 import of unchanged assets')
    ap.add_argument('--sizes',default='176:288,200:288,10000:48');ap.add_argument('--pairs',type=int,default=4)
    ap.add_argument('--profile-steps',type=int,default=12);ap.add_argument('--profile-pairs',type=int,default=2)
    ap.add_argument('--controls-only',action='store_true',help='run uninstrumented pairs only (e.g. targeted replay)')
    ap.add_argument('--fixed-seed',type=int,help='same seed for all pairs in targeted replay')
    ap.add_argument('--pilot-only',action='store_true',help='baseline deep census of 12 morning steps only')
    a=ap.parse_args();out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
    if any(out.iterdir()):raise SystemExit('Refuse nonempty output')
    exe=str(a.godot.resolve());version=subprocess.check_output([exe,'--version'],text=True).strip()
    if not version.startswith('4.7.2.'):raise ValueError(version)
    sizes=[tuple(map(int,v.split(':'))) for v in a.sizes.split(',')]
    if (any(not 176<=n<=10000 or not 1<=k<=288 for n,k in sizes) or not 1<=a.pairs<=20 or
        not 1<=a.profile_pairs<=a.pairs or not all(1<=a.profile_steps<=k for _,k in sizes)):raise ValueError('invalid matrix')
    if a.pilot_only and a.controls_only: raise ValueError('select one mode')
    stages=['pilot'] if a.pilot_only else ['controls'] if a.controls_only else ['controls','deep']
    captured={f:(ROOT/'src'/f).read_bytes() for f in FILES}
    raw={}; envelope=dict(base=BASE,engine=version,system=platform.platform(),sizes=sizes,control_pairs=a.pairs,
                            profile_steps=a.profile_steps,profile_pairs=a.profile_pairs,fixed_seed=a.fixed_seed,candidate_sha256={f:h(b) for f,b in captured.items()},
                            order=[],scope_protocol='p12_npc.instrument (identical functions and region boundaries), exclusive microseconds')
    with tempfile.TemporaryDirectory(prefix='cc-p13-') as t:
        tmp=Path(t)
        with subprocess.Popen(['git','archive',BASE,'src'],cwd=ROOT,stdout=subprocess.PIPE) as arc:
            subprocess.run(['tar','-xf','-','-C',t],stdin=arc.stdout,check=True);arc.stdout.close()
            if arc.wait():raise RuntimeError('git archive failed')
        src=tmp/'src'; shutil.copytree(a.cache.resolve(),src/'.godot',dirs_exist_ok=True)
        shutil.copy2(ROOT/'tests/p12_probe.gd',src/'p12_probe.gd')
        original={f:(src/f).read_bytes() for f in FILES}
        envelope['base_sha256']={f:h(b) for f,b in original.items()}
        if not a.pilot_only and captured==original:raise RuntimeError('candidate identical; explicitly use --pilot-only')
        master={f.name:f.read_bytes() for f in src.glob('*.gd')}
        for stage in stages:
            pairs=1 if stage=='pilot' else a.pairs if stage=='controls' else a.profile_pairs
            for rep in range(pairs):
                for variant in (['A'] if stage=='pilot' else (['A','B'] if rep%2==0 else ['B','A'])):
                    label=f'{stage}-{rep}-{variant}'
                    print('RUN',label,flush=True); envelope['order'].append(label)
                    for fn,b in master.items():(src/fn).write_bytes(b)
                    if variant=='B':
                        for fn,b in captured.items():(src/fn).write_bytes(b)
                    if stage in ('pilot','deep'):p12_npc.instrument(src)
                    dims=','.join(f'{n}:{k if stage=="controls" else a.profile_steps}' for n,k in sizes)
                    env=dict(os.environ,XDG_DATA_HOME=str(tmp/label/'data'),XDG_CACHE_HOME=str(tmp/label/'cache'),XDG_CONFIG_HOME=str(tmp/label/'config'),
                             P13_SEED=str(496+rep if a.fixed_seed is None else a.fixed_seed),P13_FIXTURE=str(tmp/'fixture.bin'),P13_SIZES=dims)
                    cmd=[exe,'--headless','--audio-driver','Dummy','--path',str(src),'--script',str(ROOT/'tests/p13_decision_bench.gd'),'--','--city-graphics-candidate-049']
                    proc=subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=7200)
                    rows=[json.loads(s[8:]) for s in proc.stdout.splitlines() if s.startswith('P13_ROW ')]
                    if proc.returncode or 'P13_OK' not in proc.stdout or re.search('SCRIPT ERROR|Parse Error',proc.stdout) or len(rows)!=len(sizes):
                        print(proc.stdout[-5000:]);raise RuntimeError(label+' failed')
                    if [(r['n'],len(r['rows'])) for r in rows]!=[(n,k if stage=='controls' else a.profile_steps) for n,k in sizes]:raise RuntimeError('bad rows')
                    raw[label]=rows
                    with gzip.open(out/(label+'.json.gz'),'wt',encoding='UTF-8') as f:json.dump(rows,f,separators=(',',':'))
                    envelope['fixture_sha256']=h((tmp/'fixture.bin').read_bytes());dump(out/'run.json',envelope)
                    print('DONE',label,[(r['n'],round(st.mean(s[1] for s in r['rows'])/1000,3)) for r in rows],flush=True)
    summarize(out,raw)
def summarize(out,raw=None):
    env=json.loads((out/'run.json').read_text())
    if raw is None:raw={x:json.load(gzip.open(out/(x+'.json.gz'),'rt')) for x in env['order']}
    result={}
    for idx,(n,k) in enumerate(env['sizes']):
        nr={}; by={key:rr[idx] for key,rr in raw.items()}
        def sel(stage,v):return [r for label,r in by.items() if label.startswith(stage+'-') and label.endswith('-'+v)]
        for stage in ['controls','deep','pilot']:
            vs={v:sel(stage,v) for v in 'AB'};groups={}
            if not vs['A']:continue
            if stage!='pilot':
                if len(vs['A'])!=len(vs['B']):raise ValueError('partial comparison')
                for ra,rb in zip(vs['A'],vs['B']):
                    if ra['checkpoints']!=rb['checkpoints'] or ra['views']!=rb['views']:raise ValueError(f'{stage} parity {n}')
            for v,records in vs.items():
                if not records:continue
                rs=[s for r in records for s in r['rows']]
                g=stats([s[1] for s in rs]);groups[v]=g
                g.update(repetition_means=[st.mean(s[1] for s in r['rows'])/1000 for r in records],
                         world_and_booking_checkpoints=sum(len(r['checkpoints']) for r in records),projection_witnesses=3*len(records))
                if stage=='controls':continue
                scopes={}
                for s in rs:
                    for key,val in s[2].items():
                        sums=scopes.setdefault(key,[0,0,0]);sums[0]+=val[0];sums[1]+=val[1];sums[2]+=val[2]
                g['scopes']={key:{'calls':c,'mean_inclusive_ms':inc/1000/len(rs),'mean_exclusive_ms':exc/1000/len(rs)} for key,(c,inc,exc) in scopes.items()}
                g['decision_exclusive_ms']=sum(g['scopes'][key]['mean_exclusive_ms'] for key in ['npc_life_047.plan','plan.build_options','plan.score_and_sort'])
                if stage=='deep':
                    short=[]
                    for j,r in enumerate(records):
                        ctrl=by[f'controls-{j}-{v}']
                        # Compare checkpoint at end of the same interval; no projection until segment end.
                        for ck,value in r['checkpoints'].items():
                            if ck in ctrl['checkpoints'] and ctrl['checkpoints'][ck]!=value:raise ValueError('probe parity')
                        short.extend(s[1] for s in ctrl['rows'][:len(r['rows'])])
                    g['control_same_minutes']=stats(short);g['mean_probe_effect_pct']=pct(st.mean(short)/1000,g['mean_ms'])
            if stage!='pilot':
                groups['B_vs_A_pct']={key:pct(groups['A'][key],groups['B'][key]) for key in ['mean_ms','median_ms','p95_ms','p99_ms','max_ms']+(['decision_exclusive_ms'] if stage=='deep' else [])}
            nr[stage]=groups
        result[str(n)]=nr
    dump(out/'summary.json',result)
    print('PASS all requested matrices, raw logs and state checks')
if __name__=='__main__':run()
