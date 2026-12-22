extends SceneTree
const Ref=preload("res://../tests/npc_life_reference_0494.gd")
const Life=preload("res://npc_life_047.gd")
func _initialize():
	var w:={}
	Life.ensure(w,0)
	for count in [176,352,880,1760,4400,8800,10000]:
		var a:Array=[]
		for i in count:
			var actor:=Life.profile(i,w,600)
			actor.task=Life.TASKS[i%Life.TASKS.size()]
			actor.phase="active" if i%3!=0 else "travel"
			actor.social_pair=i%2==0
			a.append(actor)
		var b:=a.duplicate(true)
		var ta:=[];var tb:=[]
		for m in range(600,665,5):
			for side in ([0,1] if m%2==0 else [1,0]):
				var t:=Time.get_ticks_usec()
				if side==0:
					for actor in a:Ref.need_tick(actor,m)
					ta.append(Time.get_ticks_usec()-t)
				else:
					for actor in b:Life.need_tick(actor,m)
					tb.append(Time.get_ticks_usec()-t)
			if a!=b:printerr("FAIL need tick state ",count," ",m);quit(1);return
		ta.sort();tb.sort()
		print("NEEDS ",JSON.stringify({"count":count,"exact":true,"baseline_median_us":ta[6],"candidate_median_us":tb[6],"baseline_max_us":ta[-1],"candidate_max_us":tb[-1]}))
	quit(0)
