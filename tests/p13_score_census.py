#!/usr/bin/env python3
"""Separate once-only deep diagnostic. Never mix these times with A/B acceptance."""
import json,sys
from pathlib import Path
import p13_decision_bench as bench
original=bench.p12_npc.instrument

def detailed(src):
    original(src)
    f=src/'npc_life_047.gd';text=f.read_text()
    start=text.index('\tP12Gauge.enter("plan.score_and_sort")')
    end=text.index('\tP12Gauge.leave()',start)
    region=text[start:end]
    helpers=[
        ('closed(context,goal)','_p13_closed(context,goal)','_p13_closed(context: Dictionary, goal: String)','bool'),
        ('private_shift(a,goal)','_p13_private(a,goal)','_p13_private(a: Dictionary, goal: String)','bool'),
        ('Capacity.pool(task,goal,is_private)','_p13_pool(task,goal,is_private)','_p13_pool(task: String, goal: String, is_private: bool)','Array'),
        ('mood_bias(a,task)','_p13_mood(a,task)','_p13_mood(a: Dictionary, task: String)','int'),
        ('Capacity.free_count(book,goal,int(pool[0]),int(pool[1]))','_p13_free(book,goal,int(pool[0]),int(pool[1]))','_p13_free(book: Dictionary, goal: String, first: int, count: int)','int'),
    ]
    added=''
    for raw,call,decl,typ in helpers:
        assert region.count(raw)==1,raw
        region=region.replace(raw,call)
        name=call.split('(')[0][5:]
        actual='Capacity.free_count(book,goal,first,count)' if name=='free' else raw
        added+=f'\nstatic func {decl} -> {typ}:\n\tP12Gauge.enter("score.{name}")\n\tvar answer: {typ} = {actual}\n\tP12Gauge.leave()\n\treturn answer\n'
    sort='\tranked.sort_custom(func(x,y): return int(x[2]) > int(y[2]))'
    assert region.count(sort)==1
    region=region.replace(sort,'\tP12Gauge.enter("score.sort_only")\n'+sort+'\n\tP12Gauge.leave()')
    f.write_text(text[:start]+region+text[end:]+added)
if __name__=='__main__':
    if '--pilot-only' not in sys.argv:raise SystemExit('--pilot-only is mandatory: attribution is baseline-only')
    bench.p12_npc.instrument=detailed
    bench.run()
    meta=Path(sys.argv[2])/'run.json';m=json.loads(meta.read_text())
    m['scope_protocol']='BASELINE ATTRIBUTION ONLY: direct score-loop helpers & actual sort; heavier probes, do not compare to primary controls/deep.'
    bench.dump(meta,m)
