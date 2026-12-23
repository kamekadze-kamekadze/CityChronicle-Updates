#!/usr/bin/env python3
"""Derive empirical nearest-rank tails, exclusives, paired probe effect and scope call counts."""
import json,math,statistics,sys
from pathlib import Path
med=statistics.median
def nr(a,q):return sorted(a)[math.ceil(len(a)*q)-1]
def summarize(d):
    groups={mode:json.loads((d/(mode+'.json')).read_text()) for mode in ('control','probe')}
    if {(r['n'],r['rep'],r['digest']) for r in groups['control']}!={(r['n'],r['rep'],r['digest']) for r in groups['probe']}:raise ValueError('World parity failed')
    summary={}
    for n in sorted({r['n'] for r in groups['control']}):
        reps={k:sorted((r for r in v if r['n']==n),key=lambda r:r['rep']) for k,v in groups.items()}
        snapshots=[p[1] for r in reps['control'] for p in r['projections']]
        c=[s for r in reps['control'] for s in r['rows']];t=[s for r in reps['probe'] for s in r['rows']]
        us=[s['us'] for s in c]
        labels=sorted({k for s in t for k in s['scopes']})
        totals={}
        for k in labels:
            samples=[s['scopes'].get(k,[0,0,0]) for s in t]
            totals[k]={'calls':sum(x[0] for x in samples),'inclusive_us':sum(x[1] for x in samples),'exclusive_us':sum(x[2] for x in samples),
                'exclusive_median_us_per_step':med(x[2] for x in samples),'inclusive_median_us_per_step':med(x[1] for x in samples)}
        by_size={'samples':len(us),'control_ms':[round(v/1000,3) for v in [med(us),nr(us,.95),nr(us,.99),max(us)]],
          'probe_wall_median_ms':round(med(s['us'] for s in t)/1000,3),
          'paired_median_overhead_pct':round(100*med(y['us']/x['us']-1 for x,y in zip(c,t)),1),
          'linux_peak_observed_mib':{k:round(max(s['linux_kib'][k] for s in c)/1024,2) for k in ['Pss','Rss']},
          'static_memory_peak_observed_mib':round(max(max(s['mem_before'],s['mem_after']) for s in c)/2**20,2),
          'projection_count':len(snapshots),'projection_median_ms':round(med(snapshots)/1000,3),
          'scope_exclusive_coverage_pct':round(100*sum(v['exclusive_us'] for v in totals.values())/sum(s['us'] for s in t),2),
          'scopes':dict(sorted(totals.items(),key=lambda kv:-kv[1]['exclusive_us']))}
        summary[n]=by_size
    (d/'summary.json').write_text(json.dumps(summary,indent=2)+'\n')
    for n,v in summary.items():
        print(n,v['control_ms'],v['linux_peak_observed_mib'],v['paired_median_overhead_pct'],list(v['scopes'])[:4])
if __name__=='__main__':summarize(Path(sys.argv[1]))
