#!/usr/bin/env python3
"""Reproduce paired host CPU profiles in scratch. Neither mode writes to the checkout."""
import argparse, json, os, platform, re, shutil, subprocess, tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
BASE = "70ca91e0a804663c7cf630774c318ff786326bdb"
FUNCS = {
    'host':'_living_city_profiled',
    'npc_life_047':'ensure step advance plan need_tick mood duration finish activate settle_work available_work work_closed on_calendar legacy_wake_due event pricing',
    'npc_routes_047':'_route_cells',
    'npc_capacity_0471':'reserve free_count vacancies',
    'npc_housing_047':'reconcile',
    'npc_employment_047':'tick record_work',
    'npc_social_047':'tick record_life',
    'business_company_0463':'npc_context',
    'workforce_0463':'advance_resident_recruitment',
}
def instrument(src):
    for base, names in FUNCS.items():
        file=src/(base+'.gd')
        s=file.read_text()
        for name in names.split():
            pattern=r'^((?:static )?func )'+name+r'\(([^\n]*)\)\s*->\s*(\w+)\s*:\s*$'
            match=re.search(pattern,s,re.M)
            if not match: raise ValueError(f'{base}:{name} unsupported signature')
            prefix,args,typ=match.groups()
            identifiers=[re.match(r'\w+',a.strip()).group() for a in args.split(',') if a.strip()]
            impl='_p12_raw_'+name
            call=impl+'('+','.join(identifiers)+')'
            wrapper=match[0].rstrip()+'\n\tP12Gauge.enter("'+base+'.'+name+'")\n'
            wrapper+=('\t'+call+'\n' if typ=='void' else '\tvar p12_result: '+typ+' = '+call+'\n')
            wrapper+='\tP12Gauge.leave()\n'+('' if typ=='void' else '\treturn p12_result\n')+'\n'
            wrapper+=match[0].replace('func '+name+'(','func '+impl+'(',1)
            s=s[:match.start()]+wrapper+s[match.end():]
        if base=='npc_life_047':
            # These straight-line / single-exit regions have no return, break across their
            # boundary, or await. Leaf operations inside them retain exclusive accounting.
            for opening, closing, label in [
                ('\tvar opts: Array = []','\tvar book: Dictionary = context.get("capacity_book",{})','plan.build_options'),
                ('\tvar ranked: Array = []','\tfor option in ranked:','plan.score_and_sort'),
                ('\tvar tick_context := context.duplicate()','\tfor m in range(previous+STEP','step.copy_context_keys'),
                ('\t\tvar book := {}','\t\ttick_context.capacity_book = book','step.capacity_social_index')]:
                if s.count(opening)!=1 or s.count(closing)!=1: raise ValueError('ambiguous marker '+label)
                indentation=opening[:len(opening)-len(opening.lstrip())]
                s=s.replace(opening,indentation+'P12Gauge.enter("'+label+'")\n'+opening)
                s=s.replace(closing,indentation+'P12Gauge.leave()\n'+closing)
        file.write_text(s+'\nconst P12Gauge = preload("res://p12_probe.gd")\n')

def run():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('godot',type=Path); p.add_argument('out',type=Path)
    p.add_argument('--counts',default='200,352,880,1760,4400,8800,10000')
    p.add_argument('--reps',type=int,default=3);p.add_argument('--steps',type=int,default=6)
    p.add_argument('--import-cache',type=Path,help='optional Godot 4.7.2 cache from identical src assets')
    a=p.parse_args(); exe=str(a.godot.resolve()); target=a.out.resolve()
    target.mkdir(parents=True,exist_ok=True)
    if any(target.iterdir()): raise ValueError('Output directory must be empty')
    counts=[int(x) for x in a.counts.split(',')]
    if any(n<176 or n>10000 for n in counts) or len(set(counts))!=len(counts) or not 1<=a.steps<=288 or not 1<=a.reps<=20: raise ValueError('Unsupported bench dimensions')
    version=subprocess.check_output([exe,'--version'],text=True).strip()
    if not version.startswith('4.7.2.'): raise ValueError(version)
    report={'base':BASE,'engine':version,'platform':platform.platform(),'counts':counts,
            'repetitions':a.reps,'steps_per_repetition':a.steps,'minute_start':485,'minute_increment':5}
    (target/'run.json').write_text(json.dumps(report,indent=2)+'\n')
    allrows={}
    with tempfile.TemporaryDirectory(prefix='cc-p12-') as temp:
        temp=Path(temp)
        # Baseline and probes use the SAME checkout-independent archived P0 code and on-disk fixture.
        temp_project=temp/'project';temp_project.mkdir()
        with subprocess.Popen(['git','archive',BASE,'src'],cwd=ROOT,stdout=subprocess.PIPE) as arc:
            subprocess.run(['tar','-xf','-','-C',str(temp_project)],stdin=arc.stdout,check=True)
            arc.stdout.close()
            if arc.wait(): raise RuntimeError('Cannot archive pinned P0')
        src=temp_project/'src'; shutil.copyfile(ROOT/'tests/p12_probe.gd',src/'p12_probe.gd')
        common=[exe,'--headless','--audio-driver','Dummy','--path',str(src)]
        if a.import_cache: shutil.copytree(a.import_cache,src/'.godot',dirs_exist_ok=True)
        env=dict(os.environ,XDG_DATA_HOME=str(temp/'import/data'),XDG_CACHE_HOME=str(temp/'import/cache'),XDG_CONFIG_HOME=str(temp/'import/config'))
        if not a.import_cache:
            with (target/'import.log').open('w') as out:
                subprocess.run(common+['--editor','--import'],stdout=out,stderr=subprocess.STDOUT,env=env,check=True,timeout=600)
        for mode in ('control','probe'):
            if mode=='probe': instrument(src)
            env.update(XDG_DATA_HOME=str(temp/mode/'data'),XDG_CACHE_HOME=str(temp/mode/'cache'),XDG_CONFIG_HOME=str(temp/mode/'config'),P12_COUNTS=a.counts,P12_REPS=str(a.reps),P12_STEPS=str(a.steps),P12_FIXTURE=str(temp/'fixture.bin'))
            with (target/(mode+'.log')).open('w') as log:
                subprocess.run(common+['--script',str(ROOT/'tests/p12_npc.gd'),'--','--city-graphics-candidate-049'],stdout=log,stderr=subprocess.STDOUT,env=env,check=True,timeout=7200)
            lines=(target/(mode+'.log')).read_text()
            if 'P12_COMPLETE' not in lines or 'SCRIPT ERROR' in lines or 'Parse Error' in lines: raise RuntimeError(mode+' did not pass')
            rows=[json.loads(l.split(' ',1)[1]) for l in lines.splitlines() if l.startswith('P12_RESULT ')]
            if len(rows)!=len(counts)*a.reps or {(r['n'],r['rep']) for r in rows}!={(n,i) for n in counts for i in range(a.reps)} or any(len(r['rows'])!=a.steps for r in rows):raise ValueError('incomplete sample matrix')
            allrows[mode]=rows
            (target/(mode+'.json')).write_text(json.dumps(rows,separators=(',',':'))+'\n')
        if {(r['n'],r['rep']):r['digest'] for r in allrows['control']}!={(r['n'],r['rep']):r['digest'] for r in allrows['probe']}: raise RuntimeError('Logical world differs between modes')
        projections=lambda seq:{(r['n'],r['rep']):[p[::2]+[p[3]] for p in r['projections']] for r in seq}
        if projections(allrows['control']) != projections(allrows['probe']): raise RuntimeError('Projection state differs')
        print('PASS paired full-world digest and sample matrix')
if __name__=='__main__': run()
