#!/usr/bin/env python3
"""Replay an identical ordered trace of capacity calls from the pinned domain kernel.
Supplement to the production Host A/B; kernel uses its own headless route fallback.
Usage: python capacity_micro.py /path/to/Godot /new/result.json [--sizes 176,200,10000]
"""
import argparse, hashlib, json, os, re, statistics, subprocess, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[4]
BASE='5e3afec3f6f2f5f2390224902c8dfe5e6d2c903b'
CAP='npc_capacity_0471.gd'
def old(name): return subprocess.check_output(['git','-C',str(ROOT),'show',f'{BASE}:src/{name}'],text=True)
def body(s,n): return re.search(rf'^static func {n}\(.*?(?=^static func |\Z)',s,re.S|re.M)[0]
def replace_func(s,n,x): return s.replace(body(s,n),x)
def sha(s): return hashlib.sha256(s.encode()).hexdigest()
PROXY='''extends RefCounted
const C=preload("res://npc_capacity_0471.gd")
const SocialPlaces=C.SocialPlaces
const RestPlaces=C.RestPlaces
const Locations=C.Locations
static var ops:Array=[]
static var recording:=false
static func pool(task:String,place:String,private_job:=false)->Array:
	return C.pool(task,place,private_job)
static func reserve(book:Dictionary,a:Dictionary,delta:int)->void:
	if recording:
		ops.append([0,{"phase":a.phase,"place":a.place,"target":a.target,"task":a.task,"point_slot":a.get("point_slot",-1),"employment_owner":a.get("employment_owner",0)},delta])
	C.reserve(book,a,delta)
static func free_count(book:Dictionary,place:String,first:int,count:int)->int:
	if recording:ops.append([1,place,first,count])
	return C.free_count(book,place,first,count)
static func vacancies(book:Dictionary,task:String,place:String,job:bool,id:int)->Array:
	if recording:ops.append([2,task,place,job,id])
	return C.vacancies(book,task,place,job,id)
'''
CAPTURE='''extends SceneTree
const L=preload("res://npc_life_047.gd")
const T=preload("res://trace.gd")
func _initialize():
	seed(49614)
	var n:=int(OS.get_environment("COUNT"))
	var world:Dictionary={}
	L.ensure(world,480,mini(n,176),true)
	for id in range(176,n):world.npc_047.agents[str(id)]=L.profile(id,world,480,true)
	var steps:Array=[]
	for minute in range(485,526,5):
		T.recording=minute in [485,495,510,525]
		T.ops=[]
		L.step(world,minute,{"cafe_available":true,"cafe_owner":9,"cafe_price":275})
		if T.recording:steps.append(T.ops)
	var f:=FileAccess.open(OS.get_environment("TRACE"),FileAccess.WRITE)
	f.store_var(steps);f.close()
	print("TRACE_OK ",n)
	quit()
'''
REPLAY='''extends SceneTree
const C=preload("res://npc_capacity_0471.gd")
func run(steps:Array,reps:int)->Array:
	var checksum:=0
	for i in reps:
		for ops in steps:
			var book:Dictionary={}
			for op in ops:
				match op[0]:
					0:C.reserve(book,op[1],op[2]@TYPED@)
					1:checksum += C.free_count(book,op[1],op[2],op[3])
					2:
						var slots:=C.vacancies(book,op[1],op[2],op[3],op[4])
						checksum+=slots.size()+(int(slots[0]) if not slots.is_empty() else 0)
	return [checksum]
func _initialize():
	var f:=FileAccess.open(OS.get_environment("TRACE"),FileAccess.READ)
	var steps:Array=f.get_var(false);f.close()
	var ops:=[0,0,0]
	for rows in steps:
		for row in rows:ops[row[0]]+=1
	run(steps,1)
	var reps:=int(OS.get_environment("REPS"))
	var t:=Time.get_ticks_usec()
	var check:=run(steps,reps)
	print("MICRO ",JSON.stringify([Time.get_ticks_usec()-t,check[0],ops,reps]))
	quit()
'''
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('godot',type=Path);p.add_argument('out',type=Path);p.add_argument('--sizes',default='176,200,10000');p.add_argument('--screen-fallbacks',action='store_true',help='separately compare minimum B and exact mixed-key F to baseline');a=p.parse_args()
    if a.out.exists():raise RuntimeError('Use new output path')
    exe=str(a.godot.resolve());version=subprocess.check_output([exe,'--version'],text=True).strip()
    if version!='4.7.2.stable.official.ed1daf0bf':raise RuntimeError(version)
    A=old(CAP)
    def restore(tag):
        with tempfile.TemporaryDirectory(prefix='cc-p14-micro-patch-') as td:
            f=Path(td)/CAP;f.write_text(A)
            subprocess.run(['git','apply',str(Path(__file__).resolve().parent/'variants'/(tag+'.patch'))],cwd=td,check=True)
            return f.read_text()
    D=restore('D');E=restore('E')
    # B isolates static pool definitions and earlier return; no typed buckets or faster scans.
    B=D[:D.index('static func reserve(')]+A[A.index('static func reserve('):]
    br=body(D,'reserve').replace(', integer_buckets := false','')
    br=br[:br.index('\tif not book.has(place):')]+ '\tif not book.has(place): book[place] = {}\n'+br[br.index('\tvar entries: Dictionary = book[place]'):]
    B=replace_func(B,'reserve',br)
    B=replace_func(B,'vacancies',body(A,'vacancies').replace(':= pool(',':= _pool_spec('))
    # C adds integer buckets and shorter free_count scan; retains the second scan.
    C=replace_func(D,'vacancies',body(B,'vacancies'))
    candidates={'A':A,'B':B,'C':C,'D':D,'E':E}
    orders=['ABCDE','EDCBA','BADCE','ECDAB']
    if a.screen_fallbacks:
        candidates={'A':A,'B':B,'F':restore('F')};orders=['ABF','FBA','BAF','FAB']
    results={'base':BASE,'godot':version,'minute':[485,495,510,525],'source_sha256':{k:sha(v) for k,v in candidates.items()},'rows':[]}
    config='config_version=5\n[application]\nconfig/name="P14 isolated micro"\n'
    with tempfile.TemporaryDirectory(prefix='cc-p14-micro-') as td:
        work=Path(td); cap=work/'trace';cap.mkdir();(cap/'project.godot').write_text(config)
        for name in [CAP,'npc_life_047.gd','residents.gd','city.gd','fashion.gd']:
            s=old(name)
            if name=='npc_life_047.gd':s=s.replace('preload("res://npc_capacity_0471.gd")','preload("res://trace.gd")')
            (cap/name).write_text(s)
        (cap/'trace.gd').write_text(PROXY);(cap/'capture.gd').write_text(CAPTURE)
        for k,s in candidates.items():
            target=work/k;target.mkdir();(target/'project.godot').write_text(config);(target/CAP).write_text(s)
            (target/'run.gd').write_text(REPLAY.replace('@TYPED@',',true' if k in 'CDE' else ''))
        def run(folder,name,env):
            q=subprocess.run([exe,'--headless','--path',str(folder),'--script',str(folder/name)],env=env,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=150,check=True)
            if 'SCRIPT ERROR' in q.stdout or 'ERROR:' in q.stdout:raise RuntimeError(q.stdout)
            return q.stdout
        for num in map(int,a.sizes.split(',')):
            path=work/f'{num}.bin';env=dict(os.environ,XDG_DATA_HOME=str(work/'data'),XDG_CONFIG_HOME=str(work/'config'),XDG_CACHE_HOME=str(work/'cache'),TRACE=str(path),COUNT=str(num),REPS=str(max(1,9000//num)))
            if 'TRACE_OK' not in run(cap,'capture.gd',env):raise RuntimeError('No trace')
            digest=hashlib.sha256(path.read_bytes()).hexdigest()
            for pair,order in enumerate(orders):
                for k in order:
                    out=run(work/k,'run.gd',env);us,val,counts,reps=json.loads(next(l[6:] for l in out.splitlines() if l.startswith('MICRO ')))
                    results['rows'].append(dict(n=num,trial=pair,variant=k,us=us,checksum=val,ops=counts,reps=reps,trace_sha256=digest))
            rows=[r for r in results['rows'] if r['n']==num]
            if len({(r['checksum'],tuple(r['ops'])) for r in rows})!=1:raise RuntimeError('replay diverged')
            print(num,[(k,statistics.median(r['us']/r['reps']/1000 for r in rows if r['variant']==k)) for k in candidates],flush=True)
    a.out.write_text(json.dumps(results,indent=2)+'\n')
if __name__=='__main__':main()
