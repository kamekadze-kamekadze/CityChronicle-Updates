#!/usr/bin/env python3
"""Reproduce headless P1.3 vs P1.4, not rendering/FPS. No writes to either game's save."""
import argparse, gzip, hashlib, json, math, os, platform, re, shutil, statistics as S, subprocess, tempfile
from pathlib import Path
from p13_decision_bench import h, dump, pct, stats
ROOT=Path(__file__).resolve().parents[1]
BASE='5e3afec3f6f2f5f2390224902c8dfe5e6d2c903b'
FILES=('npc_life_047.gd','npc_capacity_0471.gd')
GROUPS={'availability':('free_count','vacancies'), 'booking':('reserve',),'construction_remainder':('rebuild_with_social',)}
def replace(s,marker,addition):
    if s.count(marker)!=1:raise ValueError('nonunique or absent marker: '+marker)
    return s.replace(marker,addition)
def instrument(src,mode,variant):
    if mode=='clean':return
    life=src/'npc_life_047.gd';cap=src/'npc_capacity_0471.gd'
    l=life.read_text();c=cap.read_text()
    if mode=='profile':
        # Only these scopes are timed. Nested work is subtracted once, including free_count within vacancies.
        for name in ('free_count','vacancies','reserve'):
            match=re.search(r'^static func '+name+r'\(([^\n]*)\) -> (\w+):$',c,re.M)
            if not match:raise ValueError(name)
            args=[re.match(r'\w+',a.strip())[0] for a in match[1].split(',')]
            raw='_p14_raw_'+name;typ=match[2];call=raw+'('+','.join(args)+')'
            body=match[0]+'\n\tP14Gauge.enter("'+name+'")\n\t'
            body+=(call if typ=='void' else 'var res: '+typ+' = '+call)+'\n\tP14Gauge.leave()\n'
            if typ!='void':body+='\treturn res\n'
            c=replace(c,match[0],body+'\n'+match[0].replace('func '+name+'(','func '+raw+'('))
        start='\t\tvar book := {}';end='\t\ttick_context.capacity_book = book'
        l=replace(l,start,'\t\tP14Gauge.enter("rebuild_with_social")\n'+start)
        l=replace(l,end,'\t\tP14Gauge.leave()\n'+end)
        add='\nconst P14Gauge = preload("res://p12_probe.gd")\n'
    elif mode=='census':
        # This mode records counts, NOT performance. Methods/loops may differ in the candidate.
        start='\t\tvar book := {}'
        l=replace(l,start,'\t\tP14Gauge.add("book_rebuilds")\n'+start)
        marker='\t\tfor key in ids:'
        l=replace(l,marker,'\t\tP14Gauge.add("initial_population_scans")\n\t\tP14Gauge.add("initial_population_visits",ids.size())\n'+marker)
        marker='\t\tfor i in ids.size():'
        l=replace(l,marker,'\t\tP14Gauge.add("advance_population_scans")\n\t\tP14Gauge.add("advance_population_visits",ids.size())\n'+marker)
        for name in ('reserve','free_count','vacancies'):
            match=re.search(r'^static func '+name+r'\([^\n]*\) -> \w+:$',c,re.M)
            if not match:raise ValueError(name)
            line='P14Gauge.add("'+name+'_calls")'
            if name=='reserve':line+='\n\tP14Gauge.add("reserve_add" if delta > 0 else "reserve_remove")'
            c=replace(c,match[0],match[0]+'\n\t'+line)
        pattern=r'^(\t+)for key in entries:$'
        if not re.search(pattern,c,re.M) and variant=='A':raise ValueError('missing baseline entries scan')
        c=re.sub(pattern,lambda m: m[1]+'P14Gauge.add("entry_full_scans")\n'+m[1]+'P14Gauge.add("entry_visits",entries.size())\n'+m[0],c,flags=re.M)
        if '\tfor raw in entries:' in c:
            # Short-circuit scan: direct counts, not guessed entries.size().
            c=replace(c,'\tfor raw in entries:', '\tvar p14_visited := 0\n\tfor raw in entries:\n\t\tp14_visited += 1\n\t\tP14Gauge.add("entry_visits")')
            line='\t\t\tif left == 0: return 0'
            c=replace(c,line,'\t\t\tif left == 0:\n\t\t\t\tP14Gauge.add("entry_full_scans" if p14_visited == entries.size() else "entry_partial_scans")\n\t\t\t\treturn 0')
            c=replace(c,'\treturn left','\tP14Gauge.add("entry_full_scans")\n\treturn left')
        constants=[('\t\tif canonical == count and count > 0:', 'canonical_group_reads',True),
                   ('\t\tfor root in venue.pools:', 'noncanonical_group_walks',False),
                   ('\t\t\tgroups[first] = bucket','group_allocations',False),
                   ('\t\tvenue = SeatGroups.new() if integer_buckets else {}','venue_allocations',False)]
        for marker,label,after in constants:
            if marker in c:
                ind=marker[:len(marker)-len(marker.lstrip())]+('\t' if after else '')
                line=ind+'P14Gauge.add("'+label+'")'
                c=replace(c,marker,marker+'\n'+line if after else line+'\n'+marker)
        marker='\t\tfor slot in range(first,stop):'
        if marker in c:c=replace(c,marker,'\t\tP14Gauge.add("bounded_probes")\n\t\tP14Gauge.add("bounded_slot_visits",count)\n'+marker)
        if '\tfor i in count:' in c:
            marker='\tfor i in count:'
        else:
            marker='\tfor slot in range(start,first+count):'
        c=replace(c,marker,'\tP14Gauge.add("slot_loops")\n\tP14Gauge.add("slot_iterations",count)\n'+marker)
        add='\nconst P14Gauge = preload("res://p14_census.gd")\n'
    else:raise ValueError(mode)
    life.write_text(l+add); cap.write_text(c+add)
def archived_variant(tag):
    """Rebuild an opt-in lab candidate from committed P1.3, never change checkout sources."""
    if tag not in ('B','D','E','E2','F'):raise ValueError(tag)
    sources={name:subprocess.check_output(['git','show',BASE+':src/'+name],cwd=ROOT) for name in FILES}
    with tempfile.TemporaryDirectory(prefix='cc-p14-restore-') as td:
        temp=Path(td);cap=temp/FILES[1];cap.write_bytes(sources[FILES[1]])
        patch=ROOT/'docs'/'evidence'/'p14-0496'/'impl'/'variants'/(tag+'.patch')
        subprocess.run(['git','apply','--whitespace=nowarn',str(patch)],cwd=temp,check=True)
        sources[FILES[1]]=cap.read_bytes()
    if tag in ('D','E','E2'):
        life=sources[FILES[0]].decode()
        if life.count('Capacity.reserve(book,actor,1)')!=2 or life.count('Capacity.reserve(book,actor,-1)')!=1:raise ValueError('unexpected P1.3 callers')
        sources[FILES[0]]=life.replace('Capacity.reserve(book,actor,1)','Capacity.reserve(book,actor,1,true)').replace('Capacity.reserve(book,actor,-1)','Capacity.reserve(book,actor,-1,true)').encode()
    return sources
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('godot',type=Path);p.add_argument('out',type=Path);p.add_argument('--cache',type=Path,required=True)
    p.add_argument('--matrix',default='176:288,200:288,352:36,880:36,1760:36,4400:36,8800:36,10000:48')
    p.add_argument('--pairs',type=int,default=4);p.add_argument('--profile-pairs',type=int,default=2);p.add_argument('--short-steps',type=int,default=12)
    p.add_argument('--variant',choices=['B','D','E','E2','F'],help='reconstruct pinned candidate after production restoration')
    p.add_argument('--base-life',action='store_true',help='freeze P1.3 Life for alternatives without typed caller changes')
    p.add_argument('--candidate-cap',type=Path,help='optional frozen alternate capacity file for a non-production experiment');
    p.add_argument('--seed-start',type=int,default=496);p.add_argument('--modes',default='clean,profile,census');p.add_argument('--baseline-only',action='store_true')
    args=p.parse_args();out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    if any(out.iterdir()):raise ValueError('refusing to replace existing evidence')
    exe=str(args.godot.resolve()); ver=subprocess.check_output([exe,'--version'],text=True).strip()
    if not ver.startswith('4.7.2.'):raise RuntimeError(ver)
    matrix=[tuple(map(int,p.split(':'))) for p in args.matrix.split(',')]
    assert len({n for n,_ in matrix})==len(matrix) and all(176<=n<=10000 and 1<=k<=864 for n,k in matrix)
    assert 1<=args.profile_pairs<=args.pairs<=20 and 1<=args.short_steps<=min(k for n,k in matrix)
    modes=args.modes.split(',');assert set(modes)<=set(('clean','profile','census')) and len(set(modes))==len(modes)
    frozen={f:(ROOT/'src'/f).read_bytes() for f in FILES}
    if args.variant:
        if args.base_life or args.candidate_cap:raise ValueError('select archived variant or file overrides, not both')
        frozen=archived_variant(args.variant)
    if args.base_life:frozen['npc_life_047.gd']=subprocess.check_output(['git','show',BASE+':src/npc_life_047.gd'],cwd=ROOT)
    if args.candidate_cap:frozen['npc_capacity_0471.gd']=args.candidate_cap.read_bytes()
    meta=dict(base=BASE,engine=ver,platform=platform.platform(),matrix=matrix,seeds=f'{args.seed_start} + zero-based pair',stages=modes,
              clean_pairs=args.pairs,profile_pairs=args.profile_pairs,profile_or_census_steps=args.short_steps,
              candidate={f:h(v) for f,v in frozen.items()},order=[],fixture=None)
    with tempfile.TemporaryDirectory(prefix='cc-p14-') as t:
        tmp=Path(t);src=tmp/'src'
        with subprocess.Popen(['git','archive',BASE,'src'],cwd=ROOT,stdout=subprocess.PIPE) as arc:
            subprocess.run(['tar','-xf','-','-C',t],stdin=arc.stdout,check=True);arc.stdout.close()
            if arc.wait():raise RuntimeError('git archive failed')
        srcdir=ROOT/'tests'
        shutil.copytree(args.cache.resolve(),src/'.godot',dirs_exist_ok=True)
        for f in ('p12_probe.gd','p14_census.gd'):shutil.copy2(srcdir/f,src/f)
        shutil.copy2(src/'npc_capacity_0471.gd',src/'p14_reference_capacity.gd')
        original={f:(src/f).read_bytes() for f in FILES}
        if frozen==original and not args.baseline_only:raise ValueError('identical source; --baseline-only for pilot')
        meta['control']={f:h(v) for f,v in original.items()}; dump(out/'run.json',meta)
        for mode in modes:
            reps=args.pairs if mode=='clean' else args.profile_pairs if mode=='profile' else 1
            for rep in range(reps):
                for variant in ('A' if args.baseline_only else 'BA' if rep%2 else 'AB'):
                    label=f'{mode}-{rep}-{variant}';print('START',label,flush=True)
                    for f,b in (original if variant=='A' else frozen).items():(src/f).write_bytes(b)
                    instrument(src,mode,variant)
                    sizes=[(n,k if mode=='clean' else args.short_steps) for n,k in matrix]
                    env=dict(os.environ,XDG_DATA_HOME=str(tmp/label/'data'),XDG_CACHE_HOME=str(tmp/label/'cache'),XDG_CONFIG_HOME=str(tmp/label/'config'),
                             P14_SEED=str(args.seed_start+rep),P14_FIXTURE=str(tmp/'fixture.bin'),P14_SIZES=','.join(f'{n}:{k}' for n,k in sizes))
                    cmd=[exe,'--headless','--audio-driver','Dummy','--path',str(src),'--script',str(srcdir/'p14_capacity_bench.gd'),'--','--city-graphics-candidate-049']
                    result=subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=7200)
                    if result.returncode == 75 and ('P14_STOP_BEFORE '+label) in result.stdout:
                        meta['stop_before']=label;dump(out/'run.json',meta);print('STOP as requested before',label,flush=True);return
                    rows=[json.loads(line[8:]) for line in result.stdout.splitlines() if line.startswith('P14_ROW ')]
                    if result.returncode or 'P14_OK' not in result.stdout or re.search('SCRIPT ERROR|Parse Error',result.stdout) or [(r['n'],len(r['rows'])) for r in rows]!=sizes:
                        raise RuntimeError(label+' failed: '+result.stdout[-5000:])
                    with gzip.open(out/(label+'.json.gz'),'wt',encoding='utf8') as f:json.dump(rows,f,separators=(',',':'))
                    dig=h((tmp/'fixture.bin').read_bytes())
                    if meta['fixture'] and meta['fixture']!=dig:raise ValueError('initial fixture changed')
                    meta['fixture']=dig;meta['order'].append(label);dump(out/'run.json',meta)
                    print('DONE',label,[(r['n'],round(S.mean(x[1] for x in r['rows'])/1000,2)) for r in rows],flush=True)
    if not args.baseline_only:summarize(out)
def summarize(out):
    meta=json.loads((out/'run.json').read_text());raw={l:json.load(gzip.open(out/(l+'.json.gz'),'rt')) for l in meta['order']}
    results={}
    for j,(n,_) in enumerate(meta['matrix']):
        groups={};results[n]=groups
        for mode in meta['stages']:
            sets={v:[rs[j] for l,rs in raw.items() if l.startswith(mode+'-') and l.endswith('-'+v)] for v in 'AB'}
            assert len(sets['A'])==len(sets['B'])>0
            for a,b in zip(sets['A'],sets['B']):
                if a['checkpoints']!=b['checkpoints'] or a['views']!=b['views']:raise ValueError(f'{mode} world/claim/projection parity at {n}')
            gr={};groups[mode]=gr
            for v,rr in sets.items():
                rows=[s for r in rr for s in r['rows']];k=len(rows)
                g=dict(steps=k,world_claim_checkpoints=sum(len(r['checkpoints']) for r in rr),projection_witnesses=3*len(rr));gr[v]=g
                mem=[m for r in rr for m in r['memory_kib'].values()]
                g['linux_memory_kib']={label:{'min':min(m[label] for m in mem),'max':max(m[label] for m in mem)} for label in ('Rss','Pss') if all(label in m for m in mem)}
                if mode!='census':
                    g.update(stats([s[1] for s in rows]));g['repetition_medians_ms']=[S.median(x[1] for x in r['rows'])/1000 for r in rr]
                if mode=='profile':
                    sums={}
                    for row in rows:
                        for key,arr in row[2].items():
                            total=sums.setdefault(key,[0,0,0])
                            for i,val in enumerate(arr):total[i]+=val
                    g['scopes']={key:dict(calls_per_step=c/k,inclusive_ms=inc/k/1000,exclusive_ms=exc/k/1000) for key,(c,inc,exc) in sums.items()}
                    for label,keys in GROUPS.items():g[label+'_ms']=sum(g['scopes'][key]['exclusive_ms'] for key in keys)
                    g['availability_plus_booking_ms']=g['availability_ms']+g['booking_ms']
                    g['including_construction_ms']=g['availability_plus_booking_ms']+g['construction_remainder_ms']
                    if 'clean' in meta['stages']:
                        control=[]
                        for rep,r in enumerate(rr):
                            other=raw[f'clean-{rep}-{v}'][j]
                            for key in r['checkpoints'].keys() & other['checkpoints'].keys():
                                if r['checkpoints'][key]!=other['checkpoints'][key]:raise ValueError(f'instrumented parity {n} {key}')
                            control += [x[1] for x in other['rows'][:len(r['rows'])]]
                        g['matched_minutes_clean_mean_ms']=S.mean(control)/1000;g['matched_probe_effect_pct']=pct(g['matched_minutes_clean_mean_ms'],g['mean_ms'])
                if mode=='census':
                    totals={}
                    for row in rows:
                        for key,val in row[3].items():totals[key]=totals.get(key,0)+val
                    g['mean_counts_per_step']={key:val/k for key,val in totals.items()}
                    g['mean_counts_per_step'].setdefault('entry_full_scans',0);g['mean_counts_per_step'].setdefault('entry_visits',0)
            if mode!='census':
                metrics=['median_ms','mean_ms','p95_ms','p99_ms','max_ms']
                if mode=='profile':metrics+=['availability_ms','booking_ms','availability_plus_booking_ms','construction_remainder_ms','including_construction_ms']
                gr['B_vs_A_pct']={key:pct(gr['A'][key],gr['B'][key]) for key in metrics}
    dump(out/'summary.json',results);return results
if __name__=='__main__':main()
