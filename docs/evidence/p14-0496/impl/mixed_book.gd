extends SceneTree
## Stage two production snapshots as res://reference.gd and res://candidate.gd.
const R=preload("res://reference.gd")
const C=preload("res://candidate.gd")
func _initialize():
	var rng:=RandomNumberGenerator.new()
	rng.seed=4961402
	var checks:=0
	for cycle in 2000:
		var venue:String=["cafe","park","market","square","bakery"][cycle%5]
		var entries:Dictionary={}
		for j in rng.randi_range(0,45):
			var k:=rng.randi_range(-30,65)
			if rng.randi_range(0,2)==0:entries[str(k)]=rng.randi_range(-3,5)
			else:entries[k]=rng.randi_range(-3,5)
		if cycle%2:
			for z in range(0,6):entries[z if cycle%3 else str(z)]=1
			entries[-1]=rng.randi_range(-2,8)
		var b:Dictionary={venue:entries}
		for t in ["order","social","leisure","rest","work","eat","sleep"]:
			for priv in [false,true]:
				checks+=1
				var l:=R.vacancies(b,t,venue,priv,cycle-1000);var r:=C.vacancies(b,t,venue,priv,cycle-1000)
				if l!=r:printerr("FAIL vacancy ",cycle," ",entries," ",l," ",r);quit(1);return
		for width in [-2,0,1,6,40,80]:
			var start:=rng.randi_range(-15,30)
			checks+=1
			if R.free_count(b,venue,start,width)!=C.free_count(b,venue,start,width):printerr("FAIL ranged availability");quit(2);return
	print("P14_MIXED_BOOK_PASS cases=",checks)
	quit()
