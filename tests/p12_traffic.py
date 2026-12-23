#!/usr/bin/env python3
"""Run a client traffic microbench on archived P0 with an existing matching import cache."""
import argparse,json,os,shutil,subprocess,tempfile
from pathlib import Path
from p12_npc import ROOT, BASE
def main():
    p=argparse.ArgumentParser();p.add_argument('godot',type=Path); p.add_argument('cache',type=Path)
    p.add_argument('output',type=Path); a=p.parse_args()
    if a.output.exists(): raise RuntimeError('Output exists')
    version=subprocess.check_output([str(a.godot),'--version'],text=True).strip()
    if not version.startswith('4.7.2.'):raise ValueError(version)
    rows=[]
    with tempfile.TemporaryDirectory(prefix='cc-p12-traffic-') as tmp:
        temp=Path(tmp); src=temp/'src'
        with subprocess.Popen(['git','archive',BASE,'src'],cwd=ROOT,stdout=subprocess.PIPE) as arc:
            subprocess.run(['tar','-xf','-','-C',tmp],stdin=arc.stdout,check=True)
            arc.stdout.close()
            if arc.wait():raise RuntimeError('Archiving P0 failed')
        shutil.copytree(a.cache,src/'.godot',dirs_exist_ok=True)
        for i in range(3):
            d=temp/str(i)
            env=dict(os.environ,XDG_DATA_HOME=str(d/'data'),XDG_CACHE_HOME=str(d/'cache'),XDG_CONFIG_HOME=str(d/'config'))
            s=subprocess.check_output([str(a.godot),'--headless','--path',str(src),'--script',str(ROOT/'tests/p12_traffic.gd'),'--','--city-graphics-candidate-049'],text=True,env=env,stderr=subprocess.STDOUT,timeout=120)
            items=[json.loads(l.split(' ',1)[1]) for l in s.splitlines() if l.startswith('P12_TRAFFIC ')]
            if len(items)!=1 or len(items[0]['us'])!=120 or 'SCRIPT ERROR' in s:raise ValueError(s[-4000:])
            rows.extend(items)
    a.output.write_text(json.dumps({'base':BASE,'engine':version,'warmup':30,'repeats':rows},separators=(',',':'))+'\n')
if __name__=='__main__':main()
