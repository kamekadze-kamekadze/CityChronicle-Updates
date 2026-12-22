extends SceneTree
const Street=preload("res://original_street_049.gd")
const Cars=preload("res://benchmark/vehicles_483.gd")
static func original_tick(parent:Node3D,dt:float,minute:int):
	if not parent.has_meta("original_483_vehicle"):return
	var model = parent.get_meta("original_483_vehicle")
	if not is_instance_valid(model): return
	var last:Vector3=parent.get_meta("original_483_last_pos",parent.position)
	var movement:=parent.position.distance_to(last)
	parent.set_meta("original_483_last_pos",parent.position)
	var t:float=parent.get_meta("original_483_animation_time",0.0)
	if movement>.001 and movement<5.0:t+=dt
	parent.set_meta("original_483_animation_time",t)
	Cars.pose(model,t,false,false,minute>1100 or minute<380)
	var distance:float=parent.get_meta("original_483_travel",0.0)
	if movement>.001 and movement<5.0:distance+=movement
	parent.set_meta("original_483_travel",distance)
	var size:float=parent.get_meta("original_483_scale",1.0)
	for wheel in model.get_meta("wheels",[]):
		wheel.rotation.x=fposmod(distance/maxf(.01,float(wheel.get_meta("radius",.42))*size),TAU)
	var wait:float=parent.get_meta("wait",0.0)
	if model.get_meta("vehicle_type","")=="bus":
		# Existing dwell state governs the doors; no independent transport clock.
		var opening:=smoothstep(0.0,.6,wait)*smoothstep(0.0,.6,maxf(0.0,3.0-wait))
		for door in model.get_meta("doors",[]):
			door[0].position=door[1]+Vector3(.10*opening,0,float(door[2])*opening)
	elif Street.taxi_dwell(parent):
		var remaining:float=float(int(parent.get_meta("original_483_taxi_dwell_until"))-Time.get_ticks_msec())/1000.0
		var opening:=smoothstep(0.0,.28,remaining)*smoothstep(0.0,.28,1.0-remaining)
		var doors:Array=model.get_meta("doors",[])
		if doors.size()==4:
			var passenger_door:Array=doors[2]
			passenger_door[0].rotation.y=float(passenger_door[1])*opening
	for axle in model.get_meta("front_axles",[]):
		axle.rotation.y=0.21 if parent.has_meta("turn") else 0.0

var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:errors+=1;printerr("FAIL ",msg)
func setup()->Array:
	var result:Array=[]
	for kind in ["bus","taxi","sedan"]:
		var node:=Node3D.new()
		root.add_child(node)
		if kind=="taxi":node.set_meta("taxi",true)
		check(Street.original_vehicle(node,kind=="bus",kind=="taxi",Color("ba4e3a")),"build original "+kind)
		result.append(node)
	return result
func input(node:Node3D,i:int):
	node.position.x=float(posmod(i,1000))*0.08 # includes wrapping teleport
	node.set_meta("wait",float(posmod(i,150))*.02)
	if posmod(i,41)<12:node.set_meta("turn",0.2)
	elif node.has_meta("turn"):node.remove_meta("turn")
	if node.has_meta("taxi"):
		# Deterministic plateau (fully open) and expired dwell. Outside
		# plateau exact clock milliseconds cannot be compared across calls.
		node.set_meta("original_483_taxi_dwell_until",Time.get_ticks_msec()+(500 if posmod(i,60)<20 else -100))
func compare(a:Node3D,b:Node3D):
	var am:Node3D=a.get_meta("original_483_vehicle");var bm:Node3D=b.get_meta("original_483_vehicle")
	for group in ["wheels","front_axles","doors"]:
		var x:Array=am.get_meta(group,[]);var y:Array=bm.get_meta(group,[])
		if x.size()!=y.size():return false
		for i in x.size():
			var p:Node3D=x[i][0] if group=="doors" else x[i]
			var q:Node3D=y[i][0] if group=="doors" else y[i]
			if not p.transform.is_equal_approx(q.transform):return false
	for key in ["night","last_signal","brake_energy"]:
		if am.get_meta(key,0)!=bm.get_meta(key,0):return false
	for key in ["lenses","indicators","brakes"]:
		var x:Array=am.get_meta(key,[]);var y:Array=bm.get_meta(key,[])
		if x.size()!=y.size():return false
		for i in x.size():
			var p:StandardMaterial3D=x[i] if key=="brakes" else x[i][0]
			var q:StandardMaterial3D=y[i] if key=="brakes" else y[i][0]
			if p.emission_energy_multiplier!=q.emission_energy_multiplier:return false
	var lights_a:Array=am.get_meta("night_lights",[]);var lights_b:Array=bm.get_meta("night_lights",[])
	if lights_a.size()!=lights_b.size():return false
	for i in lights_a.size():
		if lights_a[i].visible!=lights_b[i].visible:return false
	for key in ["original_483_animation_time","original_483_travel","original_483_last_pos"]:
		if a.get_meta(key)!=b.get_meta(key):return false
	return true
func timing(group:Array,old:bool)->int:
	var sum:=0
	for i in 1800:
		var minute:=360 if posmod(i,240)<120 else 720
		for node in group:
			input(node,i)
			var started:=Time.get_ticks_usec()
			if old:original_tick(node,.016,minute)
			else:Street.tick_vehicle(node,.016,minute)
			sum+=Time.get_ticks_usec()-started
	return sum
func run():
	var a:=setup();var b:=setup()
	for i in 360:
		var minute:=360 if posmod(i,60)<30 else 720
		for k in a.size():
			input(a[k],i);input(b[k],i)
			original_tick(a[k],.016,minute)
			Street.tick_vehicle(b[k],.016,minute)
			check(compare(a[k],b[k]),"parity "+str(i)+" "+str(k))
	var before:Array=[];var after:Array=[]
	for series in 3:
		if series%2==0:
			before.append(timing(a,true));after.append(timing(b,false))
		else:
			after.append(timing(b,false));before.append(timing(a,true))
	print("VEHICLE_0494 old_us=",before," new_us=",after," checks=",360*a.size()," errors=",errors)
	quit(0 if errors==0 else 4)
